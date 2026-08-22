function result = runBackendOperation(operation, payload)
%RUNBACKENDOPERATION MATLAB/Compiler SDK boundary for the RETINA-AI backend.
% This function never labels prototype candidates or an unvalidated network as a
% clinical result. Deploy it with MATLAB Production Server or call it through
% MATLAB Engine for Python.

if isstring(payload) || ischar(payload)
    payload = jsondecode(payload);
end
if ~isstruct(payload)
    error('retinal:ServicePayload', 'Payload must be a struct or JSON object.');
end
operation = lower(string(operation));
config = defaultConfig();

switch operation
    case "quality"
        image = readImage(payload);
        quality = retinal.assessQuality(image, config);
        result = struct('quality_score', quality.qualityScore, ...
            'focus_score', quality.focusScore, 'illumination_score', quality.illuminationScore, ...
            'field_of_view_score', quality.fieldOfViewScore, 'artifact_score', quality.artifactScore, ...
            'contrast_score', quality.contrastScore, 'status', quality.status, ...
            'recapture_guidance', cellstr(quality.reasons), 'is_mock', false, ...
            'is_validated_model', false, 'experimental', true, ...
            'notice', 'Technical quality baseline; clinical validation is required.');
    case "structures"
        image = readImage(payload);
        structures = retinal.detectStructures(image, config);
        result = struct('optic_disc', pointRadius(structures.opticDisc), ...
            'fovea', point(structures.fovea), ...
            'vessels', struct('mask_available', false, 'probability_map_available', false, ...
            'confidence', structures.vesselFeatures.meanProbability), ...
            'vessel_density', structures.vesselFeatures.vesselDensity, ...
            'method', structures.method, 'is_mock', false, 'is_validated_model', false, ...
            'experimental', true, 'notice', 'Research baseline; validate against DRIVE before clinical use.');
    case "lesions"
        image = readImage(payload);
        structures = retinal.detectStructures(image, config);
        lesions = retinal.detectLesions(image, structures);
        result = struct('lesions', serializeLesions(lesions), 'is_mock', false, ...
            'is_validated_model', false, 'experimental', true, ...
            'notice', 'Prototype lesion candidates are not clinical findings.');
    case "grade"
        image = readImage(payload);
        requireValidatedClassifier(config);
        inference = retinal.runNeuralInference(image, config.models.classificationNetwork);
        probabilities = retinal.calibrateProbabilities(inference.scores, config.grading.confidenceTemperature);
        [confidence, index] = max(probabilities);
        labels = ["No DR", "Mild NPDR", "Moderate NPDR", "Severe NPDR", "Proliferative DR"];
        result = struct('dr_grade', index - 1, 'dr_label', labels(index), ...
            'referable', index - 1 >= config.grading.referableLevel, 'confidence', confidence, ...
            'calibrated_confidence', confidence, 'model_version', config.versions.model, ...
            'is_mock', false, 'is_validated_model', true);
    case "explainability"
        image = readImage(payload);
        requireValidatedClassifier(config);
        inference = retinal.runNeuralInference(image, config.models.classificationNetwork);
        probabilities = retinal.calibrateProbabilities(inference.scores, config.grading.confidenceTemperature);
        [confidence, index] = max(probabilities);
        labels = ["No DR", "Mild NPDR", "Moderate NPDR", "Severe NPDR", "Proliferative DR"];
        structures = retinal.detectStructures(image, config);
        lesionOutput = retinal.detectLesions(image, structures);
        grading = struct('level', index - 1, 'label', labels(index), 'referable', index - 1 >= config.grading.referableLevel, ...
            'confidence', confidence, 'probabilities', probabilities, 'reviewRequired', true);
        explanation = retinal.explainPrediction(grading, lesionOutput, retinal.assessQuality(image, config), structures, image, config);
        result = struct('lesions', serializeLesions(lesionOutput), ...
            'clinical_evidence', explanation.clinicalEvidence, ...
            'confidence', confidence, 'gradcam_available', explanation.gradCAM.available, ...
            'gradcam_method', explanation.gradCAM.method, 'is_mock', false, ...
            'is_validated_model', true, 'model_version', config.versions.model);
    case "simulation"
        scenario = simulationScenario(payload, config);
        output = retinal.simulateTelemedicine(scenario);
        result = struct('throughput', output.throughputAnnual, 'queue_length', output.queueLength, ...
            'waiting_time', output.waitingTimeHours, 'processing_utilization', output.processingUtilization, ...
            'ophthalmologist_utilization', output.ophthalmologistUtilization, ...
            'bandwidth_utilization', output.bandwidthUtilization, 'bottleneck', output.bottleneck, ...
            'staffing_recommendation', output.staffingRecommendation, 'is_mock', false, ...
            'is_validated_model', false, 'experimental', true);
    otherwise
        error('retinal:UnsupportedOperation', 'Unsupported backend operation: %s', operation);
