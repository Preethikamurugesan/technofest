function inference = runNeuralInference(image, model, classNames)
%RUNNEURALINFERENCE Adapt a trained network to the screening service contract.
% The model is injected so training and deployment remain outside the UI.
if nargin < 3 || isempty(classNames)
    classNames = ["no DR", "mild NPDR", "moderate NPDR", "severe NPDR", "PDR"];
end
if isempty(model)
    inference = struct('available', false, 'label', "", 'level', NaN, ...
        'confidence', NaN, 'scores', [], 'method', "heuristic pipeline");
    return
end
if isa(model, 'function_handle')
    scores = model(image);
elseif exist('classify', 'file') == 2
    [~, scores] = classify(model, image);
else
    error('retinal:InferenceUnavailable', 'A supported network or function handle is required.');
end
if isa(scores, 'dlarray')
    scores = extractdata(scores);
end
scores = double(gather(scores));
if isvector(scores), scores = reshape(scores, 1, []); end
[confidence, index] = max(scores, [], 2);
index = min(index, numel(classNames));
inference = struct('available', true, 'label', classNames(index), ...
    'level', index - 1, 'confidence', confidence, 'scores', scores, ...
    'method', "Deep Learning Toolbox adapter");
end
