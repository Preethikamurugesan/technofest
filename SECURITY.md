# Security

This is a healthcare application prototype. Production deployment requires HTTPS/TLS termination, OAuth 2.0/OpenID Connect, MFA, backend RBAC, input/file validation, rate limiting, CSRF protection where applicable, encrypted storage/backups, secret management, least-privilege database roles, model checksum verification, session expiry, protected object paths, injection-safe parameterized queries, and immutable audit logs.

Never commit API keys, passwords, database credentials, JWT secrets, private keys, refresh tokens, or other secrets. Use an external secret manager. See `security/README.md` for the operational checklist.
