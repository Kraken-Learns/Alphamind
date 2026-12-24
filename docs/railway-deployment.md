# Railway deployment runbook

## Lean service layout

- api: repository root, Dockerfile backend/Dockerfile, one small always-on instance.
- web: repository root, Dockerfile apps/web/Dockerfile, public domain.
- Do not provision PostgreSQL, Redis or a worker for the initial preview; the MVP does not use them at runtime.
- Keep the API at one replica: cache and daily AI request metering are process-local. Horizontal scaling requires shared cache and durable shared usage metering first.

## API variables

- DATABASE_URL: managed PostgreSQL connection string; required to enable registration, login and persistent watchlists. Use Railway's private database variable reference. Do not use a local SQLite file for production account data.
- JWT_SECRET_KEY: generate a cryptographically random secret of at least 32 characters; required to enable authentication. Keep it private.
- JWT_ACCESS_TOKEN_EXPIRE_MINUTES=60: access-token lifetime.

- OPENAI_API_KEY: secret; optional for deterministic analysis, required for AI research/review.
- OPENAI_MODEL: configurable model name; select a currently supported economical model and validate Agents SDK compatibility before changing it.
- TWELVEDATA_API_KEY: secret; required for live analysis.
- AI_DAILY_CALL_LIMIT=100: process-local total AI-call cap per UTC day. Zero blocks AI calls.
- MARKET_DATA_CACHE_TTL_INTRADAY=60
- MARKET_DATA_CACHE_TTL_SWING=900
- MARKET_DATA_CACHE_MAX_ENTRIES=256
- PORT=8000
- CORS_ORIGINS: exact origins only if browser clients call API directly; web proxy is same-origin.

The API binds to Railway's injected PORT. Keep /health independent of external providers.

## Web service

Set API_UPSTREAM=api.railway.internal:8000 on the web service, assuming the API service is named api and listens on port 8000. Set Dockerfile path apps/web/Dockerfile, generate a public domain, and verify same-origin /api/* proxying.

## Budget and scaling controls

The £100/month target covers infrastructure and AI only; it excludes Twelve Data commercial redistribution licensing, app-store fees, tax and developer time. It is not a guaranteed quote. Start with one small API instance, deterministic calculations for normal requests, bounded Twelve Data caching, lean one-call AI requests, and deep specialist workflows only on explicit demand. Set Railway and OpenAI billing alerts and review usage weekly. The daily guard is process-local and not a currency budget; it does not replace provider-side spending limits. Before public signup or additional replicas, implement shared per-account quotas and durable usage metering.

## Deferred infrastructure

PostgreSQL is now required for accounts and watchlists. Provision a Railway PostgreSQL service and connect DATABASE_URL before enabling those endpoints. Add Redis only for shared caching, distributed rate limits or queue workloads. Add Redis only for shared caching, distributed rate limits or queue workloads. Do not add cron/workers until idempotent jobs, persistence, retry/timeout policy, provider-call budgets and duplicate-run protection are tested.

## Release gates

- Backend and Flutter CI green; build both Docker images before claiming deployment verified.
- Validate Twelve Data symbols, timestamps, entitlements and commercial redistribution rights.
- Keep provider keys server-side and out of frontend assets/build logs.
- Account endpoints are an MVP: add email verification, password reset, login throttling, security monitoring, backup/restore drills and a full security review before public signup.
- Implement server-side subscription entitlements, billing, monitoring, backups and complete security review before paid production launch.
- Humans approve merges, deployments and model promotions. No broker execution.
