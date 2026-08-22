function validation = validatePredictionRecord(record)
%VALIDATEPREDICTIONRECORD Validate immutable AI prediction persistence fields.
required = ["predictionId", "screeningId", "modelVersion", ...
    "preprocessingVersion", "predictedAt", "confidence", "aiGrade", "qualityScore"];
missing = required(~isfield(record, cellstr(required)));
if ~isempty(missing)
    error('retinal:PredictionRecordSchema', 'Missing prediction fields: %s', strjoin(missing, ', '));
end
if strlength(string(record.predictionId)) == 0 || strlength(string(record.screeningId)) == 0
    error('retinal:PredictionIdRequired', 'Prediction and screening IDs are required.');
end
if strlength(string(record.modelVersion)) == 0 || strlength(string(record.preprocessingVersion)) == 0
    error('retinal:VersionRequired', 'Model and preprocessing versions are required.');
end
if ~isscalar(record.confidence) || ~isfinite(record.confidence) || record.confidence < 0 || record.confidence > 1
    error('retinal:ConfidenceRange', 'Confidence must be between 0 and 1.');
end
if ~isscalar(record.qualityScore) || ~isfinite(record.qualityScore) || record.qualityScore < 0 || record.qualityScore > 100
    error('retinal:QualityScoreRange', 'Quality score must be between 0 and 100.');
end
if ~isscalar(record.aiGrade) || ~isfinite(record.aiGrade) || ~ismember(record.aiGrade, 0:4)
    error('retinal:GradeRange', 'AI grade must be an integer from 0 through 4.');
end
validation = struct('valid', true, 'immutable', true, 'screeningId', string(record.screeningId), ...
    'predictionId', string(record.predictionId), 'modelVersion', string(record.modelVersion), ...
    'preprocessingVersion', string(record.preprocessingVersion));
end
