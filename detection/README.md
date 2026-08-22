# Detection

Purpose: detect and localize retinal lesions.

Inputs: gradable RGB image and structure context.
Outputs: lesion masks, locations, sizes, areas, confidence, counts, and evidence maps.
Errors: reject invalid image inputs and label unvalidated pathways as prototype.
Tests: modular lesion contract tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/detectMicroaneurysms.m`, `detectExudates.m`, `detectHemorrhages.m`, and `detectNeovascularization.m`.
