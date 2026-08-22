# Security

Purpose: protect pseudonymous healthcare workflow data.

Inputs: pseudonymous IDs, access context, audit events, deployment configuration.
Outputs: de-identified reports and reviewer-attributed audit records.
Errors: require reviewer IDs/reasons for clinical changes and reject unnecessary identifiers.
Tests: override and audit tests in `tests/testPipeline.m`.
Documentation: deployment/security boundary in `README.md`.

Authentication uses OAuth 2.0 and OpenID Connect through a trusted organizational identity gateway. The backend must validate token signature, issuer, audience, expiry, nonce, and MFA claims before calling `retinal.authorizeRequest`; the MATLAB service does not implement password storage, token parsing, or custom authentication. Authorization is deny-by-default and uses verified claims only.

Roles: `SUPER_ADMIN`, `MODEL_ADMIN`, `DISTRICT_ADMIN`, `OPHTHALMOLOGIST`, and `PHC_OPERATOR`. Privileged roles require MFA. Frontend role labels are display-only and are never accepted as authorization input.

The prototype login button invokes `config.security.oidcLoginCallback`, which must be supplied by the deployment's verified OIDC client/gateway. If it is absent, login is blocked. The UI never reads a role from a form and never authorizes navigation by itself.

Deployment checklist: configure the OIDC issuer and audience, use authorization-code flow with PKCE in the client, validate JWT signatures against the provider JWKS, validate issuer/audience/expiry/nonce, require MFA claims for privileged roles, map provider groups to the allowed roles server-side, use short-lived access tokens, and keep refresh tokens out of MATLAB UI state. Set `config.security.oidcIssuer` and `config.security.oidcAudience` to the organization's real values; the example values are placeholders.

Application controls: terminate HTTPS/TLS at the approved gateway with modern cipher policy and HSTS; encrypt database/object storage backups at rest with KMS-managed keys; validate upload extension, decoded image format, size, canonical path, and SHA-256; apply rate limits at the API gateway and service; expire sessions; require CSRF tokens for state-changing browser requests; use parameterized database queries and structured APIs to prevent injection; restrict object storage paths through authorization; verify model hashes before loading; and write reviewer/security events to append-only `AUDIT_LOGS`.

Image upload sequence: `validateImageUpload` checks server-side size, canonical path, decoded format, and magic-byte signature without trusting client filename or MIME type; it can invoke a deployment malware/content scanner; it then produces a SHA-256 digest. `storeImageEvidence` writes the original to a write-once evidence path derived from that digest and writes the processed image to a separate artifact path. `deployScreening` invokes both services before returning a report.

Audit events are complete and append-only. A clinical override records WHO (reviewer ID), WHAT (grade change), WHEN (UTC timestamp), WHERE (facility/site), ACTION (`CLINICAL OVERRIDE`), OBJECT (`DR grade`), OLD VALUE (AI grade), NEW VALUE (final grade), and REASON (clinical review comment). These fields are persisted in `AUDIT_LOGS`.

Secrets: API keys, passwords, database credentials, JWT secrets, signing keys, and refresh tokens must come from an external secret manager or deployment environment. They must never be hard-coded or committed to source control. MATLAB configuration contains only non-secret issuer/audience and policy settings.
