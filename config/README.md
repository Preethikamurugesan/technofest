# Config

Purpose: centralize thresholds, model injection points, dataset paths, security flags, and workflow capacities.

Inputs: deployment-specific configuration values and optional trained models.
Outputs: validated configuration consumed by backend services.
Errors: service-level validation rejects invalid thresholds, temperatures, paths, and model contracts.
Tests: configuration-dependent service tests in `tests/testPipeline.m`.
Documentation: `defaultConfig.m` and `ARCHITECTURE.md`.
