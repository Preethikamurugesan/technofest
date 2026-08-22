function layers = createVesselUNet(inputSize)
%CREATEVESSELUNET Create a U-Net layer graph for binary vessel segmentation.
if nargin < 1, inputSize = [584 565 3]; end
if exist('unetLayers', 'file') ~= 2
    error('retinal:DeepLearningToolboxRequired', 'unetLayers requires Deep Learning Toolbox.');
end
classes = ["background", "vessel"];
layers = unetLayers(inputSize, numel(classes), 'EncoderDepth', 4);
end
