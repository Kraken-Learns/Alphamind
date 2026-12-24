# Railway deployment runbook

## Current production layout

The Railway project is `upbeat-liberation` in the `kraken-learns's Projects` workspace. Its production environment contains three services:

- **Alphamind:** FastAPI API, built from `backend/Dockerfile`, one replica in `ams`.
- **web:** Flutter web build served by Nginx, built from `apps/web/Dockerfile`, one replica in `ams`.
- **Postgres:** managed PostgreSQL service with a persistent volume mounted at `/var/lib/postgresql/data`.

Keep the API at one replica while the market-data cache and daily AI-call guard are process-local. Horizontal scaling requires shared caching, durable shared usage metering and distributed rate limits first.

## API variables

The API service uses these variables (keep all secret values private):

- `DATABASE_URL`: Railway private reference to the Postgres service; required for accounts, watchlists and research history.
- `JWT_SECRET_KEY`: cryptographically random secret of at least 32 characters.
- `JWT_ACCESS_TOKEN_EXPIRE_MINUTES=60`: access-token lifetime.
- `OPENAI_API_KEY`: optional for deterministic analysis; required for AI research and engineering review.
- `OPENAI_MODEL`: configurable supported model.
- `TWELVEDATA_API_KEY`: required for live OHLCV and company statistics.
- `AI_DAILY_CALL_LIMIT=100`: process-local total AI-call cap per UTC day. Zero blocks AI calls.
- `MARKET_DATA_CACHE_TTL_INTRADAY=60`
- `MARKET_DATA_CACHE_TTL_SWING=900`
- `MARKET_DATA_CACHE_MAX_ENTRIES=256`
- `PORT`: injected by Railway; API binds to it.

The API health route is `/health` and must remain independent of external providers.

## Web service

Set `API_UPSTREAM=Alphamind.railway.internal:8000` (or the actual private service DNS name) on the web service. The Nginx config proxies same-origin `/api/*` requests to the API. The web service listens on Railway's injected `PORT` and its Railway domain routes to port 8080.

## Database and persistence

PostgreSQL is already part of the production environment. Keep its persistent volume mounted and use Railway's private `DATABASE_URL` reference from the API service. Never use ephemeral SQLite for production account data.

The FastAPI startup currently uses SQLAlchemy `create_all` for the account tables. The SQL file in `infrastructure/db/001_init.sql` describes a broader future schema but is not an automated migration runner. Add versioned migrations and a tested backup/restore process before changing production schemas.

Review staged Railway changes before committing them. Do not provision a second unattached database volume or remove the live Postgres volume as part of routine deployment.

## Cost and scaling controls

The £100/month target covers infrastructure and AI only; it excludes Twelve Data commercial redistribution licensing, app-store fees, tax and developer time. It is not a guaranteed quote. Start with one small API instance, deterministic calculations for routine requests, bounded provider caching, lean one-call AI requests and deep specialist workflows only on explicit demand. Set Railway and OpenAI billing alerts and review usage weekly.

The daily AI guard is process-local and is not a currency budget or per-user quota. It does not replace provider-side spending limits. Before public signup or additional replicas, implement shared per-account quotas and durable usage metering.

## Deferred infrastructure

Do not add Redis, queues or workers until there is a concrete shared-cache, distributed-rate-limit or idempotent-job requirement. Any scheduled ingestion needs persistence, retries, timeouts, provider-call budgets and duplicate-run protection.

## Release gates

- Backend and Flutter CI green; build both Docker images before claiming deployment verified.
- Validate Twelve Data symbols, timestamps, entitlements and commercial redistribution rights.
- Keep provider keys server-side and out of frontend assets/build logs.
- Add email verification, password reset, login throttling, security monitoring, backup/restore drills and a full security review before public signup.
- Implement server-side subscription entitlements and billing before paid production launch.
- Humans approve merges, deployments and model promotions. No broker execution.
