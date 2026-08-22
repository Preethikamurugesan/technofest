function tests = testPipeline()
%TESTPIPELINE Focused regression tests for the screening contract.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(genpath(fullfile(root, 'src')));
addpath(fullfile(root, 'config'));
tests = functiontests(localfunctions);
end

function testAcceptableImageProducesGrade(testCase)
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 128, 128);
image(50:55, 60:65, 1) = 0.95;
result = retinal.screenImage(image, struct('id', "TEST"), defaultConfig());
verifyTrue(testCase, isfield(result, 'grading'));
verifyTrue(testCase, isfield(result, 'explanation'));
verifyGreaterThanOrEqual(testCase, result.grading.confidence, 0);
verifyEqual(testCase, result.report.qualityScore, result.workingQuality.qualityScore);
verifyTrue(testCase, isfield(result.structures, 'vesselMask'));
verifyTrue(testCase, isfield(result.structures, 'vesselProbability'));
verifyTrue(testCase, isfield(result.structures.opticDisc, 'radius'));
verifyTrue(testCase, isfield(result.structures.fovea, 'centerXY'));
verifyTrue(testCase, isfield(result.structures.vesselFeatures, 'vesselDensity'));
verifyTrue(testCase, isfield(result.lesions, 'microaneurysmModel'));
verifyTrue(testCase, isfield(result.lesions, 'exudateModel'));
verifyTrue(testCase, isfield(result.lesions, 'hemorrhageModel'));
verifyTrue(testCase, isfield(result.lesions, 'neovascularizationModel'));
verifyTrue(testCase, isfield(result, 'fusedFeatures'));
verifyEqual(testCase, result.grading.architecture, "multi-stage feature fusion");
end

function testOverridePreservesAIResult(testCase)
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 64, 64);
result = retinal.screenImage(image, struct('id', "TEST"), defaultConfig());
aiLevel = result.grading.level;
result = retinal.applyOverride(result, 2, "reviewer-1", "Clinical correlation indicates referable disease.");
verifyEqual(testCase, result.grading.finalLevel, 2);
verifyEqual(testCase, result.grading.level, aiLevel);
verifyTrue(testCase, result.report.override.applied);
verifyEqual(testCase, result.decisionState, "CLINICAL OVERRIDE");
verifyEqual(testCase, result.audit.events(end).action, "CLINICAL OVERRIDE");
verifyEqual(testCase, result.audit.events(end).who, "reviewer-1");
verifyEqual(testCase, result.audit.events(end).object, "DR grade");
verifyEqual(testCase, result.audit.events(end).oldValue, string(aiLevel));
verifyEqual(testCase, result.audit.events(end).newValue, "2");
verifyEqual(testCase, result.audit.events(end).reason, "Clinical correlation indicates referable disease.");
end

function testReviewDecisionIsAudited(testCase)
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 64, 64);
result = retinal.screenImage(image, struct('id', "TEST"), defaultConfig());
result = retinal.recordReviewDecision(result, "AI ACCEPT", "reviewer-2", "Findings agree with AI-assisted assessment.");
verifyEqual(testCase, result.decisionState, "AI ACCEPT");
verifyEqual(testCase, result.audit.events(end).action, "AI ACCEPT");
end

function testSevereQualityRejectsImage(testCase)
image = zeros(64, 64, 3);
result = retinal.screenImage(image, struct('id', "TEST"), defaultConfig());
verifyEqual(testCase, result.grading.label, "ungradable");
verifyEqual(testCase, result.sourceQuality.status, "RED");
verifyLessThanOrEqual(testCase, result.sourceQuality.qualityScore, 100);
verifyGreaterThanOrEqual(testCase, result.sourceQuality.qualityScore, 0);
verifyEqual(testCase, result.report.qualityStatus, "RED");
verifyEqual(testCase, result.report.qualityFeedback, "Image ungradable. Please recapture.");
verifyNotEmpty(testCase, result.report.recaptureGuidance);
end

function testClinicianCanMarkImageUngradable(testCase)
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 64, 64);
result = retinal.screenImage(image, struct('id', "TEST"), defaultConfig());
result = retinal.markUngradable(result, "reviewer-3", "Optic disc not visible.");
verifyEqual(testCase, result.decisionState, "IMAGE UNGRADABLE");
verifyEqual(testCase, result.audit.events(end).action, "IMAGE UNGRADABLE");
verifyEqual(testCase, result.report.override.reviewerId, "reviewer-3");
end

function testLockedEvaluationRequiresLockedTestSet(testCase)
manifest = table(["APTOS2019"], ["missing.png"], ["train"], false, 0, ...
	'VariableNames', {'dataset', 'imagePath', 'split', 'locked', 'label'});
