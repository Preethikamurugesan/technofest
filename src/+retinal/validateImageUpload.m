function validation = validateImageUpload(filePath, allowedRoot, maxBytes, scanCallback)
%VALIDATEIMAGEUPLOAD Validate and scan an upload before it enters the pipeline.
if nargin < 2 || isempty(allowedRoot), allowedRoot = pwd; end
if nargin < 3 || isempty(maxBytes), maxBytes = 25 * 1024 * 1024; end
if nargin < 4, scanCallback = []; end
filePath = char(string(filePath));
rootPath = char(string(allowedRoot));
if isempty(filePath) || ~isfile(filePath)
    error('retinal:UploadMissing', 'Uploaded image file does not exist.');
end
fileInfo = dir(filePath);
if fileInfo.bytes > maxBytes
    error('retinal:UploadTooLarge', 'Uploaded image exceeds the configured size limit.');
end
canonicalFile = char(java.io.File(filePath).getCanonicalPath());
canonicalRoot = char(java.io.File(rootPath).getCanonicalPath());
rootPrefix = [canonicalRoot filesep];
if ~strncmpi(canonicalFile, rootPrefix, numel(rootPrefix))
    error('retinal:UploadPathRejected', 'Image path is outside the approved upload directory.');
end
try
    metadata = imfinfo(canonicalFile);
    signature = fileSignature(canonicalFile);
    if ~signatureMatchesFormat(signature, metadata.Format)
        error('retinal:UploadSignatureRejected', 'File signature does not match a supported image format.');
    end
    image = imread(canonicalFile);
catch exception
    error('retinal:UploadInvalidImage', 'Image cannot be decoded: %s', exception.message);
end
if ndims(image) ~= 3 || size(image, 3) < 3
    error('retinal:UploadShapeRejected', 'Image must be a valid RGB raster.');
end
if ~isempty(scanCallback)
    if ~isa(scanCallback, 'function_handle') || ~isequal(scanCallback(canonicalFile), true)
        error('retinal:UploadScanRejected', 'Upload did not pass the configured security scan.');
    end
end
validation = struct('valid', true, 'path', string(canonicalFile), ...
    'bytes', fileInfo.bytes, 'format', string(metadata.Format), ...
    'width', size(image, 2), 'height', size(image, 1), ...
    'sha256', retinal.fileSha256(canonicalFile), 'signatureValidated', true, ...
    'scanStatus', ternary(isempty(scanCallback), "not configured", "passed"), ...
    'storagePolicy', "original must be stored immutably; processed image is a separate artifact");
end

function signature = fileSignature(filePath)
file = fopen(filePath, 'rb');
cleanup = onCleanup(@() fclose(file));
signature = fread(file, 12, '*uint8')';
end

function valid = signatureMatchesFormat(signature, format)
valid = false;
if strcmpi(format, 'png') && numel(signature) >= 8
    valid = isequal(signature(1:8), uint8([137 80 78 71 13 10 26 10]));
elseif any(strcmpi(format, {'jpeg', 'jpg'})) && numel(signature) >= 3
    valid = isequal(signature(1:3), uint8([255 216 255]));
elseif any(strcmpi(format, {'tif', 'tiff'})) && numel(signature) >= 4
    valid = isequal(signature(1:4), uint8([73 73 42 0])) || isequal(signature(1:4), uint8([77 77 0 42]));
end
end

function value = ternary(condition, trueValue, falseValue)
if condition, value = trueValue; else, value = falseValue; end
end
