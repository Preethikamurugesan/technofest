# RETINA-AI FastAPI backend

Clinical decision-support backend for RETINA-AI. It stores only pseudonymous patient data, validates image bytes before immutable storage, authenticates with OAuth2-compatible bearer tokens, applies server-side RBAC, and records audit events.

## Run locally

1. `cd backend`, copy `.env.example` to `.env`, and set a strong `JWT_SECRET` plus a non-default bootstrap password.
2. Create an active facility (via the future admin endpoint or database migration) before creating a screening.
3. `py -m pip install -r requirements.txt`
4. `py -m alembic upgrade head`
5. `py -m uvicorn retina_api.main:app --reload --port 8000`

OpenAPI documentation is at `http://localhost:8000/api/docs`.

Run the non-network unit tests after dependencies are installed with `py -m pytest tests`. Use Alembic for deployment schemas: `py -m alembic revision --autogenerate -m "initial schema"`, then review the generated migration before `py -m alembic upgrade head`.

`MATLAB_MODE=mock` intentionally returns no grade or lesion results. It is a safe integration placeholder, not simulated clinical output. A validated MATLAB service must provide quality/analysis results before those endpoints can be enabled in production.

The existing frontend is deliberately unchanged. Configure its API base URL/proxy to `http://localhost:8000/api/v1` when it is ready to adopt the versioned API.

## Existing UI compatibility

The existing React demonstration UI calls unversioned `/api/*` routes. Set `LEGACY_DEMO_ENABLED=true` only for local demos to enable its `/api/health`, `/api/auth/demo`, `/api/dashboard`, `/api/screenings`, and `/api/screenings/{id}/process` calls. This bridge requires `X-Demo-Mode: true`, does not accept a real user session, and produces no clinical grade, confidence, lesion count, or evidence. Production clients must use `/api/v1` with OAuth2-compatible bearer tokens.
