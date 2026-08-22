function [vesselMask, vesselProbability, method] = segmentVessels(image, config)
%SEGMENTVESSELS Segment retinal vessels with an injectable U-Net baseline.
if nargin < 2, config = defaultConfig(); end
image = im2double(image);
model = [];
if isfield(config, 'models') && isfield(config.models, 'vesselNetwork')
    model = config.models.vesselNetwork;
end
if ~isempty(model)
    if isa(model, 'function_handle')
        vesselProbability = model(image);
    elseif exist('semanticseg', 'file') == 2
        labels = semanticseg(image, model);
        vesselProbability = double(labels == categorical("vessel"));
    else
        error('retinal:VesselModelUnavailable', 'A U-Net model requires semanticseg or a function handle.');
    end
    method = "injected U-Net vessel segmentation";
else
    green = image(:, :, 2);
    red = image(:, :, 1);
    vesselProbability = mat2gray(max(0, green - red));
    method = "interpretable vessel-enhancement fallback; benchmark before clinical use";
end
if ndims(vesselProbability) == 3, vesselProbability = vesselProbability(:, :, 1); end
vesselProbability = max(0, min(1, double(vesselProbability)));
threshold = 0.50;
if isfield(config, 'structures') && isfield(config.structures, 'vesselThreshold')
    threshold = config.structures.vesselThreshold;
end
vesselMask = vesselProbability >= threshold;
end
