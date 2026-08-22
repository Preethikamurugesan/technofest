function calibrated = calibrateProbabilities(probabilities, temperature)
%CALIBRATEPROBABILITIES Apply temperature scaling to class scores.
if nargin < 2 || isempty(temperature), temperature = 1.0; end
if ~isscalar(temperature) || temperature <= 0
    error('retinal:InvalidTemperature', 'Temperature must be a positive scalar.');
end
probabilities = double(probabilities);
if any(~isfinite(probabilities), 'all') || any(probabilities < 0, 'all')
    error('retinal:InvalidProbabilities', 'Scores must be finite and non-negative.');
end
rowSums = sum(probabilities, 2);
probabilities = probabilities ./ max(rowSums, eps);
logits = log(max(probabilities, realmin));
logits = logits / temperature;
logits = logits - max(logits, [], 2);
calibrated = exp(logits);
calibrated = calibrated ./ sum(calibrated, 2);
end
