# Grading

Purpose: map evidence to DR levels 0-4 and referable status.

Inputs: lesion outputs, quality result, fused features, grading configuration.
Outputs: five-class level, label, probabilities, confidence, referable flag, review state.
Errors: ungradable quality produces no forced DR level.
Tests: grading and locked-test evaluation tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/classifyDR.m` and `evaluateLockedTestSet.m`.
