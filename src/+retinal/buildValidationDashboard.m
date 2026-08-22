function dashboard = buildValidationDashboard(internalEvaluation, externalEvaluation, qualityStrata, modelVersion, datasetVersion, evaluationDate)
%BUILDVALIDATIONDASHBOARD Build a developer/clinical validation dashboard payload.
if nargin < 1, internalEvaluation = struct(); end
if nargin < 2, externalEvaluation = struct(); end
if nargin < 3, qualityStrata = struct(); end
if nargin < 4 || isempty(modelVersion), modelVersion = "not measured"; end
if nargin < 5 || isempty(datasetVersion), datasetVersion = "not measured"; end
if nargin < 6 || isempty(evaluationDate), evaluationDate = NaT; end
requiredMetrics = ["sensitivity", "specificity", "rocAuc", "f1", "quadraticWeightedKappa", ...
    "calibration", "confusionMatrix", "perClassPerformance"];
dashboard = struct('modelVersion', string(modelVersion), 'datasetVersion', string(datasetVersion), ...
    'evaluationDate', evaluationDate, 'internalTest', metricPanel(internalEvaluation, requiredMetrics), ...
    'externalValidation', metricPanel(externalEvaluation, requiredMetrics), ...
    'imageQualityStratification', qualityStrata, 'status', ...
    "measurement dashboard; no performance or clinical-usefulness claim is inferred");
end

function panel = metricPanel(evaluation, requiredMetrics)
panel = struct();
for metric = requiredMetrics
    panel.(metric) = notMeasured(metric);
end
if isempty(fieldnames(evaluation)), return; end
if isfield(evaluation, 'referable')
    for metric = ["sensitivity", "specificity", "rocAuc", "f1"]
        if isfield(evaluation.referable, metric), panel.(metric) = evaluation.referable.(metric); end
    end
end
if isfield(evaluation, 'fiveClass')
    if isfield(evaluation.fiveClass, 'quadraticWeightedKappa'), panel.quadraticWeightedKappa = evaluation.fiveClass.quadraticWeightedKappa; end
    if isfield(evaluation.fiveClass, 'perClassPerformance'), panel.perClassPerformance = evaluation.fiveClass.perClassPerformance; end
end
if isfield(evaluation, 'confusionMatrix'), panel.confusionMatrix = evaluation.confusionMatrix; end
if isfield(evaluation, 'calibration'), panel.calibration = evaluation.calibration; end
end

function value = notMeasured(metric)
value = struct('metric', metric, 'value', NaN, 'status', "not measured");
end