end
end

function image = readImage(payload)
if ~isfield(payload, 'image_path')
    error('retinal:ImagePathRequired', 'Payload must contain image_path.');
end
path = string(payload.image_path);
if strlength(path) == 0 || ~isfile(path)
    error('retinal:ImageNotFound', 'The requested image file is unavailable.');
end
image = imread(path);
if ndims(image) ~= 3 || size(image, 3) < 3
    error('retinal:ColorImageRequired', 'A color fundus image is required.');
end
end

function value = point(item)
value = struct('x', item.centerXY(1), 'y', item.centerXY(2), 'confidence', item.confidence);
end

function value = pointRadius(item)
value = point(item); value.radius = item.radius;
end

function output = serializeLesions(lesions)
types = ["microaneurysm", "hardExudate", "softExudate", "hemorrhage", "neovascularization"];
names = ["MICROANEURYSM", "HARD_EXUDATE", "SOFT_EXUDATE", "HEMORRHAGE", "NEOVASCULARIZATION"];
output = struct('type', {}, 'x', {}, 'y', {}, 'width', {}, 'height', {}, 'area', {}, 'confidence', {}, 'anatomical_region', {}, 'experimental', {});
for typeIndex = 1:numel(types)
    candidates = lesions.(types(typeIndex));
    for candidateIndex = 1:numel(candidates)
        candidate = candidates(candidateIndex);
        output(end + 1) = struct('type', names(typeIndex), 'x', candidate.locationXY(1), ...
            'y', candidate.locationXY(2), 'width', candidate.size(1), 'height', candidate.size(2), ...
            'area', candidate.area, 'confidence', candidate.confidence, ...
            'anatomical_region', 'retina', 'experimental', true); %#ok<AGROW>
    end
end
end

function requireValidatedClassifier(config)
if isempty(config.models.classificationNetwork) || ~isfield(config.models, 'classificationValidated') || ~config.models.classificationValidated
    error('retinal:ModelUnavailable', ['No validated DR classifier is configured. Register a model only after ', ...
        'locked-test and clinical validation.']);
end
end

function scenario = simulationScenario(payload, config)
scenario = struct('name', "backend-request", 'annualPatients', config.workflow.annualPatients, ...
    'workingDays', config.workflow.workingDays, 'patientsPerDay', [], ...
    'cameraAcquisitionSeconds', config.workflow.cameraAcquisitionSeconds, 'imageSizeMB', config.workflow.imageSizeMB, ...
    'networkBandwidthMbps', config.workflow.bandwidthMbps, 'uploadLatencySeconds', config.workflow.uploadLatencySeconds, ...
    'aiProcessingSeconds', 60, 'recaptureRate', config.workflow.recaptureRate, ...
    'referableRate', config.workflow.referableRate, 'doctorReviewSeconds', config.workflow.doctorReviewSeconds, ...
    'numberOfDoctors', config.workflow.numberOfDoctors, 'numberOfAIServers', config.workflow.numberOfAIServers);
mapping = struct('annual_patients', 'annualPatients', 'working_days', 'workingDays', 'patients_per_day', 'patientsPerDay', ...
    'camera_acquisition_time', 'cameraAcquisitionSeconds', 'image_size', 'imageSizeMB', 'network_bandwidth', 'networkBandwidthMbps', ...
    'upload_latency', 'uploadLatencySeconds', 'ai_processing_time', 'aiProcessingSeconds', 'recapture_rate', 'recaptureRate', ...
    'referable_rate', 'referableRate', 'doctor_review_time', 'doctorReviewSeconds', 'number_of_doctors', 'numberOfDoctors', ...
    'number_of_ai_servers', 'numberOfAIServers');
fields = fieldnames(mapping);
for index = 1:numel(fields)
    if isfield(payload, fields{index}), scenario.(mapping.(fields{index})) = payload.(fields{index}); end
end
end
