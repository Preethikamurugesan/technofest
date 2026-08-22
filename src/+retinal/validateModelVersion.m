function validation = validateModelVersion(model)
%VALIDATEMODELVERSION Validate complete model provenance and release metadata.
required = ["modelId", "modelName", "version", "checksum", ...
    "trainingDataset", "validationDataset", "testDataset", ...
    "trainingDate", "approvalStatus"];
missing = required(~isfield(model, cellstr(required)));
if ~isempty(missing)
    error('retinal:ModelVersionSchema', 'Missing model fields: %s', strjoin(missing, ', '));
end
textFields = ["modelId", "modelName", "version", "checksum", ...
    "trainingDataset", "validationDataset", "testDataset", "approvalStatus"];
for field = textFields
    if strlength(string(model.(field))) == 0
        error('retinal:ModelVersionFieldRequired', 'Model field is empty: %s', field);
    end
end
checksum = lower(string(model.checksum));
if strlength(checksum) ~= 64 || ~isempty(regexp(char(checksum), '[^0-9a-f]', 'once'))
    error('retinal:ModelChecksumInvalid', 'Model checksum must be a SHA-256 hexadecimal digest.');
end
if ~isdatetime(model.trainingDate) || ~isscalar(model.trainingDate)
    error('retinal:ModelTrainingDateInvalid', 'Training date must be a scalar datetime.');
end
validStatuses = ["DRAFT", "VALIDATION", "VALIDATED", "RETIRED"];
if ~ismember(upper(string(model.approvalStatus)), validStatuses)
    error('retinal:ModelApprovalStatusInvalid', 'Unsupported model approval status.');
end
validation = struct('valid', true, 'modelId', string(model.modelId), ...
    'version', string(model.version), 'checksum', checksum, ...
    'approvalStatus', upper(string(model.approvalStatus)), 'immutable', true);
end
