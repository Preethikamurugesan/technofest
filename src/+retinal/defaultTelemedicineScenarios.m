function scenarios = defaultTelemedicineScenarios()
%DEFAULTTELEMEDICINESCENARIOS Define comparable district deployment scenarios.
base = struct('name', "Baseline", 'annualPatients', 100000, 'workingDays', 300, ...
    'patientsPerDay', [], 'cameraAcquisitionSeconds', 120, 'imageSizeMB', 4, ...
    'networkBandwidthMbps', 100, 'uploadLatencySeconds', 2, 'aiProcessingSeconds', 8, ...
    'recaptureRate', 0.10, 'referableRate', 0.20, 'doctorReviewSeconds', 120, ...
    'numberOfDoctors', 8, 'numberOfAIServers', 8);
scenarios = base;
scenarios(1).name = "Baseline district";
scenarios(2) = base;
scenarios(2).name = "Low-bandwidth PHC";
scenarios(2).networkBandwidthMbps = 20;
scenarios(2).numberOfDoctors = 6;
scenarios(2).numberOfAIServers = 4;
scenarios(3) = base;
scenarios(3).name = "Scaled district";
scenarios(3).networkBandwidthMbps = 200;
scenarios(3).numberOfDoctors = 12;
scenarios(3).numberOfAIServers = 16;
end
