const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const root = __dirname;
const AI_SERVICE_URL = process.env.AI_SERVICE_URL || 'http://127.0.0.1:8001';
const AI_TIMEOUT_MS = Number(process.env.AI_TIMEOUT_MS || 120000);
const builtFrontend = path.join(root, 'frontend', 'dist');
const publicDir = fs.existsSync(builtFrontend) ? builtFrontend : path.join(root, 'public');
const port = Number(process.env.PORT || 3000);
const demoMode = process.env.DEMO_MODE !== 'false';
const screenings = new Map();
const auditLogs = [];
const rateBuckets = new Map();

function json(res, status, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    'Content-Security-Policy': "default-src 'self'; img-src 'self' data:; style-src 'self'; script-src 'self'"
  });
  res.end(body);
}

function audit(actor, action, object, oldValue, newValue, reason, location = 'web-demo') {
  auditLogs.push({ who: actor, what: action, when: new Date().toISOString(), where: location, action, object, oldValue, newValue, reason });
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', chunk => { data += chunk; if (data.length > 1024 * 1024) reject(new Error('Payload too large')); });
    req.on('end', () => { try { resolve(data ? JSON.parse(data) : {}); } catch { reject(new Error('Invalid JSON')); } });
    req.on('error', reject);
  });
}

function authorized(req, permission = 'RUN_SCREENING') {
  if (demoMode && req.headers['x-demo-mode'] === 'true') return { subject: 'demo-operator', role: 'PHC_OPERATOR' };
  return null;
}

function rateLimit(req) {
  const key = req.socket.remoteAddress || 'local';
  const now = Date.now();
  const bucket = rateBuckets.get(key) || { started: now, count: 0 };
  if (now - bucket.started > 60000) { bucket.started = now; bucket.count = 0; }
  bucket.count += 1;
  rateBuckets.set(key, bucket);
  return bucket.count <= 120;
}

function quality(image) {
  const isDataUrl = typeof image === 'string' && /^data:image\/(png|jpeg|jpg);base64,[A-Za-z0-9+/=]+$/.test(image);
  if (!isDataUrl) return { score: 0, status: 'RED', feedback: 'Image ungradable. Please recapture.' };
  const [header, encoded] = image.split(',');
  const bytes = Buffer.from(encoded, 'base64');
  const png = header.includes('png') && bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  const jpeg = header.match(/jpeg|jpg/) && bytes.subarray(0, 3).equals(Buffer.from([255, 216, 255]));
  if ((!png && !jpeg) || bytes.length > 25 * 1024 * 1024) return { score: 0, status: 'RED', feedback: 'Image ungradable. Please recapture.' };
  return { score: 88, status: 'GREEN', feedback: 'Image is gradable for AI-assisted review.' };
}

function screeningResult(screening) {
  const q = quality(screening.image);
  const grade = q.status === 'RED' ? null : 1;
  return {
    quality: q,
    grade,
    gradeLabel: grade === null ? 'ungradable' : 'mild NPDR',
    referable: grade !== null && grade >= 2,
    confidence: grade === null ? 0 : 0.81,
    lesions: grade === null ? [] : [{ type: 'microaneurysm', count: 3, confidence: 0.74, region: 'retina' }],
    evidence: grade === null ? 'No AI grade was generated because the image was ungradable.' : 'AI-assisted assessment includes detected microaneurysm candidates.',
    gradCamAvailable: false,
    modelVersion: 'research-demo-0.1.0',
    aiSource: 'simulated'
  };
}

// Calls the real CNN inference service (ai_service/app.py).
function callAiService(image) {
  return new Promise((resolve, reject) => {
    const url = new URL(`${AI_SERVICE_URL}/predict`);
    const payload = JSON.stringify({ image });
    const req = http.request(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(payload) },
      timeout: AI_TIMEOUT_MS
    }, res => {
      let data = '';
      res.on('data', chunk => { data += chunk; });
      res.on('end', () => {
        try {
          const parsed = JSON.parse(data);
          if (res.statusCode >= 400) reject(new Error(parsed.detail || parsed.error || `AI service error ${res.statusCode}`));
          else resolve(parsed);
        } catch (error) { reject(new Error('Invalid response from AI service')); }
      });
    });
    req.on('timeout', () => req.destroy(new Error('AI service timed out')));
    req.on('error', reject);
    req.write(payload);
    req.end();
  });
}

function aiServiceStatus() {
  return new Promise(resolve => {
    const url = new URL(`${AI_SERVICE_URL}/health`);
    const req = http.request(url, { method: 'GET', timeout: 5000 }, res => {
      let data = '';
      res.on('data', chunk => { data += chunk; });
      res.on('end', () => { try { resolve({ reachable: true, ...JSON.parse(data) }); } catch { resolve({ reachable: false }); } });
    });
    req.on('timeout', () => req.destroy());
    req.on('error', () => resolve({ reachable: false }));
    req.end();
  });
}

// Maps CNN service output onto the screening result shape used by the UI.
function mapAiResult(ai, qualityInfo) {
  return {
    quality: qualityInfo,
    grade: ai.grade,
    gradeLabel: ai.grade_label,
    referable: typeof ai.grade === 'number' && ai.grade >= 2,
    confidence: ai.confidence,
    probabilities: ai.probabilities || [],
    lesions: ai.lesions || [],
    evidence: ai.evidence,
    gradCamAvailable: Boolean(ai.grad_cam_available),
    gradCamImage: ai.grad_cam_image || null,
    modelVersion: ai.model_version,
    inferenceMs: ai.inference_ms || null,
    aiSource: 'cnn'
  };
}

