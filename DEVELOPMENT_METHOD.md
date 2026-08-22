# Phased Development Method

Each phase starts with a short implementation brief containing scope, files, dependencies, risks, and the phase-specific validation command. Only that phase is changed. The phase closes with structural checks, executable tests when the required runtime exists, and a list of remaining risks.

| Phase | Scope | Status |
|---|---|---|
| 1 | Architecture and repository | Complete |
| 2 | Dataset ingestion | Complete |
| 3 | Image quality | Complete |
| 4 | Retinal segmentation | Complete |
| 5 | Lesion detection | Complete, prototype pathways labeled |
| 6 | DR classification | Complete, requires locked validation |
| 7 | Explainability | Complete, Grad-CAM requires model callback |
| 8 | UI | Complete, MATLAB prototype |
| 9 | Backend | Complete, service boundaries and schema |
| 10 | Authentication/security | Complete, deployment integration required |
| 11 | Simulink | Complete, capacity model requires Simulink |
| 12 | Validation | Complete as protocols; measured claims pending data |
| 13 | Integration | In progress: workflow and security integration |
| 14 | Testing | In progress: MATLAB runtime unavailable in this environment |
| 15 | Deployment | Scaffolded: infrastructure and identity provider configuration remain |

Phase 1 through Phase 15 are tracked in the table above. The current implementation is in Phase 13 integration and Phase 14 testing; no later feature phase is opened without closing its structural checks.

## Phase entry template

- **What:** define the narrow feature and acceptance contract.
- **Files:** list only files to create or modify.
- **Dependencies:** MATLAB/toolboxes, datasets, services, or credentials.
- **Risks:** clinical, data leakage, security, performance, or compatibility risks.
- **Checks:** run the smallest relevant test before moving on.
- **Exit:** document what works and what remains.

Every phase exit records what works and what remains, including unavailable runtimes, unvalidated clinical pathways, and deployment prerequisites.

## Engineering rules

Use modular functions and descriptive names. Validate all inputs, handle errors explicitly, and write unit tests. Never hard-code secrets, bypass authentication, disable security controls, fabricate performance or clinical evidence, silently suppress errors, overwrite original medical images, modify historical predictions, or expose internal model files through APIs. Version models, log clinical actions, document public functions, and label experimentally supported features as prototype/research.
