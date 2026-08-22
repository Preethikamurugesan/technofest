# AI Engineering Rules

- Never train, tune, calibrate, or select thresholds on locked internal or external test data.
- Split by patient or subject, not by image.
- Keep Messidor-2 external-only.
- Never force a DR grade on an ungradable image.
- Preserve original images immutably and store processed images separately.
- Store model/preprocessing versions and checksums with every prediction.
- Do not claim sensitivity, specificity, robustness, explainability, or clinical usefulness before measurement.
- Keep model evidence tied to detected features; never fabricate clinical reasoning.
- Compare multi-stage fusion with an end-to-end CNN on the same locked data.
- Require review, audit logging, rollback, and approval for production changes.
- Keep GUI callbacks thin; implement algorithms in tested services.
- Never commit secrets or patient-identifiable data.
- Demonstrations must label synthetic, prototype, unavailable, and unvalidated components explicitly.
- Do not generate one giant script; keep each service modular and independently testable.
- At the beginning of each development phase, state scope, files, dependencies, risks, and checks.
- Implement only the current phase and report what works and what remains before proceeding.
- Never silently suppress errors or disable security controls to make a demonstration run.
- Do not expose internal model artifacts through public APIs.
