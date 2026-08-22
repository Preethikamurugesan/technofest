# RETINA-AI Frontend

React/Vite responsive web application for the screening prototype. It calls the root Node API through `/api` and keeps clinical logic in backend/AI services.

Run from the repository root:

```powershell
Push-Location frontend
npm.cmd run dev
Pop-Location
```

The production build is generated with `npm.cmd run build` and served by the root `server.js` host when `frontend/dist` exists.

The visible results are DEMO AI OUTPUT and are not clinical diagnoses. Production authentication must use OAuth 2.0/OpenID Connect rather than the local demo endpoint.
