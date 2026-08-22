const state = { token: null, screening: null, imageData: null };
const $ = selector => document.querySelector(selector);
const $$ = selector => [...document.querySelectorAll(selector)];

async function api(path, options = {}) {
  const headers = { 'Content-Type': 'application/json', 'X-Demo-Mode': 'true', ...(options.headers || {}) };
  const response = await fetch(path, { ...options, headers });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error || 'Request failed');
  return data;
}

function showView(name) {
  $$('.view').forEach(view => { view.hidden = view.id !== `${name}View`; });
  $$('.tab').forEach(tab => tab.classList.toggle('active', tab.dataset.view === name));
}

async function refreshDashboard() {
  const stats = await api('/api/dashboard');
  $('#statToday').textContent = stats.today;
  $('#statPending').textContent = stats.pendingReviews;
  $('#statReferable').textContent = stats.referable;
  $('#statUngradable').textContent = stats.ungradable;
}

function readImage(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.onerror = reject;
    reader.readAsDataURL(file);
  });
}

function renderResult(screening) {
  const result = screening.result;
  $('#resultContent').hidden = false;
  $('#processingStatus').textContent = 'Analysis complete · Clinical review required';
  $('#resultGrade').textContent = result.gradeLabel;
  $('#resultReferable').textContent = `Referable DR: ${result.referable ? 'Yes' : 'No'}`;
  $('#resultQuality').textContent = `${result.quality.status} · ${result.quality.score}/100`;
  $('#qualityBar').style.width = `${result.quality.score}%`;
  $('#resultEvidence').textContent = result.evidence;
}

async function loadAudit() {
  const logs = await api('/api/audit');
  $('#auditList').innerHTML = logs.length ? logs.map(log => `<div class="audit-item"><strong>${escapeHtml(log.action)}</strong><div>${escapeHtml(log.who)} · ${escapeHtml(log.object)}</div><small>${escapeHtml(log.oldValue)} → ${escapeHtml(log.newValue)} · ${escapeHtml(log.reason)} · ${new Date(log.when).toLocaleString()}</small></div>`).join('') : '<p class="muted">No audit events yet.</p>';
}

function escapeHtml(value) { return String(value).replace(/[&<>"']/g, character => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;' }[character])); }

$('#loginForm').addEventListener('submit', async event => {
  event.preventDefault();
  try {
    state.token = await api('/api/auth/demo', { method: 'POST', body: '{}' });
    $('#loginView').hidden = true;
    $('#appView').hidden = false;
    await refreshDashboard();
  } catch (error) { alert(error.message); }
});

$('#newButton').addEventListener('click', () => showView('screening'));
$('#emptyNew').addEventListener('click', () => showView('screening'));
$$('.tab').forEach(tab => tab.addEventListener('click', async () => { showView(tab.dataset.view); if (tab.dataset.view === 'dashboard') await refreshDashboard(); if (tab.dataset.view === 'audit') await loadAudit(); }));

$('#imageInput').addEventListener('change', async event => {
  const file = event.target.files[0];
  if (!file) return;
  state.imageData = await readImage(file);
  $('#imagePreview').innerHTML = `<img src="${state.imageData}" alt="Selected fundus image preview">`;
});

$('#screeningForm').addEventListener('submit', async event => {
  event.preventDefault();
  const form = new FormData(event.target);
  try {
    state.screening = await api('/api/screenings', { method: 'POST', body: JSON.stringify({ patientId: form.get('patientId'), location: form.get('location'), eye: form.get('eye') }) });
    const processed = await api(`/api/screenings/${state.screening.id}/process`, { method: 'POST', body: JSON.stringify({ image: state.imageData }) });
    state.screening = processed;
    renderResult(processed);
    showView('screening');
  } catch (error) { alert(error.message); }
});

$$('[data-decision]').forEach(button => button.addEventListener('click', async () => {
  if (!state.screening) return;
  const decision = button.dataset.decision;
  const gradeLabel = decision === 'AI MODIFY' ? 'moderate NPDR' : undefined;
  try {
    state.screening = await api(`/api/screenings/${state.screening.id}/review`, { method: 'POST', body: JSON.stringify({ decision, gradeLabel, comment: 'Clinical review recorded in demo workflow' }) });
    renderResult(state.screening);
    await refreshDashboard();
    await loadAudit();
  } catch (error) { alert(error.message); }
}));

api('/api/health').then(data => { $('#healthText').textContent = data.status === 'ok' ? 'System online' : 'System unavailable'; }).catch(() => { $('#healthText').textContent = 'API unavailable'; });
