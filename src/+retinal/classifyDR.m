function grading = classifyDR(lesions, quality, config, fusedFeatures)
%CLASSIFYDR Grade DR using lesion evidence and optional fused features.
if nargin < 3
    config = defaultConfig();
end
if nargin < 4, fusedFeatures = struct('method', "lesion-only compatibility mode"); end
if quality.decision == "reject"
    grading = struct('level', NaN, 'label', "ungradable", 'referable', false, ...
        'confidence', 0, 'probabilities', [], 'reviewRequired', true);
    return
end
hemorrhageCount = numel(lesions.hemorrhage);
exudateCount = numel(lesions.exudate);
microaneurysmCount = numel(lesions.microaneurysm);
neovascularizationCount = numel(lesions.neovascularization);
if neovascularizationCount > 0
    level = 4;
elseif hemorrhageCount >= 4 || exudateCount >= 4
    level = 3;
elseif hemorrhageCount > 0 || exudateCount > 0
    level = 2;
elseif microaneurysmCount > 0
    level = 1;
else
    level = 0;
end
labels = ["no DR", "mild NPDR", "moderate NPDR", "severe NPDR", "PDR"];
level = min(level, 4);
confidence = min(0.98, 0.55 + 0.08 * min(lesions.totalCount, 4) + 0.25 * quality.score);
if isfield(fusedFeatures, 'values')
    confidence = min(0.98, confidence + 0.03 * (fusedFeatures.values(1) + fusedFeatures.values(5)));
end
probabilities = zeros(1, 5);
probabilities(level + 1) = confidence;
remaining = (1 - confidence) / 4;
probabilities(probabilities == 0) = remaining;
probabilities = retinal.calibrateProbabilities(probabilities, config.grading.confidenceTemperature);
confidence = probabilities(level + 1);
grading = struct('level', level, 'label', labels(level + 1), ...
    'referable', level >= config.grading.referableLevel, 'confidence', confidence, ...
    'probabilities', probabilities, 'reviewRequired', level >= config.grading.referableLevel, ...
    'architecture', "multi-stage feature fusion");
end
