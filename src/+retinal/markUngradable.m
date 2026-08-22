function result = markUngradable(result, reviewerId, reason)
%MARKUNGRADABLE Record a clinician decision that the image cannot be graded.
if nargin < 2 || strlength(string(reviewerId)) == 0
    error('retinal:ReviewerRequired', 'A reviewer identifier is required.');
end
if nargin < 3 || strlength(string(reason)) == 0
    error('retinal:UngradableReasonRequired', 'A reason is required.');
end
result.decisionState = "IMAGE UNGRADABLE";
result.grading.finalLevel = NaN;
result.grading.finalLabel = "ungradable";
result.grading.finalReferable = false;
result.report.decisionState = "IMAGE UNGRADABLE";
result.report.gradability = "reject";
result.report.reviewStatus = "Image marked ungradable by clinician";
result.report.recaptureGuidance = "Recapture with centered optic disc, adequate illumination, and no motion blur.";
result.report.override = struct('applied', true, 'level', [], ...
    'reviewerId', string(reviewerId), 'reason', string(reason));
where = getField(result.patient, 'site', "clinical review");
event = retinal.createAuditEvent(reviewerId, "ophthalmologist marked image ungradable", where, ...
    "IMAGE UNGRADABLE", "image grade", "AI grade available", "ungradable", reason);
result.audit.events(end + 1) = event;
end

function value = getField(source, name, fallback)
if isfield(source, name), value = source.(name); else, value = fallback; end
end
