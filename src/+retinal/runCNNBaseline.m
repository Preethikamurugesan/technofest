function prediction = runCNNBaseline(image, model, classNames)
%RUNCNNBASELINE Run a simple end-to-end CNN baseline for comparison only.
if nargin < 3 || isempty(classNames)
    classNames = ["no DR", "mild NPDR", "moderate NPDR", "severe NPDR", "PDR"];
end
if isempty(model)
    error('retinal:CNNModelRequired', 'Inject a trained end-to-end CNN for baseline evaluation.');
end
if isa(model, 'function_handle')
    scores = model(image);
elseif exist('classify', 'file') == 2
    [~, scores] = classify(model, image);
else
    error('retinal:CNNInferenceUnavailable', 'A supported CNN or function handle is required.');
end
if isa(scores, 'dlarray'), scores = extractdata(scores); end
scores = double(gather(scores));
scores = reshape(scores, 1, []);
if numel(scores) ~= 5
    error('retinal:CNNFiveClassRequired', 'The CNN baseline must return five class scores.');
end
scores = scores / max(sum(scores), eps);
[confidence, index] = max(scores);
prediction = struct('level', index - 1, 'label', classNames(index), ...
    'confidence', confidence, 'probabilities', scores, ...
    'architecture', "end-to-end CNN baseline", ...
    'explainability', "image-level model output; no native stage evidence");
end
