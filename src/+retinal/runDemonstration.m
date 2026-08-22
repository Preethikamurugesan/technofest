function demonstration = runDemonstration()
%RUNDEMONSTRATION Execute the complete synthetic telemedicine demonstration.
% This demonstration uses research baselines and does not claim clinical performance.
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
config = defaultConfig();
identity = struct('verified', true, 'issuer', config.security.oidcIssuer, ...
    'audience', config.security.oidcAudience, 'subject', "operator-demo", ...
    'roles', "PHC_OPERATOR", 'mfaVerified', false);
authentication = retinal.authorizeRequest(identity, "RUN_SCREENING");
screening = struct('id', "DEMO-SCR-001", 'patientId', "PSEUDO-001", ...
    'site', "District-A", 'eye', "Both", 'age', "", 'sex', "Not specified");
image = demoFundus(512, 512);
imageQuality = retinal.assessQuality(image, config);
[result] = retinal.screenImage(image, screening, config);
if result.workingQuality.decision == "reject"
    review = retinal.markUngradable(result, "ophthalmologist-demo", ...
        "Synthetic demonstration image is not clinically gradable.");
    finalDecision = "IMAGE UNGRADABLE";
else
    review = retinal.recordReviewDecision(result, "AI ACCEPT", "ophthalmologist-demo", ...
        "Clinical review accepted the AI-assisted screening result.");
    review.grading.finalLevel = review.grading.level;
    review.grading.finalLabel = review.grading.label;
    review.grading.finalReferable = review.grading.referable;
    review.report.finalGrade = review.grading.finalLabel;
    finalDecision = "AI ACCEPT";
end
scenarios = retinal.defaultTelemedicineScenarios();
workload = retinal.compareTelemedicineScenarios(scenarios);
statistics = struct('totalScreened', 1, 'referableCases', double(review.grading.referable), ...
    'ungradableCases', double(finalDecision == "IMAGE UNGRADABLE"), ...
    'pendingReviews', 0, 'simulationScenario', workload.scenarios(1).scenario);
demonstration = struct('authentication', authentication, 'screening', screening, ...
    'imageQuality', imageQuality, 'result', review, 'finalDecision', finalDecision, ...
    'workload', workload, 'dashboardStatistics', statistics, ...
    'status', "synthetic end-to-end demonstration; research baselines and no clinical performance claim");
end

function image = demoFundus(height, width)
[x, y] = meshgrid(linspace(-1, 1, width), linspace(-1, 1, height));
field = (x .^ 2 + y .^ 2) < 0.95;
red = 0.36 + 0.16 * exp(-(x .^ 2 + y .^ 2) / 0.7);
green = 0.18 + 0.10 * exp(-(x .^ 2 + y .^ 2) / 0.7);
blue = 0.10 + 0.05 * exp(-(x .^ 2 + y .^ 2) / 0.7);
image = cat(3, red, green, blue);
image = image .* field + 0.02 * ~field;
image(190:195, 260:265, 1) = 0.95;
image(190:195, 260:265, 2) = 0.90;
end
