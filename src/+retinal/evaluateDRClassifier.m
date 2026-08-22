function evaluation = evaluateDRClassifier(manifest, trained)
%EVALUATEDRCLASSIFIER Evaluate a trained model on a locked test manifest.
if ~isstruct(trained) || ~isfield(trained, 'network'), error('retinal:TrainedModelRequired', 'Provide the struct returned by trainDRClassifier.'); end
evaluation = retinal.evaluateLockedTestSet(manifest, @(image) predictGrade(image, trained.network), defaultConfig());
evaluation.modelValidated = false;
evaluation.notice = "Review metrics, confidence intervals, and external validation before model approval.";
end

function result = predictGrade(image, network)
inputSize = network.Layers(1).InputSize; image = imresize(image, inputSize(1:2)); scores = double(predict(network, image)); scores = scores(:)' / max(sum(scores), eps); [~, index] = max(scores);
result = struct('level', index - 1, 'probabilities', scores);
end
