# Retinal Telemedicine Screening Platform

MATLAB/Simulink demonstration architecture for fundus-image screening. The pipeline is intentionally modular so heuristic baselines can be replaced by validated models without changing the clinical workflow contract.

## Quick start

From MATLAB, run:

```matlab
result = run_demo();
results = runtests('tests');
app = launchApp();  % ten-screen workflow prototype

demonstration = retinal.runDemonstration();
```

## Runnable web demo

Node.js hosts a connected browser frontend and backend API in `server.js` and `public/`. Start it from this repository root with:

```powershell
npm.cmd start
```

Open [http://localhost:3000](http://localhost:3000). The demo connects login, screening creation, image upload, quality/result display, clinical review, dashboard statistics, and audit-log retrieval through HTTP endpoints. It runs in explicit `DEMO_MODE` with in-memory state; configure a real OAuth/OIDC provider, database, object storage, TLS gateway, and MATLAB/Production Server inference before any healthcare deployment.

To generate the district workflow model (requires Simulink):

```matlab
addpath('simulink');
buildTelemedicineModel();
```

## Datasets

The dataset roles are enforced by `retinal.datasetRegistry` and `retinal.validateDatasetManifest`:

- **APTOS 2019 Blindness Detection**: primary five-class DR severity classification, robustness, training, and internal validation.
- **IDRiD**: lesion detection/segmentation, optic disc and fovea localization, vessel/lesion evidence, grading, and explainability validation.
- **DRIVE**: retinal vessel segmentation and vessel morphology benchmarking.
- **Messidor-2**: external validation and generalization testing only. It is restricted to the `external-test` split and must not be used for training, tuning, or threshold selection.

Download datasets under `data/` according to [data/README.md](data/README.md), then create a manifest with columns `dataset,imagePath,split` and optional numeric `label`. Validate it before training:

```matlab
manifest = readtable(fullfile(defaultConfig().data.root, 'manifest.csv'));
validation = retinal.validateDatasetManifest(manifest);
```

## Pipeline

`retinal.screenImage` follows acquisition, quality decision, enhancement/reassessment, structure analysis, lesion detection, DR grading, referable assessment, explainability, and report generation. It returns retinal FOV, optic-disc/fovea landmarks, vessel maps, five lesion categories with pixel coordinates, lesion overlays, Grad-CAM attachment metadata, evidence factors, calibrated-confidence metadata, referral recommendation, explicit workflow state, and audit timestamps. Supported review states are `AI ACCEPT`, `AI MODIFY`, `IMAGE UNGRADABLE`, and `CLINICAL OVERRIDE`. `retinal.recordReviewDecision` records accept/modify decisions; `retinal.markUngradable` records a clinician ungradable decision; `retinal.applyOverride` records the reviewer, reason, timestamp, and changed level while preserving the original AI result. Images below the quality threshold are rejected and receive recapture guidance. Borderline images are contrast-stretched while the source remains available for review.

`retinal.assessQuality` is the dedicated image-quality service. It returns `qualityScore` in `[0, 100]`, `GREEN`/`AMBER`/`RED` status, and focus, blur, illumination, exposure, field-of-view, retinal coverage, artifact, contrast, color, and camera-degradation metrics. Borderline images are enhanced and reassessed; a remaining RED result returns `Image ungradable. Please recapture.` with targeted feedback such as moving closer, improving illumination, reducing motion, centering the retina, avoiding glare, and maintaining focus. The grading service refuses to assign a DR level when the reassessed image is ungradable.

The grading path is multi-stage: image quality, vessel features, lesion features, optic-disc/fovea information, and retinal FOV undergo explicit feature fusion into an auditable vector before DR classification. `retinal.runCNNBaseline` is a separate five-class end-to-end CNN adapter. `retinal.compareArchitectures` evaluates both predictors on the same independent locked test set and reports metric deltas. Robustness must be compared across quality strata, borderline enhancement, camera/degradation conditions, and external locked data. Explainability must compare stage evidence, lesion masks/locations, and reviewability against CNN Grad-CAM. Clinical usefulness must compare ungradable rate, referral agreement, review burden, confidence calibration, and audit completeness. No superiority claim is made without measured paired results.

## Explainable AI

`retinal.generateGradCAM` returns the original image, normalized attention map, and overlay only when a model-specific callback is supplied. Configure `config.models.gradCAMCallback` for a trained final classification model; otherwise the UI displays `Grad-CAM unavailable` rather than fabricating an explanation. `retinal.explainPrediction` reports lesion type, count, confidence, pixel locations, and anatomical region only for detected candidates, and generates evidence text from those same fields. `retinal.calibrateProbabilities` applies temperature scaling to class probabilities. Displayed confidence is explicitly an AI confidence score, not clinical certainty.

## UI design

The desktop App Designer prototype follows the requested 60:30:10 healthcare visual system. See [ui/DESIGN.md](ui/DESIGN.md) for the exact palette, layout, accessibility, and separation between presentation callbacks and clinical services. The dominant canvas is `#F7FAF9`, structure uses `#075E42`, and actions use `#087F5B` with green, amber, red, and blue semantic accents.

`launchApp` opens the ten-screen workflow: Login, Dashboard, New Screening, Image Capture, AI Processing, AI Result, Explainability, Ophthalmologist Review, Report, and Analytics. The review flow uses large actions and a short evidence panel to support the under-30-second-per-case target; clinical review and finalization remain clinician-controlled.

`retinal.detectStructures` returns optic-disc center, radius, segmentation mask, confidence, fovea estimate and confidence, retinal FOV, and vessel outputs. `retinal.createVesselUNet` creates the preferred binary U-Net layer graph; train it with DRIVE images/masks and inject the resulting network through `config.models.vesselNetwork`. `retinal.segmentVessels` accepts that U-Net/semantic-segmentation model; otherwise it exposes a clearly labeled research fallback. `retinal.vesselFeatures` calculates vessel density, width, tortuosity, branching, and vessel-to-background ratio when Image Processing Toolbox morphology functions are available. Benchmark a vessel model against DRIVE with `retinal.benchmarkDRIVE(imageFiles, groundTruthFiles, config)` and report Dice, sensitivity, and specificity.

Lesion detection is split into `detectMicroaneurysms`, `detectExudates`, `detectHemorrhages`, and `detectNeovascularization`. Microaneurysms are processed at native resolution with multi-scale evidence, candidate generation, connected-component suppression, and weighted local refinement; candidates include location, size, area, confidence, and mask. Exudates include hard/soft masks, bounding regions, area, and confidence. Hemorrhages include classification, localization, masks, and confidence. Neovascularization is explicitly labeled a prototype until validated against suitable annotated data; its output must not be interpreted as demonstrated clinical performance.

The International Clinical DR scale is represented as levels 0-4: no DR, mild NPDR, moderate NPDR, severe NPDR, and PDR. Levels 2 and above are marked referable. `retinal.applyOverride` records reviewer identity and reason while preserving the original AI result.

## Locked-test evaluation

`retinal.evaluateLockedTestSet` evaluates five-class DR grading and the binary referable rule (`level >= 2`) on a single independent locked test dataset. The manifest must contain `dataset,imagePath,split,locked,label`, every row must have `locked=true`, and every split must be `test` or `external-test`. The evaluator reports sensitivity, specificity, PPV, NPV, ROC-AUC, PR-AUC, F1, accuracy, balanced accuracy, a 5-by-5 confusion matrix, and bootstrap 95% confidence intervals. It does not claim the acceptance targets; inspect the measured values after running on a genuinely locked set.

Example:

```matlab
config = defaultConfig();
manifest = readtable('data/locked_test_manifest.csv');
predictor = @(image) retinal.classifyDRFromModel(image); % validated model adapter
evaluation = retinal.evaluateLockedTestSet(manifest, predictor, config);
disp(evaluation.referable)
disp(evaluation.confidenceIntervals95)
```

Do not tune preprocessing, thresholds, calibration, weights, or model selection on this set. APTOS internal test evaluation and Messidor-2 external evaluation must remain separately reported.

## Validation strategy

Use separate `training`, `validation`, `internal-test`, and `external-test` datasets. `retinal.validateEvaluationSplits` requires patient-level IDs and rejects the same patient appearing in different splits; `external-test` is reserved for Messidor-2. The primary endpoint is referable DR (`Grade >= 2`) with targets of sensitivity >90% and specificity >85%, but targets are never claimed before measurement. Secondary reporting includes macro F1, quadratic weighted kappa, ROC-AUC, PR-AUC, confusion matrix, calibration, sensitivity by image-quality stratum, and performance by DR severity.

`retinal.evaluateRobustness` evaluates a locked internal test set under blur, illumination variation, camera variation, compression, and low contrast. Report each condition separately; do not retune on perturbed test images.

## Final demonstration

Run `demonstration = retinal.runDemonstration()` for the complete synthetic flow: PHC operator OIDC/RBAC authorization, pseudonymous screening creation, quality assessment, enhancement/reassessment, AI analysis, grading, referable assessment, evidence/report generation, ophthalmologist accept/mark-ungradable action, audit event, dashboard statistics, and district workload scenario comparison. The image and model components are research baselines; Grad-CAM remains unavailable until a trained model callback is configured. This demonstration does not claim clinical performance or clinical usefulness.

## Explainability validation

`retinal.evaluateExplainability` accepts ophthalmologist 1–5 ratings for clinical relevance of highlighted regions, lesion-overlay correspondence, AI verification usefulness, evidence understandability, and screening usefulness. It reports per-criterion and overall mean/median plus inter-rater agreement. No clinical usefulness claim is made until real clinician ratings are collected.

## Deployment boundary

This is a research/demo baseline, not a diagnostic device. Production deployment requires representative labeled data, patient-level splits, external validation, calibration (for example temperature scaling), subgroup analysis, prospective workflow validation, model monitoring, encrypted transport/storage, access control, key management, immutable audit logs, retention policy, and applicable clinical/regulatory review. The Simulink model is a capacity simulation, not a medical device network implementation.

## Database

The normalized persistence design is in [database/schema.sql](database/schema.sql), with invariants documented in [database/README.md](database/README.md). Prediction snapshots are append-only and retain model version, preprocessing version, timestamp, confidence, AI grade, quality score, and serialized results. New deployments create new model-version and prediction rows; historical rows are never silently rewritten.

Model lifecycle uses [validateModelVersion.m](src/+retinal/validateModelVersion.m), [registerModelVersion.m](src/+retinal/registerModelVersion.m), [activateModelVersion.m](src/+retinal/activateModelVersion.m), and [rollbackModelVersion.m](src/+retinal/rollbackModelVersion.m). A model must be `VALIDATED` before activation; release and rollback are explicit, auditable actions and never replace historical prediction snapshots.

## District simulation

`retinal.simulateTelemedicine` models annual patients, working days, daily load, camera acquisition, image size, bandwidth, upload latency, AI processing, recapture, referable cases, doctor review time, doctor count, and AI-server count. It reports annual/hourly throughput, queue lengths, waiting times, processing/doctor/bandwidth utilization, bottleneck, target attainment for 100,000+ patients/year, and staffing recommendations. `retinal.compareTelemedicineScenarios` compares baseline, low-bandwidth, and scaled deployments. `simulink/buildTelemedicineModel.m` generates the matching Patients -> Fundus Acquisition -> Quality Failure/Recapture -> Network Upload -> AI Processing -> Ophthalmologist Queue -> Clinical Review -> Referral model.

## Layout

- This workspace is the `retina-ai/` repository root.
- `DEVELOPMENT_METHOD.md`: phased development status, entry checklist, and engineering rules.
- `backend/`: authenticated API/service boundary.
- `validation/`: evaluation artifacts and protocols.
- `validation/ValidationDashboardApp.m`: developer/clinical validation dashboard view.
- `deployment/`: reproducible deployment and operations.
- `SECURITY.md`, `VALIDATION.md`, `MODEL_CARD.md`, `DATA_DICTIONARY.md`, `AI_ENGINEERING_RULES.md`: required governance documents.
- `database/schema.sql`: normalized healthcare entities and immutable prediction snapshots.
- `database/README.md`: database invariants and persistence guidance.
- `security/README.md`: OAuth 2.0/OIDC and backend RBAC boundary.
- `config/defaultConfig.m`: thresholds and capacity parameters.
- `src/+retinal/datasetRegistry.m`: approved datasets, roles, URLs, and allowed splits.
- `src/+retinal/validateDatasetManifest.m`: provenance and leakage checks before training/evaluation.
- `src/+retinal`: quality, enhancement, structures, lesions, grading, explanation, reporting, and override APIs.
- `src/+retinal/detectToolboxes.m`: runtime capability report for the requested MATLAB toolboxes.
- `src/+retinal/runNeuralInference.m`: injectable Deep Learning Toolbox/network adapter.
- `src/+retinal/RetinalScreeningApp.m`: App Designer-compatible prototype UI shell; callbacks delegate to services.
- `src/+retinal/deployScreening.m`: MATLAB Compiler/Production Server packaging entry point.
- `launchApp.m`: launches the desktop prototype.
- `tests/testPipeline.m`: MATLAB function-based regression tests.
- `simulink/buildTelemedicineModel.m`: generated acquisition, bandwidth, processing, and review-capacity model.
