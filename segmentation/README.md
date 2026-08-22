# Segmentation

Purpose: segment retinal blood vessels.

Inputs: RGB working image and vessel model configuration.
Outputs: binary vessel mask, probability map, method metadata, morphology features.
Errors: require a compatible injected model or use the explicitly labeled research fallback.
Tests: vessel fields and model contract tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/segmentVessels.m`, `vesselFeatures.m`, and `createVesselUNet.m`.
