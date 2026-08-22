# Models

Purpose: hold trained model adapters and model metadata.

Inputs: validated model objects or function handles.
Outputs: normalized predictions, segmentation probabilities, model version metadata.
Errors: enforce five-class output and explicit missing-model errors.
Tests: CNN/U-Net adapter tests in `tests/testPipeline.m`.
Documentation: `src/+retinal/runNeuralInference.m`, `runCNNBaseline.m`, and `createVesselUNet.m`.

Every registered model version requires a model ID, semantic version, SHA-256 checksum, training/validation/test dataset identifiers, training date, and approval status. Use `retinal.registerModelVersion` to append a version, `retinal.activateModelVersion` for an explicit validated release, and `retinal.rollbackModelVersion` for an explicit rollback. Activation and rollback events must be persisted in `MODEL_DEPLOYMENTS`; existing `AI_PREDICTIONS` rows are never updated.
