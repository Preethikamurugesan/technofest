# Documentation

Purpose: maintain module contracts, dataset roles, UI behavior, and deployment limitations.

Inputs: verified implementation and validation results.
Outputs: README files, design guidance, and architecture records.
Errors: document unavailable toolboxes, unvalidated prototype pathways, and unmeasured performance.
Tests: `tests/testBackendArchitecture.m` checks contract documents exist.
Documentation: this directory plus root `README.md` and `ui/DESIGN.md`.

Validation protocol: keep training, validation, internal-test, and external-test data separate at patient level; lock test data before endpoint analysis; report robustness strata and explainability clinician ratings separately. Targets and clinical usefulness are claims to be tested, not defaults.
