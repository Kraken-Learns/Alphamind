# Railway deployment runbook

This repository supports two Railway services from the same GitHub repository: the FastAPI backend and a Flutter web frontend. Both use the repository root as the build context.

## Service layout

- `api`: root directory `/`, Dockerfile path `backend/Dockerfile`, public domain enabled.
- `web`: root directory `/`, Dockerfile path `apps/web/Dockerfile`, public domain enabled.
- `Postgres`: Railway-managed PostgreSQL service.
- `Redis`: optional for the current API; provision when Redis-backed features are enabled.

The web container builds the Flutter app and serves it with Nginx. Nginx forwards same-origin `/api/*` requests over Railway private networking to the API service. This avoids browser CORS configuration for the web client.

## API variables

Set these in the API service's Variables tab. Use Railway reference variables for database/Redis credentials rather than copying credentials into source control.

- `OPENAI_API_KEY`: secret; required only for OpenAI agent workflows.
- `OPENAI_MODEL`: optional; defaults to `gpt-4.1-mini`.
- `TWELVEDATA_API_KEY`: secret; required for live market analysis.
- `PORT`: set to `8000` so the web service can reach the API at the stable private port.
- `DATABASE_URL`: reference the Postgres service's `DATABASE_URL`. Confirm the driver scheme is compatible with psycopg before enabling database-backed features; the current MVP does not yet initialise application database connections at startup.
- `REDIS_URL`: reference the Redis service's connection URL when Redis-backed features are enabled.
- `CORS_ORIGINS`: not required for the same-origin web proxy; add exact origins only if another browser client calls the API directly.

The API container binds to Railway's injected `PORT` (8000 is configured above). `/health` must remain a fast liveness endpoint and must not depend on external providers.

## Web service variables

Set these on the `web` service:

- `API_UPSTREAM=api.railway.internal:8000` — assumes the API Railway service is named `api` and has `PORT=8000`.
- Railway injects `PORT` for the web service; Nginx is configured to listen on that value.

In Railway, create a second service from the same GitHub repository. Set its root directory to `/` and Dockerfile path to `apps/web/Dockerfile`. Generate a public domain for this service. The frontend uses a same-origin reverse proxy for `/api`, so do not set a browser API URL or expose provider keys to the frontend.

## Database initialisation

The SQL schema at `infrastructure/db/001_init.sql` is the current baseline. Apply it once to the newly provisioned PostgreSQL database using Railway's database query interface or a trusted local `psql` session over the database's authorised connection. A versioned migration runner is a prerequisite before repeated production schema changes; do not rely on the local Docker Compose init mount in Railway.

## Deploy sequence

1. Create a Railway project and deploy this GitHub repository as the `api` service (root `/`, Dockerfile `backend/Dockerfile`).
2. Set API variables, including `PORT=8000`, and generate an API domain. Verify `https://<api-domain>/health` returns healthy.
3. Add PostgreSQL. Add Redis only when the Redis-backed features are enabled.
4. Add a second service from the same repository as `web` (root `/`, Dockerfile `apps/web/Dockerfile`).
5. Set `API_UPSTREAM=api.railway.internal:8000` on the web service and generate its public domain.
6. Open the web domain and verify the dashboard loads. Check that `/api/v1/signals` is served through the web domain and that live analysis works after the Twelve Data key is configured.

## Scheduled agents

Do not create a cron deployment until an idempotent job entry point, persistent run records, bounded provider calls, timeout/retry policy and duplicate-run protection are implemented and tested. Railway cron jobs run in UTC and must exit after completing their work. Start with one daily research run; increase frequency only after measuring Twelve Data and OpenAI usage against the monthly budget.

## Release gates

- Backend and Flutter CI green; build both Docker images before calling the deployment verified.
- Twelve Data key validated against permitted US and UK symbols and the selected account's entitlements.
- No demo fixtures presented as live data.
- API keys are secret variables and absent from build logs or frontend assets.
- Database schema applied and backup policy reviewed.
- Data licensing/redistribution rights confirmed before exposing market data to end users.
- Human approval required for code merges, deployments, and model promotions.

This is an MVP deployment path, not a production-readiness certification. Authentication, subscription billing, operational monitoring, migration automation, and a complete security review are still outstanding.