predictor = @(image) struct('level', 0, 'probabilities', [1 0 0 0 0]); %#ok<NASGU>
verifyError(testCase, @() retinal.evaluateLockedTestSet(manifest, predictor, defaultConfig()), ...
	'retinal:LockedTestRequired');
end

function testLockedEvaluationReportsRequiredMetrics(testCase)
imagePath = fullfile(tempdir, 'retinal-evaluation-test.png');
image = repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 16, 16);
imwrite(image, imagePath);
manifest = table(repmat("APTOS2019", 4, 1), repmat(string(imagePath), 4, 1), ...
	["test"; "test"; "test"; "test"], true(4, 1), [0; 1; 2; 4], ...
	'VariableNames', {'dataset', 'imagePath', 'split', 'locked', 'label'});
predictor = @(input) struct('level', 0, 'probabilities', [1 0 0 0 0]); %#ok<NASGU>
config = defaultConfig();
config.evaluation.bootstrapCount = 10;
evaluation = retinal.evaluateLockedTestSet(manifest, predictor, config);
verifySize(testCase, evaluation.confusionMatrix, [5 5]);
verifyTrue(testCase, isfield(evaluation.fiveClass, 'macroF1'));
verifyTrue(testCase, isfield(evaluation.fiveClass, 'quadraticWeightedKappa'));
for fieldName = ["sensitivity", "specificity", "ppv", "npv", "rocAuc", "prAuc", "f1", "accuracy", "balancedAccuracy"]
	verifyTrue(testCase, isfield(evaluation.referable, fieldName));
	verifyTrue(testCase, isfield(evaluation.confidenceIntervals95, fieldName));
end
delete(imagePath);
end

function testCNNBaselineRequiresFiveClassScores(testCase)
predictor = @(image) [0.05 0.10 0.20 0.25 0.40]; %#ok<NASGU>
prediction = retinal.runCNNBaseline(zeros(16, 16, 3), predictor);
verifyEqual(testCase, prediction.level, 4);
verifyEqual(testCase, prediction.architecture, "end-to-end CNN baseline");
verifySize(testCase, prediction.probabilities, [1 5]);
end

function testPredictionRecordRequiresVersionedSnapshot(testCase)
record = struct('predictionId', "pred-1", 'screeningId', "scr-1", ...
	'modelVersion', "model-0.1", 'preprocessingVersion', "prep-0.1", ...
	'predictedAt', datetime('now'), 'confidence', 0.94, 'aiGrade', 2, 'qualityScore', 91);
validation = retinal.validatePredictionRecord(record);
verifyTrue(testCase, validation.valid);
verifyTrue(testCase, validation.immutable);
verifyError(testCase, @() retinal.validatePredictionRecord(rmfield(record, 'modelVersion')), ...
	'retinal:PredictionRecordSchema');
end

function testModelVersionRequiresCompleteProvenance(testCase)
model = testModel('DR-GRADE', 'v1.2.0', 'VALIDATED');
validation = retinal.validateModelVersion(model);
verifyTrue(testCase, validation.valid);
verifyTrue(testCase, validation.immutable);
verifyError(testCase, @() retinal.validateModelVersion(rmfield(model, 'testDataset')), ...
	'retinal:ModelVersionSchema');
end

function testModelActivationAndRollbackAreExplicit(testCase)
first = testModel('DR-GRADE', 'v1.1.0', 'VALIDATED');
second = testModel('DR-GRADE', 'v1.2.0', 'VALIDATED');
registry = retinal.registerModelVersion([], first);
registry = retinal.registerModelVersion(registry, second);
draft = testModel('DR-GRADE', 'v2.0.0', 'DRAFT');
registry = retinal.registerModelVersion(registry, draft);
[registry, activation] = retinal.activateModelVersion(registry, 'model-v1.2.0', 'admin-1', 'Approved production release.');
verifyTrue(testCase, registry(2).active);
verifyEqual(testCase, activation.action, "MODEL ACTIVATED");
[registry, rollback] = retinal.rollbackModelVersion(registry, 'model-v1.1.0', 'admin-1', 'Rollback after monitoring alert.');
verifyTrue(testCase, registry(1).active);
verifyEqual(testCase, rollback.action, "MODEL ROLLBACK");
verifyError(testCase, @() retinal.activateModelVersion(registry, 'model-v2.0.0', 'admin-1', 'No approval'), ...
	'retinal:ModelNotApproved');
end

function model = testModel(name, version, status)
model = struct('modelId', "model-" + version, 'modelName', name, 'version', version, ...
	'checksum', repmat('a', 1, 64), 'trainingDataset', "APTOS2019-train", ...
	'validationDataset', "APTOS2019-validation", 'testDataset', "APTOS2019-test", ...
	'trainingDate', datetime('2026-01-01'), 'approvalStatus', status);
end

