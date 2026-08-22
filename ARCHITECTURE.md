# Backend Architecture

The GUI is an orchestration and presentation adapter. Core processing remains in `src/+retinal` and is exposed through stable function interfaces.

Authentication and authorization use OAuth 2.0/OpenID Connect at a trusted identity gateway. `retinal.authorizeRequest` receives only gateway-verified claims, enforces role permissions and privileged-role MFA, applies district scope checks, and denies by default. The GUI never supplies or trusts role information.

```text
/app -> retinal services
/preprocessing -> enhanceImage
/quality -> assessQuality
/localization -> detectStructures
/segmentation -> segmentVessels / vesselFeatures
/detection -> lesion detectors
/grading -> feature fusion / classifyDR / locked evaluation
/explainability -> Grad-CAM / evidence / calibration
/reporting -> reports / reviews / audit events
/simulation -> Simulink workflow
/models -> model adapters
/tests -> MATLAB tests
/config -> deployment configuration
/security -> OIDC, RBAC, MFA, pseudonymous data
/documentation -> contracts and operating guidance
```

Every service has explicit inputs, outputs, namespaced error handling, tests, and documentation. Unvalidated model pathways are labeled prototype/research and never represented as clinical performance.

Security services are fail-closed: the identity gateway handles TLS and OAuth/OIDC token validation, the backend enforces RBAC/MFA, uploads are canonical-path and content validated, sessions and CSRF are checked for state changes, API/storage/database access is least-privilege, model artifacts require trusted hashes, and audit records are append-only.
