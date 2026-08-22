function output = detectExudates(image, config)
%DETECTEXUDATES Detect hard and soft exudate regions.
if nargin < 2, config = defaultConfig(); end
image = im2double(image);
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
brightness = (red + green) / 2 - blue;
hardEvidence = max(0, brightness);
softEvidence = max(0, brightness .* (green > red * 0.75));
hardMask = hardEvidence > 0.35;
softMask = softEvidence > 0.25;
output = struct();
output.hard = regionOutput(hardMask, hardEvidence, "hard exudate");
output.soft = regionOutput(softMask, softEvidence, "soft exudate");
output.mask = hardMask | softMask;
output.boundingRegion = boundingRegion(output.mask);
output.lesionArea = nnz(output.mask);
output.confidence = max([output.hard.confidence, output.soft.confidence], [], 'all');
output.method = "full-resolution color and intensity segmentation";
end

function region = regionOutput(mask, evidence, type)
region = struct('candidates', retinal.lesionCandidates(mask, evidence, type, 2), ...
    'mask', mask, 'boundingRegion', boundingRegion(mask), 'lesionArea', nnz(mask), ...
    'confidence', max(evidence(mask), [], 'all'));
if isempty(region.confidence), region.confidence = 0; end
end

function region = boundingRegion(mask)
[row, column] = find(mask);
if isempty(row), region = [0 0 0 0]; return; end
region = [min(column) min(row) max(column) - min(column) + 1 max(row) - min(row) + 1];
end
