function result = simulateTelemedicine(scenario)
%SIMULATETELEMEDICINE Simulate district throughput and capacity analytically.
required = ["annualPatients", "workingDays", "cameraAcquisitionSeconds", "imageSizeMB", ...
    "networkBandwidthMbps", "uploadLatencySeconds", "aiProcessingSeconds", ...
    "recaptureRate", "referableRate", "doctorReviewSeconds", ...
    "numberOfDoctors", "numberOfAIServers"];
missing = required(~isfield(scenario, cellstr(required)));
if ~isempty(missing), error('retinal:SimulationSchema', 'Missing scenario fields: %s', strjoin(missing, ', ')); end
if scenario.annualPatients < 0 || scenario.workingDays <= 0 || scenario.recaptureRate < 0 || scenario.recaptureRate >= 1
    error('retinal:SimulationParameters', 'Patients, working days, and recapture rate are invalid.');
end
if scenario.numberOfDoctors < 1 || scenario.numberOfAIServers < 1
    error('retinal:SimulationCapacity', 'At least one doctor and AI server are required.');
end
patientsPerDay = scenario.annualPatients / scenario.workingDays;
if ~isempty(scenario.patientsPerDay), patientsPerDay = scenario.patientsPerDay; end
captureCapacity = 86400 / scenario.cameraAcquisitionSeconds;
networkCapacity = scenario.networkBandwidthMbps * 1e6 / 8 / (scenario.imageSizeMB * 1e6 + scenario.uploadLatencySeconds * scenario.networkBandwidthMbps * 1e6 / 8);
aiCapacity = scenario.numberOfAIServers * 3600 / scenario.aiProcessingSeconds;
reviewCapacity = scenario.numberOfDoctors * 3600 / scenario.doctorReviewSeconds;
inputRate = patientsPerDay / 8;
recaptureRatePerHour = inputRate * scenario.recaptureRate / max(1 - scenario.recaptureRate, eps);
networkArrival = inputRate + recaptureRatePerHour;
stageCapacity = [captureCapacity / 8, networkCapacity * 3600, aiCapacity, reviewCapacity];
utilization = [inputRate / stageCapacity(1), networkArrival / stageCapacity(2), ...
    networkArrival / stageCapacity(3), networkArrival * scenario.referableRate / stageCapacity(4)];
stageNames = ["fundus acquisition", "network upload", "AI processing", "ophthalmologist review"];
[maxUtilization, bottleneckIndex] = max(utilization);
throughputPerHour = min([inputRate, stageCapacity]);
throughputAnnual = min(scenario.annualPatients, throughputPerHour * 8 * scenario.workingDays * (1 - scenario.recaptureRate));
queueLength = max(0, networkArrival - stageCapacity) .* 8;
waitingHours = queueLength ./ max(stageCapacity, eps);
result = struct('scenario', scenario.name, 'annualPatients', scenario.annualPatients, ...
    'patientsPerDay', patientsPerDay, 'throughputAnnual', throughputAnnual, ...
    'throughputPerHour', throughputPerHour, 'recapturePatientsAnnual', scenario.annualPatients * scenario.recaptureRate, ...
    'referableCasesAnnual', throughputAnnual * scenario.referableRate, ...
    'queueLength', struct('names', stageNames, 'values', queueLength), ...
    'waitingTimeHours', struct('names', stageNames, 'values', waitingHours), ...
    'processingUtilization', utilization(3), 'ophthalmologistUtilization', utilization(4), ...
    'bandwidthUtilization', utilization(2), 'acquisitionUtilization', utilization(1), ...
    'bottleneck', stageNames(bottleneckIndex), 'bottleneckUtilization', maxUtilization, ...
    'target100kMet', throughputAnnual >= 100000, ...
    'staffingRecommendation', recommendation(maxUtilization, stageNames(bottleneckIndex), scenario));
end

function text = recommendation(utilization, bottleneck, scenario)
if utilization <= 0.80
    text = "Capacity is within the 80% planning target.";
elseif bottleneck == "ophthalmologist review"
    text = "Add ophthalmologist coverage or reduce review time; current review capacity is the bottleneck.";
elseif bottleneck == "AI processing"
    text = "Add AI servers or optimize processing time; current AI capacity is the bottleneck.";
elseif bottleneck == "network upload"
    text = "Increase bandwidth or reduce image payload/upload latency; network is the bottleneck.";
else
    text = "Add cameras or acquisition staff; capture capacity is the bottleneck.";
end
end