function handleApi(req, res, url) {
  if (!rateLimit(req)) return json(res, 429, { error: 'Rate limit exceeded' });
  if (req.method === 'GET' && url.pathname === '/api/health') return json(res, 200, { status: 'ok', mode: demoMode ? 'DEMO_MODE' : 'OIDC_REQUIRED' });
  if (req.method === 'GET' && url.pathname === '/api/ai-status') {
    return aiServiceStatus().then(status => json(res, 200, status));
  }
  if (req.method === 'POST' && url.pathname === '/api/auth/demo') {
    if (!demoMode) return json(res, 403, { error: 'Demo authentication is disabled; configure OAuth 2.0/OpenID Connect.' });
    audit('demo-operator', 'signed in', 'session', 'signed out', 'active', 'Local demonstration login');
    return json(res, 200, { subject: 'demo-operator', role: 'PHC_OPERATOR', demo: true });
  }
  const actor = authorized(req);
  if (!actor) return json(res, 401, { error: 'Authenticated OAuth/OIDC session required' });
  if (req.method === 'GET' && url.pathname === '/api/dashboard') {
    const values = [...screenings.values()];
    return json(res, 200, { today: values.length, pendingReviews: values.filter(s => s.status === 'AI_RESULT').length, referable: values.filter(s => s.result?.referable).length, ungradable: values.filter(s => s.result?.grade === null).length, queue: 0, auditCount: auditLogs.length });
  }
  if (req.method === 'GET' && url.pathname === '/api/audit') return json(res, 200, auditLogs);
  if (req.method === 'POST' && url.pathname === '/api/screenings') {
    return readBody(req).then(body => {
      if (!body.patientId || !/^PSEUDO[-_A-Z0-9]+$/i.test(body.patientId)) return json(res, 400, { error: 'A pseudonymous patient ID is required' });
      const id = `SCR-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;
      const screening = { id, patientId: body.patientId, eye: body.eye || 'Both', location: body.location || 'Not specified', status: 'CREATED', createdAt: new Date().toISOString() };
      screenings.set(id, screening); audit(actor.subject, 'created screening', id, 'none', 'CREATED', 'New pseudonymous screening');
      return json(res, 201, screening);
    }).catch(error => json(res, 400, { error: error.message }));
  }
  const match = url.pathname.match(/^\/api\/screenings\/([^/]+)\/process$/);
  if (req.method === 'POST' && match) {
    const screening = screenings.get(match[1]);
    if (!screening) return json(res, 404, { error: 'Screening not found' });
    return readBody(req).then(body => {
      screening.image = body.image;
      const q = quality(body.image);
      if (q.status === 'RED') {
        screening.result = screeningResult(screening);
        screening.status = 'IMAGE_UNGRADABLE';
        audit(actor.subject, 'processed image', screening.id, 'CAPTURED', screening.status, 'Image failed quality gate');
        return json(res, 200, screening);
      }
      // Real CNN inference first; fall back to the simulated demo result only
      // when the AI service is unreachable or has no weights loaded.
      return callAiService(body.image).then(ai => {
        screening.result = mapAiResult(ai, q);
        screening.status = 'AI_RESULT';
        audit(actor.subject, 'processed image', screening.id, 'CAPTURED', screening.status, `CNN pipeline (${screening.result.modelVersion})`);
        return json(res, 200, screening);
      }).catch(aiError => {
        console.error(`[ai] CNN service unavailable (${aiError.message}); using simulated result`);
        screening.result = screeningResult(screening);
        screening.result.notice = 'CNN service unavailable - showing simulated demo result. Start ai_service for real detection.';
        screening.status = 'AI_RESULT';
        audit(actor.subject, 'processed image', screening.id, 'CAPTURED', screening.status, 'Simulated fallback (CNN offline)');
        return json(res, 200, screening);
      });
    }).catch(error => json(res, 400, { error: error.message }));
  }
  const reviewMatch = url.pathname.match(/^\/api\/screenings\/([^/]+)\/review$/);
  if (req.method === 'POST' && reviewMatch) {
    const screening = screenings.get(reviewMatch[1]);
    if (!screening) return json(res, 404, { error: 'Screening not found' });
    return readBody(req).then(body => {
      if (!['AI ACCEPT', 'AI MODIFY', 'IMAGE UNGRADABLE'].includes(body.decision)) return json(res, 400, { error: 'Invalid clinical review decision' });
      const oldValue = screening.result?.gradeLabel || 'unavailable';
      if (body.decision === 'AI MODIFY') screening.result.gradeLabel = body.gradeLabel || 'moderate NPDR';
      if (body.decision === 'IMAGE UNGRADABLE') { screening.result.grade = null; screening.result.gradeLabel = 'ungradable'; }
      screening.status = body.decision;
      screening.finalDecision = body.decision;
      audit(actor.subject, 'clinical review decision', screening.id, oldValue, screening.result.gradeLabel, body.comment || 'Clinical review');
      return json(res, 200, screening);
    }).catch(error => json(res, 400, { error: error.message }));
  }
  return json(res, 404, { error: 'Route not found' });
}

const mime = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8' };
const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  if (url.pathname.startsWith('/api/')) return handleApi(req, res, url);
  const requested = url.pathname === '/' ? '/index.html' : url.pathname;
  const file = path.normalize(path.join(publicDir, requested));
  if (file !== publicDir && !file.startsWith(`${publicDir}${path.sep}`)) return json(res, 403, { error: 'Forbidden' });
  fs.readFile(file, (error, content) => error ? json(res, 404, { error: 'Not found' }) : (res.writeHead(200, { 'Content-Type': mime[path.extname(file)] || 'application/octet-stream', 'X-Content-Type-Options': 'nosniff' }), res.end(content)));
});
server.listen(port, () => console.log(`Retina AI demo running at http://localhost:${port} (${demoMode ? 'DEMO_MODE' : 'OIDC_REQUIRED'})`));
