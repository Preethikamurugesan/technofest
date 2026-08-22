function output = detectNeovascularization(image, structures, config)
%DETECTNEOVASCULARIZATION Specialized prototype pathway for neovascularization.
if nargin < 3, config = defaultConfig(); end
image = im2double(image);
if isfield(structures, 'vesselProbability')
    vesselProbability = structures.vesselProbability;
else
    [~, vesselProbability] = retinal.segmentVessels(image, config);
end
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
evidence = vesselProbability .* max(0, green - blue) .* max(0, 1 - red);
mask = evidence > 0.12;
candidates = retinal.lesionCandidates(mask, evidence, "neovascularization", 3);
output = struct('classification', ~isempty(candidates), 'candidates', candidates, ...
    'mask', mask, 'confidence', max([candidates.confidence], [], 'all'), ...
    'method', "vessel-density and abnormal-color prototype pathway", ...
    'status', "prototype; clinical performance not demonstrated");
if isempty(candidates), output.confidence = 0; end
end
