function metrics = benchmarkDRIVE(imageFiles, groundTruthFiles, config)
%BENCHMARKDRIVE Evaluate vessel segmentation against DRIVE masks.
if nargin < 3, config = defaultConfig(); end
if numel(imageFiles) ~= numel(groundTruthFiles)
    error('retinal:BenchmarkInputMismatch', 'Images and ground truth files must match.');
end
scores = zeros(numel(imageFiles), 4);
for index = 1:numel(imageFiles)
    image = imread(imageFiles{index});
    groundTruth = imread(groundTruthFiles{index}) > 0;
    [prediction, probability] = retinal.segmentVessels(image, config);
    prediction = prediction(1:size(groundTruth, 1), 1:size(groundTruth, 2));
    probability = probability(1:size(groundTruth, 1), 1:size(groundTruth, 2));
    truth = groundTruth(:);
    predicted = prediction(:);
    scores(index, :) = [diceScore(predicted, truth), ...
        nnz(predicted & truth) / max(nnz(truth), 1), ...
        nnz(~predicted & ~truth) / max(nnz(~truth), 1), ...
        mean(probability(truth))];
end
metrics = struct('dataset', "DRIVE", 'caseCount', numel(imageFiles), ...
    'dice', mean(scores(:, 1)), 'sensitivity', mean(scores(:, 2)), ...
    'specificity', mean(scores(:, 3)), 'meanVesselProbabilityOnTruth', mean(scores(:, 4)), ...
    'perCase', scores, 'note', "Use official DRIVE vessel masks and subject-level reporting.");
end

function score = diceScore(predicted, truth)
score = 2 * nnz(predicted & truth) / max(nnz(predicted) + nnz(truth), 1);
end
