function result = applyOverride(result, level, reviewerId, reason)
%APPLYOVERRIDE Record an ophthalmologist override without erasing AI output.
validateattributes(level, {'numeric'}, {'scalar', 'integer', '>=', 0, '<=', 4});
if nargin < 3 || strlength(string(reviewerId)) == 0
    error('retinal:ReviewerRequired', 'A reviewer identifier is required.');
end
if nargin < 4 || strlength(string(reason)) == 0
    error('retinal:OverrideReasonRequired', 'An override reason is required.');
end
labels = ["no DR", "mild NPDR", "moderate NPDR", "severe NPDR", "PDR"];
result.grading.finalLevel = level;
oldLevel = result.grading.level;
result.grading.finalLabel = labels(level + 1);
result.grading.finalReferable = level >= 2;
result.decisionState = "CLINICAL OVERRIDE";
result.report.severity = labels(level + 1);
result.report.referableDR = level >= 2;
result.report.referableLabel = ternary(level >= 2, "Referable DR: Yes", "Referable DR: No");
result.report.decisionState = "CLINICAL OVERRIDE";
result.report.reviewStatus = "Clinical Override Recorded";
result.report.override = struct('applied', true, 'level', level, ...
    'reviewerId', string(reviewerId), 'reason', string(reason));
where = getField(result.patient, 'site', "clinical review");
event = retinal.createAuditEvent(reviewerId, "ophthalmologist changed AI grade", where, ...
    "CLINICAL OVERRIDE", "DR grade", oldLevel, level, reason);
result.audit.events(end + 1) = event;
end

function value = getField(source, name, fallback)
if isfield(source, name), value = source.(name); else, value = fallback; end
end

function value = ternary(condition, trueValue, falseValue)
if condition, value = trueValue; else, value = falseValue; end
end
