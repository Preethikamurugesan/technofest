# Reporting

Purpose: generate clinician-facing screening reports.

Inputs: patient pseudonymous ID, quality, grading, explanations, and review state.
Outputs: AI result, referral recommendation, quality metrics, confidence disclaimer, final review fields.
Errors: preserve ungradable state and require reviewer identity/reason for overrides.
Tests: report and audit assertions in `tests/testPipeline.m`.
Documentation: `src/+retinal/generateReport.m`, `applyOverride.m`, and `markUngradable.m`.
