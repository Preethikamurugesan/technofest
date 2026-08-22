# Localization

Purpose: locate retinal FOV, optic disc, and fovea.

Inputs: gradable RGB working image.
Outputs: FOV mask, optic-disc center/radius/mask/confidence, fovea coordinates/confidence.
Errors: reject non-RGB input; upstream quality gate prevents ungradable inference.
Tests: structure output tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/detectStructures.m`.
Implementation: `src/+retinal/detectStructures.m`.
