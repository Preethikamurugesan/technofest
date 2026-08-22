function output = detectHemorrhages(image, config)
%DETECTHEMORRHAGES Detect and localize hemorrhage candidates.
if nargin < 2, config = defaultConfig(); end
image = im2double(image);
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
evidence = max(0, (1 - green) .* (red - 0.5 * (green + blue)));
threshold = 0.10;
if isfield(config, 'lesions') && isfield(config.lesions, 'hemorrhageThreshold')
    threshold = config.lesions.hemorrhageThreshold;
end
mask = evidence > threshold;
candidates = retinal.lesionCandidates(mask, evidence, "hemorrhage", 2);
output = struct('classification', ~isempty(candidates), 'candidates', candidates, ...
    'mask', mask, 'confidence', max([candidates.confidence], [], 'all'), ...
    'method', "full-resolution hemorrhage candidate detection", 'status', "prototype");
if isempty(candidates), output.confidence = 0; end
end
