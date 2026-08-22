function [registry, event] = rollbackModelVersion(registry, targetModelId, actorId, reason)
%ROLLBACKMODELVERSION Roll back explicitly to a prior validated version.
if nargin < 4 || strlength(string(reason)) == 0, error('retinal:RollbackReasonRequired', 'Rollback reason is required.'); end
if nargin < 3 || strlength(string(actorId)) == 0, error('retinal:RollbackActorRequired', 'Operator identity is required.'); end
current = find([registry.active], 1);
target = find(strcmp(string({registry.modelId}), string(targetModelId)), 1);
if isempty(target), error('retinal:RollbackTargetNotFound', 'Rollback target is not registered.'); end
if string(registry(target).approvalStatus) ~= "VALIDATED", error('retinal:RollbackTargetNotApproved', 'Rollback target must be VALIDATED.'); end
for index = 1:numel(registry), registry(index).active = false; end
registry(target).active = true;
event = struct('action', "MODEL ROLLBACK", 'actorId', string(actorId), ...
    'modelId', string(targetModelId), 'previousModelId', previousId(registry, current), ...
    'timestamp', datetime('now', 'TimeZone', 'UTC'), 'reason', string(reason));
end

function id = previousId(registry, index)
if isempty(index), id = "none"; else, id = string(registry(index).modelId); end
end
