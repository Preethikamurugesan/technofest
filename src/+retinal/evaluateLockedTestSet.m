function evaluation = evaluateLockedTestSet(manifest, predictor, config)
%EVALUATELOCKEDTESTSET Evaluate DR grading on an independent locked test set.
if nargin < 3, config = defaultConfig(); end
if ~isa(predictor, 'function_handle')
    error('retinal:PredictorRequired', 'Provide a predictor function handle.');
end
required = ["dataset", "imagePath", "label", "split", "locked"];
if ~istable(manifest)
    error('retinal:ManifestTableRequired', 'The locked test manifest must be a table.');
end
fields = string(manifest.Properties.VariableNames);
missing = required(~ismember(required, fields));
if ~isempty(missing)
    error('retinal:LockedManifestSchema', 'Manifest is missing: %s', strjoin(missing, ', '));
end
splits = string(manifest.split);
locked = logical(manifest.locked);
if any(~locked) || any(~ismember(splits, ["test", "external-test"]))
    error('retinal:LockedTestRequired', 'Every row must be locked and assigned to test or external-test.');
end
if numel(unique(string(manifest.dataset))) ~= 1
    error('retinal:IndependentTestDatasetRequired', 'Evaluate one independent locked dataset at a time.');
end
if any(isnan(double(manifest.label))) || any(~ismember(double(manifest.label), 0:4))
    error('retinal:FiveClassLabelsRequired', 'Locked test labels must be numeric classes 0 through 4.');
end
sampleCount = height(manifest);
trueLabels = double(manifest.label(:));
predictedLabels = zeros(sampleCount, 1);
probabilities = zeros(sampleCount, 5);
for index = 1:sampleCount
    image = imread(manifest.imagePath(index));
    prediction = predictor(image);
    if ~isstruct(prediction) || ~isfield(prediction, 'level')
        error('retinal:PredictorContract', 'Predictor must return a struct with level and optional probabilities.');
    end
    predictedLabels(index) = double(prediction.level);
    if isfield(prediction, 'probabilities') && numel(prediction.probabilities) == 5
        probabilities(index, :) = double(prediction.probabilities(:));
    else
        probabilities(index, predictedLabels(index) + 1) = 1;
    end
end
if any(~ismember(predictedLabels, 0:4))
    error('retinal:FiveClassPredictionRequired', 'Predictor must return five-class levels 0 through 4.');
end
confusion = confusionMatrix(trueLabels, predictedLabels, 5);
referableTruth = trueLabels >= config.grading.referableLevel;
referablePrediction = predictedLabels >= config.grading.referableLevel;
referableScore = sum(probabilities(:, (config.grading.referableLevel + 1):5), 2);
point = binaryMetrics(referableTruth, referablePrediction, referableScore);
bootstrapCount = 1000;
if isfield(config, 'evaluation') && isfield(config.evaluation, 'bootstrapCount')
    bootstrapCount = config.evaluation.bootstrapCount;
end
samples = bootstrapMetrics(referableTruth, referablePrediction, referableScore, bootstrapCount);
ci = struct();
metricNames = ["sensitivity", "specificity", "ppv", "npv", "rocAuc", "prAuc", "f1", "accuracy", "balancedAccuracy"];
for index = 1:numel(metricNames)
    values = samples(:, index);
    ci.(metricNames(index)) = percentile(values, [2.5 97.5]);
end
evaluation = struct('dataset', unique(string(manifest.dataset)), 'locked', true, ...
    'sampleCount', sampleCount, 'classes', 0:4, 'confusionMatrix', confusion, ...
    'fiveClass', struct('accuracy', mean(predictedLabels == trueLabels), 'labels', 0:4, ...
    'macroF1', macroF1(confusion), 'quadraticWeightedKappa', quadraticWeightedKappa(confusion), ...
    'perClassPerformance', perClassPerformance(confusion)), ...
    'referable', point, 'confidenceIntervals95', ci, ...
    'target', struct('sensitivityGreaterThan', 0.90, 'specificityGreaterThan', 0.85), ...
    'targetStatus', "not claimed; inspect measured metrics and confidence intervals", ...
    'protocol', "independent locked test set; no fitting, tuning, calibration, or threshold selection");
end

