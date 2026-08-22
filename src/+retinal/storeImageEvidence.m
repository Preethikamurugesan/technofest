function evidence = storeImageEvidence(originalPath, processedImage, storageRoot, uploadValidation)
%STOREIMAGEEVIDENCE Preserve original evidence and write a separate processed artifact.
if nargin < 4 || ~isstruct(uploadValidation) || ~uploadValidation.valid
    error('retinal:UploadMustBeValidated', 'Validate the original upload before storage.');
end
if nargin < 3 || isempty(storageRoot), error('retinal:StorageRootRequired', 'Storage root is required.'); end
if ~isfile(originalPath), error('retinal:OriginalImageMissing', 'Original image is missing.'); end
if ~isfield(uploadValidation, 'sha256') || strlength(string(uploadValidation.sha256)) ~= 64
    error('retinal:OriginalHashRequired', 'Original SHA-256 is required.');
end
if ~isfolder(storageRoot), mkdir(storageRoot); end
originalDir = fullfile(storageRoot, 'original');
processedDir = fullfile(storageRoot, 'processed');
if ~isfolder(originalDir), mkdir(originalDir); end
if ~isfolder(processedDir), mkdir(processedDir); end
hash = char(uploadValidation.sha256);
originalTarget = fullfile(originalDir, [hash '.original']);
processedTarget = fullfile(processedDir, [hash '.processed.png']);
if isfile(originalTarget)
    if ~strcmpi(retinal.fileSha256(originalTarget), hash)
        error('retinal:OriginalEvidenceConflict', 'Existing original evidence hash does not match.');
    end
else
    [copied, message] = copyfile(originalPath, originalTarget, 'f');
    if ~copied, error('retinal:OriginalEvidenceStoreFailed', '%s', message); end
end
if ~isfile(processedTarget)
    imwrite(im2uint8(min(1, max(0, processedImage))), processedTarget, 'png');
end
evidence = struct('originalPath', string(originalTarget), ...
    'originalSha256', string(retinal.fileSha256(originalTarget)), ...
    'originalImmutable', true, 'processedPath', string(processedTarget), ...
    'processedSha256', string(retinal.fileSha256(processedTarget)), ...
    'separateArtifacts', true, 'storagePolicy', "original evidence is write-once; processed image is separate");
end
