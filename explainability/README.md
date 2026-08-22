# Explainability

Purpose: expose model-supported visual and lesion evidence.

Inputs: image, model callback, grading, quality, structures, and lesion outputs.
Outputs: Grad-CAM map/overlay when available, lesion summaries, evidence text, calibrated confidence display.
Errors: unavailable Grad-CAM is reported explicitly; no unsupported clinical claim is fabricated.
Tests: calibration and Grad-CAM callback tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/generateGradCAM.m` and `explainPrediction.m`.
