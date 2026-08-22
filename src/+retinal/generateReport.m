function report = generateReport(patient, sourceQuality, workingQuality, enhancement, grading, explanation)
%GENERATEREPORT Create a compact screening report for clinician review.
report = struct();
report.patientId = getField(patient, 'id', "redacted");
report.generatedAt = datetime('now');
report.title = "AI Screening Result";
report.assessmentType = "AI-Assisted Assessment";
report.disclaimer = "AI output is not a diagnosis. The ophthalmologist is the final clinical decision-maker.";
report.gradability = workingQuality.decision;
report.sourceQualityScore = sourceQuality.qualityScore;
report.sourceQualityStatus = sourceQuality.status;
report.qualityScore = workingQuality.qualityScore;
report.qualityStatus = workingQuality.status;
report.qualityMetrics = struct('focus', workingQuality.focusScore, ...
    'blur', workingQuality.blurScore, 'illumination', workingQuality.illuminationScore, ...
    'exposure', workingQuality.exposureScore, 'fieldOfView', workingQuality.fieldOfViewScore, ...
    'retinalCoverage', workingQuality.retinalCoverageScore, 'artifact', workingQuality.artifactScore, ...
    'contrast', workingQuality.contrastScore, 'color', workingQuality.colorQualityScore, ...
    'cameraDegradation', workingQuality.cameraDegradationScore);
report.qualityFeedback = workingQuality.feedback;
report.recaptureGuidance = "";
if workingQuality.decision == "reject"
    report.recaptureGuidance = "Recapture with centered optic disc, adequate illumination, and no motion blur.";
elseif enhancement.applied
    report.recaptureGuidance = "Borderline image enhanced; consider recapture if clinical findings conflict.";
end
report.severity = grading.label;
report.referableDR = grading.referable;
report.referableLabel = ternary(grading.referable, "Referable DR: Yes", "Referable DR: No");
report.confidence = grading.confidence;
report.reviewStatus = ternary(grading.reviewRequired, "Clinical Review Required", "AI-assisted result available for clinical review");
report.explanation = explanation.factors;
report.override = struct('applied', false, 'level', [], 'reviewerId', "", 'reason', "");
end

function value = getField(valueStruct, fieldName, fallback)
if isfield(valueStruct, fieldName), value = valueStruct.(fieldName); else, value = fallback; end
end

function value = ternary(condition, trueValue, falseValue)
if condition, value = trueValue; else, value = falseValue; end
end
