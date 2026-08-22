# App

Purpose: UI adapters and workflow orchestration only.

Inputs: user actions, pseudonymous screening fields, image files.
Outputs: screen transitions and service results for display.
Errors: surface service errors without replacing clinical decisions.
Tests: `tests/testBackendArchitecture.m` and UI smoke checks when MATLAB is available.
Documentation: `ui/DESIGN.md` and `ARCHITECTURE.md`.
Boundary: calls `src/+retinal` services; contains no image-processing or grading logic.
