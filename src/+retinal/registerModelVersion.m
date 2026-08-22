function registry = registerModelVersion(registry, model)
%REGISTERMODELVERSION Append a validated model version without replacement.
retinal.validateModelVersion(model);
if nargin < 1 || isempty(registry)
    registry = struct('modelId', {}, 'modelName', {}, 'version', {}, 'checksum', {}, ...
        'trainingDataset', {}, 'validationDataset', {}, 'testDataset', {}, ...
        'trainingDate', {}, 'approvalStatus', {}, 'active', {}, 'registeredAt', {});
end
if any(strcmp(string({registry.modelId}), string(model.modelId)))
    error('retinal:DuplicateModelId', 'Model ID already exists; versions are immutable.');
end
model.active = false;
model.registeredAt = datetime('now', 'TimeZone', 'UTC');
registry(end + 1) = model;
end
