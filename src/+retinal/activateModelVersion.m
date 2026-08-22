function [registry, event] = activateModelVersion(registry, modelId, actorId, reason)
%ACTIVATEMODELVERSION Explicitly activate an approved model version.
if nargin < 4 || strlength(string(reason)) == 0, error('retinal:ModelChangeReasonRequired', 'Reason is required.'); end
if nargin < 3 || strlength(string(actorId)) == 0, error('retinal:ModelChangeActorRequired', 'Approver identity is required.'); end
index = find(strcmp(string({registry.modelId}), string(modelId)), 1);
if isempty(index), error('retinal:ModelNotFound', 'Model version was not registered.'); end
if string(registry(index).approvalStatus) ~= "VALIDATED", error('retinal:ModelNotApproved', 'Only VALIDATED models may be activated.'); end
previous = find([registry.active], 1);
for item = 1:numel(registry), registry(item).active = false; end
registry(index).active = true;
event = struct('action', "MODEL ACTIVATED", 'actorId', string(actorId), ...
    'modelId', string(modelId), 'previousModelId', previousId(registry, previous), ...
    'timestamp', datetime('now', 'TimeZone', 'UTC'), 'reason', string(reason));
end

function id = previousId(registry, index)
if isempty(index), id = "none"; else, id = string(registry(index).modelId); end
end
