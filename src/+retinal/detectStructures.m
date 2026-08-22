function structures = detectStructures(image, config)
%DETECTSTRUCTURES Locate retinal landmarks and segment retinal vessels.
if nargin < 2, config = defaultConfig(); end
image = im2double(image);
if ndims(image) ~= 3 || size(image, 3) < 3
    error('retinal:ColorImageRequired', 'Structure detection expects an RGB fundus image.');
end
red = image(:, :, 1); green = image(:, :, 2); blue = image(:, :, 3);
[~, opticIndex] = max(red(:) + green(:) - blue(:));
[opticY, opticX] = ind2sub([size(image, 1), size(image, 2)], opticIndex);
[discRadius, discMask] = estimateDisc(red, green, blue, opticX, opticY);
[~, maculaIndex] = min(green(:) + 0.5 * red(:));
[maculaY, maculaX] = ind2sub([size(image, 1), size(image, 2)], maculaIndex);
structures = struct();
structures.retinalFOV = struct('mask', fieldMask(image), 'coverage', nnz(fieldMask(image)) / numel(fieldMask(image)), 'confidence', 0.70);
structures.opticDisc = struct('centerXY', [opticX opticY], 'radius', discRadius, ...
    'mask', discMask, 'confidence', 0.55);
structures.macula = struct('centerXY', [maculaX maculaY], 'confidence', 0.35);
structures.fovea = struct('centerXY', [maculaX maculaY], 'confidence', 0.30);
[vesselMask, vesselProbability, vesselMethod] = retinal.segmentVessels(image, config);
structures.vesselMask = vesselMask;
structures.vesselProbability = vesselProbability;
structures.vesselMap = vesselProbability;
structures.vesselFeatures = retinal.vesselFeatures(vesselMask, vesselProbability);
structures.vesselMethod = vesselMethod;
structures.method = "landmark baseline with injectable U-Net vessel segmentation";
end

function [radius, mask] = estimateDisc(red, green, blue, centerX, centerY)
radius = max(4, round(min(size(red)) * 0.08));
[x, y] = meshgrid(1:size(red, 2), 1:size(red, 1));
mask = (x - centerX) .^ 2 + (y - centerY) .^ 2 <= radius ^ 2;
end

function mask = fieldMask(image)
gray = 0.2989 * image(:, :, 1) + 0.5870 * image(:, :, 2) + 0.1140 * image(:, :, 3);
mask = gray > 0.03;
end
