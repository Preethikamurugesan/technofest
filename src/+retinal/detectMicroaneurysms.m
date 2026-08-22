function output = detectMicroaneurysms(image, config)
%DETECTMICROANEURYSMS High-resolution, multi-scale microaneurysm candidates.
if nargin < 2, config = defaultConfig(); end
image = im2double(image);
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
redness = max(0, red - 0.5 * (green + blue));
% Preserve native resolution; small lesions are evaluated at multiple blur scales.
scales = [0.6 1.0 1.6];
evidence = zeros(size(red));
for scale = scales
    if exist('imgaussfilt', 'file') == 2
        local = imgaussfilt(redness, scale);
    else
        local = redness;
    end
    evidence = max(evidence, local);
end
threshold = 0.28;
if isfield(config, 'lesions') && isfield(config.lesions, 'microaneurysmThreshold')
    threshold = config.lesions.microaneurysmThreshold;
end
candidateMask = evidence > threshold;
if exist('bwareaopen', 'file') == 2
    candidateMask = bwareaopen(candidateMask, 1);
end
candidates = retinal.lesionCandidates(candidateMask, evidence, "microaneurysm", 1);
output = struct('candidates', candidates, 'mask', candidateMask, 'evidenceMap', evidence, ...
    'method', "native-resolution multi-scale candidate generation", ...
    'resolutionPolicy', "no excessive downsampling", 'status', "prototype");
end
