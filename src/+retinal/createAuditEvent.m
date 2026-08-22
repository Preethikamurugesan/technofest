function event = createAuditEvent(who, what, where, action, object, oldValue, newValue, reason)
%CREATEAUDITEVENT Create a complete, append-only clinical audit event.
if nargin < 8 || strlength(string(reason)) == 0
    error('retinal:AuditReasonRequired', 'Audit reason is required.');
end
required = {who, what, where, action, object};
if any(cellfun(@(value) strlength(string(value)) == 0, required))
    error('retinal:AuditFieldRequired', 'WHO, WHAT, WHERE, ACTION, and OBJECT are required.');
end
event = struct('who', string(who), 'what', string(what), ...
    'when', datetime('now', 'TimeZone', 'UTC'), 'where', string(where), ...
    'action', string(action), 'object', string(object), ...
    'oldValue', string(oldValue), 'newValue', string(newValue), ...
    'reason', string(reason));
end
