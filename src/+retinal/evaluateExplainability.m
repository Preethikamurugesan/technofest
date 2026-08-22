function evaluation = evaluateExplainability(scores)
%EVALUATEEXPLAINABILITY Summarize ophthalmologist 1-5 explanation ratings.
criteria = ["clinical relevance", "lesion correspondence", "AI verification", ...
    "evidence understandable", "screening usefulness"];
if ~isnumeric(scores) || size(scores, 2) ~= numel(criteria) || any(scores(:) < 1 | scores(:) > 5)
    error('retinal:ExplainabilityScores', 'Scores must be numeric N-by-5 values from 1 through 5.');
end
meanScore = mean(scores, 1);
medianScore = median(scores, 1);
if size(scores, 1) > 1
    agreement = mean(pdist(scores, 'cityblock') <= 2);
else
    agreement = NaN;
end
evaluation = struct('criteria', criteria, 'meanScore', meanScore, ...
    'medianScore', medianScore, 'overallMean', mean(scores, 'all'), ...
    'overallMedian', median(scores, 'all'), 'interRaterAgreement', agreement, ...
    'scale', "1-5 ophthalmologist rating", ...
    'status', "measured only after clinician evaluation; no usefulness claim by default");
end
