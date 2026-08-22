function result = screenImage(image, patient, config)
%SCREENIMAGE Execute the end-to-end retinal screening pipeline.
if nargin < 2 || isempty(patient), patient = struct(); end
if nargin < 3, config = defaultConfig(); end
started = datetime('now');
sourceQuality = retinal.assessQuality(image, config);
[workingImage, enhancement] = retinal.enhanceImage(image, sourceQuality, config);
workingQuality = retinal.assessQuality(workingImage, config);
if workingQuality.decision == "reject" && config.quality.rejectSevere
    structures = struct();
    lesions = struct('totalCount', 0, 'evidenceMap', [], 'microaneurysm', [], 'hemorrhage', [], ...
        'hardExudate', [], 'softExudate', [], 'exudate', [], 'neovascularization', []);
else
    structures = retinal.detectStructures(workingImage, config);
    lesions = retinal.detectLesions(workingImage, structures);
end
features = retinal.fuseScreeningFeatures(workingQuality, structures, lesions);
grading = retinal.classifyDR(lesions, workingQuality, config, features);
explanation = retinal.explainPrediction(grading, lesions, workingQuality, structures, workingImage, config);
report = retinal.generateReport(patient, sourceQuality, workingQuality, enhancement, grading, explanation);
if workingQuality.decision == "reject"
    decisionState = "IMAGE UNGRADABLE";
elseif grading.reviewRequired
    decisionState = "CLINICAL REVIEW REQUIRED";
else
    decisionState = "AI ACCEPT";
end
report.decisionState = decisionState;
report.referralRecommendation = ternary(grading.referable, ...
    "Refer to ophthalmology for clinical assessment", "No automated referral recommendation");
result = struct('patient', patient, 'sourceQuality', sourceQuality, 'workingQuality', workingQuality, ...
    'originalImage', image, 'processedImage', workingImage, ...
    'enhancement', enhancement, 'structures', structures, 'lesions', lesions, ...
    'fusedFeatures', features, ...
    'grading', grading, 'explanation', explanation, 'report', report, ...
    'decisionState', decisionState, ...
    'audit', struct('startedAt', started, 'completedAt', datetime('now'), ...
    'pipelineVersion', "0.1.0", 'modelVersion', config.versions.model, ...
    'preprocessingVersion', config.versions.preprocessing, 'events', emptyAuditEvents()));
end

function value = ternary(condition, trueValue, falseValue)
if condition, value = trueValue; else, value = falseValue; end
end

function events = emptyAuditEvents()
events = struct('who', {}, 'what', {}, 'when', {}, 'where', {}, 'action', {}, ...
    'object', {}, 'oldValue', {}, 'newValue', {}, 'reason', {});
end
