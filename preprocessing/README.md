# Preprocessing

Purpose: normalize and prepare RGB fundus images.

Inputs: RGB image arrays and preprocessing configuration.
Outputs: working image and transformation metadata.
Errors: reject empty, non-RGB, non-finite, or unsupported input.
Tests: quality and enhancement tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/enhanceImage.m` and `README.md`.
Implementation: `src/+retinal/enhanceImage.m`.
