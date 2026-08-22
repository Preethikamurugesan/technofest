function result = recordReviewDecision(result, decision, reviewerId, reason)
%RECORDREVIEWDECISION Record an ophthalmologist review disposition.
decision = upper(string(decision));
if ~any(decision == ["AI ACCEPT", "AI MODIFY"])
    error('retinal:InvalidReviewDecision', 'Decision must be AI ACCEPT or AI MODIFY.');
end
if nargin < 3 || strlength(string(reviewerId)) == 0
    error('retinal:ReviewerRequired', 'A reviewer identifier is required.');
end
if nargin < 4 || strlength(string(reason)) == 0
    error('retinal:ReviewReasonRequired', 'A review reason is required.');
end
result.decisionState = decision;
result.report.decisionState = decision;
result.report.reviewStatus = decision + " recorded";
where = getField(result.patient, 'site', "clinical review");
event = retinal.createAuditEvent(reviewerId, "ophthalmologist reviewed AI assessment", where, ...
    decision, "AI screening decision", "pending", decision, reason);
result.audit.events(end + 1) = event;
end

function value = getField(source, name, fallback)
if isfield(source, name), value = source.(name); else, value = fallback; end
end
