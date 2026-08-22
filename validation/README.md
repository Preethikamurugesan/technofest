# Validation

Evaluation manifests, locked-test protocols, robustness analysis, clinician explainability ratings, and validation dashboard payloads belong here.

Inputs: patient-level split manifests, predictions, labels, quality strata, and clinician ratings.
Outputs: measured metrics, confidence intervals, robustness tables, explainability summaries, and dashboard data.
Errors: reject leakage, unlocked test data, missing provenance, invalid labels, and incomplete ratings.
Tests: `tests/testPipeline.m`.
Documentation: `VALIDATION.md` and `src/+retinal/buildValidationDashboard.m`.

The dashboard includes sensitivity, specificity, AUC, F1, kappa, calibration, confusion matrix, per-class performance, image-quality stratification, external validation, model version, dataset version, and evaluation date.

Launch the MATLAB view with `app = launchValidationDashboard(dashboard)`. It renders measured values from `buildValidationDashboard`; absent results remain explicitly marked `not measured`.