function testAuthorizationRequiresVerifiedOIDCClaims(testCase)
identity = struct('verified', false, 'issuer', "", 'audience', "", ...
	'subject', "user-1", 'roles', "PHC_OPERATOR");
verifyError(testCase, @() retinal.authorizeRequest(identity, "RUN_SCREENING"), ...
	'retinal:UntrustedIdentity');
end

function testAuthorizationRequiresMFAForPrivilegedRole(testCase)
identity = struct('verified', true, 'issuer', defaultConfig().security.oidcIssuer, ...
	'audience', defaultConfig().security.oidcAudience, 'subject', "user-2", ...
	'roles', "OPHTHALMOLOGIST", 'mfaVerified', false);
verifyError(testCase, @() retinal.authorizeRequest(identity, "REVIEW_CASE"), ...
	'retinal:MFARequired');
end

function testAuthorizationUsesTrustedRoleForPermission(testCase)
identity = struct('verified', true, 'issuer', defaultConfig().security.oidcIssuer, ...
	'audience', defaultConfig().security.oidcAudience, 'subject', "user-3", ...
	'roles', "PHC_OPERATOR", 'mfaVerified', false);
decision = retinal.authorizeRequest(identity, "RUN_SCREENING");
verifyTrue(testCase, decision.allowed);
verifyError(testCase, @() retinal.authorizeRequest(identity, "MANAGE_MODELS"), ...
	'retinal:Forbidden');
end

function testCsrfRejectsMismatchedStateChange(testCase)
verifyError(testCase, @() retinal.validateCsrfToken("token-a", "token-b", "POST"), ...
	'retinal:CsrfRejected');
verifyTrue(testCase, retinal.validateCsrfToken("token-a", "token-a", "POST"));
end

function testSessionRejectsExpiredSession(testCase)
session = struct('subject', "user-1", 'issuedAt', datetime('now', 'TimeZone', 'UTC') - hours(2), ...
	'expiresAt', datetime('now', 'TimeZone', 'UTC') - hours(1), 'tokenId', "token-1");
verifyError(testCase, @() retinal.validateSession(session, 3600), 'retinal:SessionExpired');
end

function testUploadRejectsMissingFile(testCase)
verifyError(testCase, @() retinal.validateImageUpload(fullfile(tempdir, 'missing-image.png'), tempdir), ...
	'retinal:UploadMissing');
end

function testModelIntegrityRejectsMissingHash(testCase)
verifyError(testCase, @() retinal.verifyModelIntegrity(fullfile(tempdir, 'missing-model.mat'), ""), ...
	'retinal:ModelHashRequired');
end

function testUploadRejectsSpoofedSignature(testCase)
uploadRoot = fullfile(tempdir, 'retinal-upload-test');
if ~isfolder(uploadRoot), mkdir(uploadRoot); end
filePath = fullfile(uploadRoot, 'spoof.png');
fid = fopen(filePath, 'wb'); fwrite(fid, uint8('not-an-image')); fclose(fid);
verifyError(testCase, @() retinal.validateImageUpload(filePath, uploadRoot), ...
	'retinal:UploadInvalidImage');
delete(filePath);
end

function testImageEvidenceSeparatesOriginalAndProcessed(testCase)
storageRoot = fullfile(tempdir, 'retinal-evidence-test');
if isfolder(storageRoot), rmdir(storageRoot, 's'); end
mkdir(storageRoot);
originalPath = fullfile(storageRoot, 'input.png');
original = zeros(12, 12, 3, 'uint8'); original(:, :, 1) = 120;
imwrite(original, originalPath);
validation = retinal.validateImageUpload(originalPath, storageRoot);
evidence = retinal.storeImageEvidence(originalPath, ones(12, 12, 3), storageRoot, validation);
verifyTrue(testCase, evidence.originalImmutable);
verifyTrue(testCase, evidence.separateArtifacts);
verifyNotEqual(testCase, evidence.originalPath, evidence.processedPath);
verifyEqual(testCase, evidence.originalSha256, validation.sha256);
rmdir(storageRoot, 's');
end

function testCalibrationProducesProbabilityDistribution(testCase)
calibrated = retinal.calibrateProbabilities([1 2 7 0 0], 1.5);
verifyEqual(testCase, size(calibrated), [1 5]);
verifyEqual(testCase, sum(calibrated), 1, 'AbsTol', 1e-12);
verifyGreaterThanOrEqual(testCase, min(calibrated), 0);
end

function testGradCAMCallbackReturnsOriginalAndOverlay(testCase)
image = zeros(20, 20, 3);
callback = @(input, layer, classIndex) ones(5, 5); %#ok<NASGU>
cam = retinal.generateGradCAM(image, callback, "features", 3);
verifyTrue(testCase, cam.available);
verifySize(testCase, cam.map, [20 20]);
verifySize(testCase, cam.original, [20 20 3]);
verifySize(testCase, cam.overlay, [20 20 3]);
end

