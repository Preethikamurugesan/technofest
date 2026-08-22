function report = deployScreening(imageFile, patientId, config)
%DEPLOYSCREENING Deployment entry point for Compiler or Production Server.
% Keep file I/O and service invocation here; package this function with MATLAB Compiler.
if nargin < 2 || isempty(patientId), patientId = "redacted"; end
if nargin < 3, config = defaultConfig(); end
image = imread(imageFile);
upload = retinal.validateImageUpload(imageFile, config.data.root, config.security.maxUploadBytes, ...
	config.security.uploadScanCallback);
patient = struct('id', string(patientId), 'sourceFile', string(imageFile));
result = retinal.screenImage(image, patient, config);
result.imageEvidence = retinal.storeImageEvidence(imageFile, result.processedImage, ...
	config.security.uploadStorageRoot, upload);
report = result.report;
end
