function capabilities = detectToolboxes()
%DETECTTOOLBOXES Report optional MATLAB capabilities for this deployment.
required = ["Image Processing Toolbox", "Computer Vision Toolbox", ...
    "Deep Learning Toolbox", "Medical Imaging Toolbox", ...
    "Statistics and Machine Learning Toolbox", "Simulink", "SimEvents"];
capabilities = struct();
capabilities.required = required;
capabilities.available = false(size(required));
for index = 1:numel(required)
    capabilities.available(index) = license('test', licenseId(required(index)));
end
capabilities.imageProcessing = capabilities.available(1);
capabilities.computerVision = capabilities.available(2);
capabilities.deepLearning = capabilities.available(3);
capabilities.medicalImaging = capabilities.available(4);
capabilities.statisticsAndMachineLearning = capabilities.available(5);
capabilities.simulink = capabilities.available(6);
capabilities.simEvents = capabilities.available(7);
capabilities.productionServer = license('test', 'MPS');
capabilities.compiler = license('test', 'Compiler');
end

function id = licenseId(toolboxName)
ids = struct('Image_Processing_Toolbox', 'image_toolbox', ...
    'Computer_Vision_Toolbox', 'video_and_image_blockset', ...
    'Deep_Learning_Toolbox', 'neural_network_toolbox', ...
    'Medical_Imaging_Toolbox', 'medical_imaging_toolbox', ...
    'Statistics_and_Machine_Learning_Toolbox', 'statistics_toolbox', ...
    'Simulink', 'simulink', 'SimEvents', 'SimEvents');
field = matlab.lang.makeValidName(toolboxName);
if isfield(ids, field), id = ids.(field); else, id = ''; end
end