function testTelemedicineSimulationReportsCapacityMetrics(testCase)
scenario = retinal.defaultTelemedicineScenarios();
result = retinal.simulateTelemedicine(scenario(1));
verifyTrue(testCase, isfield(result, 'throughputAnnual'));
verifyTrue(testCase, isfield(result, 'queueLength'));
verifyTrue(testCase, isfield(result, 'waitingTimeHours'));
verifyTrue(testCase, isfield(result, 'processingUtilization'));
verifyTrue(testCase, isfield(result, 'ophthalmologistUtilization'));
verifyTrue(testCase, isfield(result, 'bandwidthUtilization'));
verifyTrue(testCase, isfield(result, 'bottleneck'));
verifyTrue(testCase, isfield(result, 'staffingRecommendation'));
end

function testTelemedicineScenariosAreComparable(testCase)
comparison = retinal.compareTelemedicineScenarios();
verifySize(testCase, comparison.scenarios, [3 1]);
verifyEqual(testCase, comparison.targetAnnualPatients, 100000);
verifyNotEmpty(testCase, comparison.scenarios(1).bottleneck);
end

function testValidationDashboardExposesClinicalMetrics(testCase)
dashboard = retinal.buildValidationDashboard(struct(), struct(), struct(), ...
	"DR-GRADE-v1.2.0", "APTOS2019-v1", datetime('2026-08-22'));
verifyEqual(testCase, dashboard.modelVersion, "DR-GRADE-v1.2.0");
verifyEqual(testCase, dashboard.datasetVersion, "APTOS2019-v1");
verifyTrue(testCase, isfield(dashboard.internalTest, 'sensitivity'));
verifyTrue(testCase, isfield(dashboard.externalValidation, 'confusionMatrix'));
verifyTrue(testCase, isfield(dashboard, 'imageQualityStratification'));
verifyNotEmpty(testCase, dashboard.status);
end

function testEndToEndDemonstrationProducesWorkflowArtifacts(testCase)
demonstration = retinal.runDemonstration();
verifyTrue(testCase, demonstration.authentication.allowed);
verifyEqual(testCase, demonstration.screening.id, "DEMO-SCR-001");
verifyTrue(testCase, isfield(demonstration.result, 'audit'));
verifyTrue(testCase, isfield(demonstration, 'dashboardStatistics'));
verifyTrue(testCase, isfield(demonstration.workload, 'scenarios'));
verifyNotEmpty(testCase, demonstration.status);
end

function testEvaluationSplitsPreventPatientLeakage(testCase)
manifest = table(["APTOS2019"; "APTOS2019"], ["train"; "validation"], ...
	["patient-1"; "patient-1"], 'VariableNames', {'dataset', 'split', 'patientId'});
verifyError(testCase, @() retinal.validateEvaluationSplits(manifest), ...
	'retinal:EvaluationSplitLeakage');
end

function testEvaluationSplitsAllowIndependentExternalSet(testCase)
manifest = table(["APTOS2019"; "APTOS2019"; "APTOS2019"; "Messidor-2"], ...
	["training"; "validation"; "internal-test"; "external-test"], ...
	["patient-1"; "patient-2"; "patient-3"; "patient-4"], ...
	'VariableNames', {'dataset', 'split', 'patientId'});
validation = retinal.validateEvaluationSplits(manifest);
verifyTrue(testCase, validation.valid);
verifyEqual(testCase, validation.externalRows, 1);
end

function testExplainabilityEvaluationSummarizesClinicianRatings(testCase)
scores = [5 4 4 5 4; 4 4 5 4 5; 5 5 4 4 4];
evaluation = retinal.evaluateExplainability(scores);
verifySize(testCase, evaluation.meanScore, [1 5]);
verifySize(testCase, evaluation.medianScore, [1 5]);
verifyTrue(testCase, isfinite(evaluation.overallMean));
verifyTrue(testCase, isfield(evaluation, 'interRaterAgreement'));
end

function testRobustnessEvaluationUsesLockedInternalTest(testCase)
imagePath = fullfile(tempdir, 'robustness-test.png');
imwrite(repmat(reshape([0.45 0.25 0.12], 1, 1, 3), 16, 16), imagePath);
manifest = table("APTOS2019", string(imagePath), "internal-test", true, 2, ...
	'VariableNames', {'dataset', 'imagePath', 'split', 'locked', 'label'});
predictor = @(image) struct('level', 2); %#ok<NASGU>
config = defaultConfig();
robustness = retinal.evaluateRobustness(manifest, predictor, config);
verifySize(testCase, robustness.conditions, [6 1]);
verifyEqual(testCase, robustness.targetEndpoint, "referable DR = Grade >= 2");
delete(imagePath);
end
