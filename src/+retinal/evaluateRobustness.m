function robustness = evaluateRobustness(manifest, predictor, config)
%EVALUATEROBUSTNESS Measure referable performance under controlled perturbations.
if nargin < 3, config = defaultConfig(); end
if ~istable(manifest) || ~all(ismember(["imagePath", "label", "split", "locked"], string(manifest.Properties.VariableNames)))
    error('retinal:RobustnessManifestSchema', 'Manifest needs imagePath, label, split, and locked.');
end
if any(~logical(manifest.locked)) || any(string(manifest.split) ~= "internal-test")
    error('retinal:RobustnessLockedSetRequired', 'Robustness evaluation requires locked internal-test rows.');
end
conditions = ["clean", "blur", "illumination", "camera", "compression", "low-contrast"];
results = repmat(conditionResult(conditions(1), manifest, predictor, config, []), numel(conditions), 1);
for index = 1:numel(conditions)
    results(index) = conditionResult(conditions(index), manifest, predictor, config, conditions(index));
end
robustness = struct('conditions', {results}, 'protocol', ...
    "same locked internal-test images; perturbations applied after split and without retuning", ...
    'targetEndpoint', "referable DR = Grade >= 2");
end

function result = conditionResult(name, manifest, predictor, config, perturbation)
truth = double(manifest.label) >= config.grading.referableLevel;
prediction = false(height(manifest), 1);
for index = 1:height(manifest)
    image = imread(manifest.imagePath(index));
    image = perturbImage(image, perturbation);
    output = predictor(image);
    if ~isfield(output, 'level'), error('retinal:RobustnessPredictorContract', 'Predictor must return level.'); end
    prediction(index) = output.level >= config.grading.referableLevel;
end
tp = nnz(truth & prediction); tn = nnz(~truth & ~prediction);
result = struct('condition', name, 'sensitivity', ratio(tp, nnz(truth)), ...
    'specificity', ratio(tn, nnz(~truth)), 'sampleCount', numel(truth));
end

function image = perturbImage(image, perturbation)
image = im2double(image);
switch string(perturbation)
    case "blur"
        if exist('imgaussfilt', 'file') == 2, image = imgaussfilt(image, 2); end
    case "illumination"
        image = min(1, image * 0.55 + 0.15);
    case "camera"
        image = image(:, :, [2 1 3]);
    case "compression"
        image = uint8(image * 255); image = im2double(imresize(imresize(image, 0.35), [size(image, 1) size(image, 2)]));
    case "low-contrast"
        image = min(1, max(0, (image - 0.5) * 0.35 + 0.5));
end
end

function value = ratio(numerator, denominator)
if denominator == 0, value = NaN; else, value = numerator / denominator; end
end