function performance = perClassPerformance(matrix)
performance = repmat(struct('class', 0, 'sensitivity', NaN, 'precision', NaN, 'f1', NaN), size(matrix, 1), 1);
for index = 1:size(matrix, 1)
    tp = matrix(index, index);
    fp = sum(matrix(:, index)) - tp;
    fn = sum(matrix(index, :)) - tp;
    performance(index) = struct('class', index - 1, 'sensitivity', ratio(tp, tp + fn), ...
        'precision', ratio(tp, tp + fp), 'f1', ratio(2 * tp, 2 * tp + fp + fn));
end
end

function score = macroF1(matrix)
f1 = zeros(1, size(matrix, 1));
for index = 1:size(matrix, 1)
    tp = matrix(index, index);
    fp = sum(matrix(:, index)) - tp;
    fn = sum(matrix(index, :)) - tp;
    f1(index) = ratio(2 * tp, 2 * tp + fp + fn);
end
score = mean(f1, 'omitnan');
end

function score = quadraticWeightedKappa(matrix)
classCount = size(matrix, 1);
observed = matrix / max(sum(matrix, 'all'), 1);
rowTotals = sum(matrix, 2);
columnTotals = sum(matrix, 1);
expected = rowTotals * columnTotals / max(sum(matrix, 'all'), 1) ^ 2;
[row, column] = ndgrid(0:classCount - 1, 0:classCount - 1);
weights = ((row - column) / max(classCount - 1, 1)) .^ 2;
score = 1 - sum(weights .* observed, 'all') / max(sum(weights .* expected, 'all'), eps);
end

function matrix = confusionMatrix(truth, prediction, classCount)
matrix = zeros(classCount, classCount);
for index = 1:numel(truth)
    matrix(truth(index) + 1, prediction(index) + 1) = matrix(truth(index) + 1, prediction(index) + 1) + 1;
end
end

function metrics = binaryMetrics(truth, prediction, score)
tp = nnz(truth & prediction); tn = nnz(~truth & ~prediction);
fp = nnz(~truth & prediction); fn = nnz(truth & ~prediction);
sensitivity = ratio(tp, tp + fn); specificity = ratio(tn, tn + fp);
ppv = ratio(tp, tp + fp); npv = ratio(tn, tn + fn);
accuracy = ratio(tp + tn, numel(truth));
f1 = ratio(2 * tp, 2 * tp + fp + fn);
balancedAccuracy = mean([sensitivity, specificity], 'omitnan');
[rocAuc, prAuc] = aucScores(truth, score);
metrics = struct('sensitivity', sensitivity, 'specificity', specificity, 'ppv', ppv, ...
    'npv', npv, 'rocAuc', rocAuc, 'prAuc', prAuc, 'f1', f1, ...
    'accuracy', accuracy, 'balancedAccuracy', balancedAccuracy, ...
    'truePositive', tp, 'trueNegative', tn, 'falsePositive', fp, 'falseNegative', fn);
end

function samples = bootstrapMetrics(truth, prediction, score, count)
samples = NaN(count, 9);
for index = 1:count
    selected = randi(numel(truth), numel(truth), 1);
    metric = binaryMetrics(truth(selected), prediction(selected), score(selected));
    samples(index, :) = [metric.sensitivity, metric.specificity, metric.ppv, metric.npv, ...
        metric.rocAuc, metric.prAuc, metric.f1, metric.accuracy, metric.balancedAccuracy];
end
end

function [rocAuc, prAuc] = aucScores(truth, score)
[sortedScore, order] = sort(score, 'descend'); %#ok<ASGLU>
sortedTruth = truth(order);
tp = cumsum(sortedTruth); fp = cumsum(~sortedTruth);
positive = max(nnz(truth), 1); negative = max(nnz(~truth), 1);
rocAuc = trapz([0; fp / negative; 1], [0; tp / positive; 1]);
precision = tp ./ max(tp + fp, 1); recall = tp / positive;
prAuc = trapz([0; recall; 1], [1; precision; precision(end)]);
end

function result = ratio(numerator, denominator)
if denominator == 0, result = NaN; else, result = numerator / denominator; end
end

function values = percentile(data, percentiles)
data = sort(data(~isnan(data)));
if isempty(data), values = [NaN NaN]; return; end
positions = 1 + (numel(data) - 1) * percentiles / 100;
values = interp1(1:numel(data), data, positions, 'linear', 'extrap');
end
