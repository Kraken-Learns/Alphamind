# Railway deployment runbook

This repository is configured to build the API from `backend/Dockerfile`. The `railway.json` file sets the start command, `/health` health check and restart policy. Deploy the API service from the GitHub repository; add managed PostgreSQL and Redis services to the same Railway project.

## Service layout

- `api`: this repository, root directory `/`, Dockerfile `backend/Dockerfile`, public domain enabled.
- `Postgres`: Railway-managed PostgreSQL service.
- `Redis`: optional for the current API; provision when enabling caching and queued jobs.

## API variables

Set these in the API service's Variables tab. Use Railway reference variables for database/Redis credentials rather than copying credentials into source control.

- `OPENAI_API_KEY`: secret; required only for OpenAI agent workflows.
- `OPENAI_MODEL`: optional; defaults to `gpt-4.1-mini`.
- `TWELVEDATA_API_KEY`: secret; required for live market analysis.
- `DATABASE_URL`: reference the Postgres service's `DATABASE_URL`. Confirm the driver scheme is compatible with psycopg before enabling database-backed features; the current MVP does not yet initialise application database connections at startup.
- `REDIS_URL`: reference the Redis service's connection URL when Redis-backed features are enabled.
- `CORS_ORIGINS`: add the exact deployed web-app origin(s) when the web client is hosted separately. Do not use wildcard origins with credentialed requests.

Railway injects `PORT`; the container now binds to it. `/health` must remain a fast liveness endpoint and must not depend on external providers.

## Database initialisation

The SQL schema at `infrastructure/db/001_init.sql` is the current baseline. Apply it once to the newly provisioned PostgreSQL database using Railway's database query interface or a trusted local `psql` session over the database's authorised connection. A versioned migration runner is a prerequisite before repeated production schema changes; do not rely on the local Docker Compose init mount in Railway.

## Deploy sequence

1. Create a Railway project and deploy this GitHub repository as the `api` service.
2. Add PostgreSQL. Add Redis only when the Redis-backed features are enabled.
3. Set the variables above; keep API keys in Railway Variables, never in Git commits or chat.
4. Generate a public domain for the API and verify `https://<domain>/health` returns healthy.
5. Verify `/docs` only in a non-production environment; disable public API docs before a public production launch.
6. Configure the Flutter web build with `API_BASE_URL` set to the API domain and host the generated `build/web` output on a static host/CDN. Android and iOS builds must use the same HTTPS API base URL.

## Scheduled agents

Do not create a cron deployment until an idempotent job entry point, persistent run records, bounded provider calls, timeout/retry policy and duplicate-run protection are implemented and tested. Railway cron jobs run in UTC and must exit after completing their work. Start with one daily research run; increase frequency only after measuring Twelve Data and OpenAI usage against the monthly budget.

## Release gates

- Backend and Flutter CI green.
- Twelve Data key validated against permitted US and UK symbols and the selected account's entitlements.
- No demo fixtures presented as live data.
- API keys are secret variables and absent from build logs.
- Database schema applied and backup policy reviewed.
- Data licensing/redistribution rights confirmed before exposing market data to end users.
- Human approval required for code merges, deployments, and model promotions.
