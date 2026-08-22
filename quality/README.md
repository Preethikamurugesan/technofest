# Quality

Purpose: determine gradability before clinical inference.

Inputs: RGB fundus image and quality configuration.
Outputs: 0-100 score, GREEN/AMBER/RED status, component metrics, recapture feedback.
Errors: reject invalid image shape or images without finite pixels.
Tests: RED-image and quality-range tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/assessQuality.m` and `README.md`.
Implementation: `src/+retinal/assessQuality.m`.
