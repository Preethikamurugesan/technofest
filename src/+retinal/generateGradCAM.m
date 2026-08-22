function gradCAM = generateGradCAM(image, model, targetLayer, classIndex)
%GENERATEGRADCAM Generate a classification attention map when supported.
if nargin < 3, targetLayer = ""; end
if nargin < 4, classIndex = []; end
gradCAM = struct('available', false, 'map', [], 'original', image, 'overlay', [], ...
    'targetLayer', string(targetLayer), 'method', "unavailable", ...
    'reason', "A trained model-specific Grad-CAM callback is required.");
if isempty(model)
    return
end
if isa(model, 'function_handle')
    map = model(image, targetLayer, classIndex);
else
    error('retinal:GradCAMCallbackRequired', ...
        'Provide a callback that returns a Grad-CAM map for the final classification model.');
end
if isempty(map) || ~isnumeric(map)
    error('retinal:InvalidGradCAMMap', 'Grad-CAM callback must return a numeric map.');
end
map = double(map);
if ndims(map) == 3, map = max(map, [], 3); end
map = mat2gray(map);
map = imresize(map, [size(image, 1), size(image, 2)]);
base = im2double(image);
if size(base, 3) == 1, base = repmat(base, 1, 1, 3); end
heat = cat(3, map, zeros(size(map)), zeros(size(map)));
overlay = min(1, 0.55 * base + 0.45 * heat);
gradCAM = struct('available', true, 'map', map, 'original', image, 'overlay', overlay, ...
    'targetLayer', string(targetLayer), 'method', "model-provided Grad-CAM callback", ...
    'reason', "");
end
