function explanation = explainPrediction(grading, lesions, quality, structures, image, config)
%EXPLAINPREDICTION Build evidence-backed clinical explanations.
if nargin < 4, structures = struct(); end
if nargin < 5, image = []; end
if nargin < 6, config = defaultConfig(); end
explanation = struct();
explanation.summary = "AI-assisted assessment uses detected image features; it is not a diagnosis.";
explanation.factors = string.empty(0, 1);
if quality.score < 0.65, explanation.factors(end + 1) = "image quality reduced confidence"; end
if numel(lesions.microaneurysm) > 0, explanation.factors(end + 1) = "multiple microaneurysm candidates detected"; end
if numel(lesions.hemorrhage) > 0, explanation.factors(end + 1) = "multiple hemorrhagic regions detected"; end
if numel(lesions.hardExudate) > 0, explanation.factors(end + 1) = "hard-exudate candidates detected"; end
if numel(lesions.softExudate) > 0, explanation.factors(end + 1) = "soft-exudate candidates detected"; end
if numel(lesions.neovascularization) > 0, explanation.factors(end + 1) = "neovascularization candidates detected"; end
if isempty(explanation.factors), explanation.factors = "no lesion candidates detected"; end
explanation.referableReason = grading.referable;
explanation.lesionEvidence = struct('microaneurysm', lesions.microaneurysm, ...
    'hemorrhage', lesions.hemorrhage, 'hardExudate', lesions.hardExudate, ...
    'softExudate', lesions.softExudate, 'neovascularization', lesions.neovascularization);
explanation.lesionOverlay = struct('available', true, 'method', "candidate coordinate overlay");
gradCAMModel = [];
gradCAMTargetLayer = "";
gradCAMCallback = [];
if isfield(config, 'models') && isfield(config.models, 'classificationNetwork')
    gradCAMModel = config.models.classificationNetwork;
end
if isfield(config, 'models') && isfield(config.models, 'gradCAMCallback')
    gradCAMCallback = config.models.gradCAMCallback;
end
if ~isempty(gradCAMCallback)
    explanation.gradCAM = retinal.generateGradCAM(image, gradCAMCallback, gradCAMTargetLayer, grading.level + 1);
else
    explanation.gradCAM = retinal.generateGradCAM(image, gradCAMModel, gradCAMTargetLayer, grading.level + 1);
end
explanation.calibration = struct('confidence', grading.confidence, ...
    'display', "AI confidence: " + sprintf('%.1f%%', 100 * grading.confidence), ...
    'disclaimer', "Confidence is not clinical certainty.", ...
    'method', "temperature-scaled class probabilities");
explanation.lesionSummary = lesionSummary(lesions, structures);
explanation.clinicalEvidence = evidenceText(lesions);
end

function summary = lesionSummary(lesions, structures)
types = ["microaneurysm", "hard exudate", "soft exudate", "hemorrhage", "neovascularization"];
fields = ["microaneurysm", "hardExudate", "softExudate", "hemorrhage", "neovascularization"];
summary = repmat(struct('type', "", 'count', 0, 'confidence', 0, 'locations', [], 'anatomicalRegion', "retina"), numel(fields), 1);
for index = 1:numel(fields)
    candidates = lesions.(fields(index));
    summary(index).type = types(index);
    summary(index).count = numel(candidates);
    if ~isempty(candidates)
        summary(index).confidence = mean([candidates.confidence]);
        summary(index).locations = vertcat(candidates.locationXY);
        summary(index).anatomicalRegion = regionFor(summary(index).locations, structures);
    end
end
end

function region = regionFor(locations, structures)
region = "retina";
if isempty(locations) || ~isfield(structures, 'opticDisc') || ~isfield(structures, 'fovea'), return; end
disc = structures.opticDisc.centerXY;
fovea = structures.fovea.centerXY;
distanceDisc = vecnorm(locations - disc, 2, 2);
distanceFovea = vecnorm(locations - fovea, 2, 2);
if any(distanceDisc < max(structures.opticDisc.radius, 1) * 1.5), region = "optic-disc region";
elseif any(distanceFovea < max(size(structures.retinalFOV.mask)) * 0.08), region = "foveal region"; end
end

function text = evidenceText(lesions)
parts = strings(0, 1);
if ~isempty(lesions.hemorrhage) && ~isempty(lesions.microaneurysm)
    parts(end + 1) = "AI prediction is influenced by multiple hemorrhagic regions and microaneurysm candidates.";
elseif ~isempty(lesions.hemorrhage)
    parts(end + 1) = "AI prediction includes detected hemorrhagic regions.";
elseif ~isempty(lesions.microaneurysm)
    parts(end + 1) = "AI prediction includes detected microaneurysm candidates.";
end
if ~isempty(lesions.hardExudate), parts(end + 1) = "Detected hard-exudate regions contribute lesion evidence."; end
if ~isempty(lesions.softExudate), parts(end + 1) = "Detected soft-exudate regions contribute lesion evidence."; end
if isempty(parts), text = "No lesion-specific evidence was detected by the configured modules."; else, text = join(parts, " "); end
end
