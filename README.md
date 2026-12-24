# AlphaMind

AI-assisted market intelligence for US equities: intraday and 1–10 day swing research, bullish/bearish/neutral outcomes. Research only; no broker execution.

## Architecture

- Flutter client foundation for Android, iOS and Web.
- FastAPI API; deterministic Python technical analysis is the default and requires no LLM call.
- Twelve Data OHLCV adapter for US equities only, with bounded in-process caching (60 seconds intraday, 15 minutes swing by default).
- Deterministic SMA20, SMA50, RSI14 and momentum indicators. Alignment score is a heuristic, not a probability.
- Optional OpenAI interpretation: one AI call by default (depth="lean"); explicit depth="deep" enables the specialist research swarm.
- PostgreSQL-backed email/password accounts and private per-user watchlists. Requires DATABASE_URL and JWT_SECRET_KEY.
- Daily AI request guard defaults to 100 calls per UTC day. Configure AI_DAILY_CALL_LIMIT; zero blocks AI requests.
- GitHub Actions backend tests and Flutter checks.

## Local development

1. Copy .env.example to .env.
2. Add TWELVEDATA_API_KEY for live OHLCV. Add OPENAI_API_KEY only for AI research/review.
3. For accounts, configure DATABASE_URL (local PostgreSQL or SQLite for local development only) and a random JWT_SECRET_KEY of at least 32 characters.
4. Run docker compose up --build (API only).
5. API health: http://localhost:8000/health; docs: http://localhost:8000/docs.

Run Flutter from apps/mobile: flutter pub get, then flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000. Android emulator: http://10.0.2.2:8000.

## API

- GET /api/v1/signals — synthetic fixtures only, explicitly labelled DEMO.
- GET /api/v1/market/universe — starter US ticker universe.
- GET /api/v1/market/scan?tickers=AAPL,MSFT&horizon=swing — provider-backed scan, up to 10 tickers.
- GET /api/v1/market/AAPL/analysis?market=US&horizon=swing — deterministic provider-backed analysis.
- GET /api/v1/market/AAPL/fundamentals — cached Twelve Data company statistics, valuation, profitability, growth, balance-sheet and trading metrics.
- GET /api/v1/market/AAPL/backtest?market=US&horizon=swing&cost_bps=5 — historical SMA20/SMA50 long/flat simulation.
- POST /api/v1/auth/register and POST /api/v1/auth/login — email/password account creation and bearer-token login.
- GET /api/v1/auth/me — current authenticated account.
- GET /api/v1/watchlist — list the authenticated user's saved tickers.
- GET /api/v1/research/history — list the authenticated user's most recent saved research runs (maximum 100 retained).
- DELETE /api/v1/research/history/{id} — delete one of the authenticated user's saved research runs.
- POST /api/v1/watchlist/{ticker} — add a ticker to the authenticated user's watchlist.
- DELETE /api/v1/watchlist/{ticker} — remove a ticker from the authenticated user's watchlist.
- POST /api/v1/research — optional AI interpretation; defaults to one-call lean mode.
- POST /api/v1/engineering/review — proposal-only engineering review.

## Cost envelope and limits

Target: **£100/month for hosting and AI**, excluding Twelve Data commercial market-data licensing, app-store fees, tax and developer time. This is a budget target, not a price guarantee. Use one small API instance, deterministic calculations for routine requests, cached OHLCV and deep agents only on explicit demand. Configure Railway/OpenAI billing alerts and review actual usage weekly.

The in-process daily AI cap is a safety rail, not a monetary guarantee or per-user quota. It resets at UTC midnight and requires one API replica. Before scaling horizontally or opening public signup, implement shared per-account quotas and durable usage metering.

## Data and research limitations

US OHLCV technical evidence and Twelve Data company statistics are connected. Fundamentals are provider-supplied descriptive metrics, not a valuation conclusion. UK markets are out of scope. News, social sentiment and macro agents must abstain until licensed feeds are integrated. Never fabricate evidence. Twelve Data plans have entitlements and redistribution restrictions; confirm commercial display/redistribution rights and obtain the appropriate business plan before serving paying customers. This licensing cost may be outside the £100 infrastructure/AI target.

The score is a transparent heuristic, not a trained model or probability of profit/direction. Backtests are simplified historical simulations and do not establish a trading edge.

## Product and release governance

Subscription SaaS (free and premium) remains the product direction. Basic email/password authentication, per-user watchlists and private research history (for authenticated research runs; latest 100 retained per account) are implemented, but email verification, password reset, abuse/rate limiting, subscription enforcement, billing, durable signal history, monitoring, mobile signing/store submission and production launch checks remain outstanding. Configure a managed PostgreSQL DATABASE_URL and a random JWT_SECRET_KEY (at least 32 characters) before enabling accounts in Railway. Do not use ephemeral SQLite storage for production accounts.

No broker integration or order execution. Engineering agents only propose; humans approve code merges, deployments and model promotions.

## Deployment

See docs/railway-deployment.md. Railway API and Flutter web services are separate. Keep one API replica while using process-local cache and AI metering. Provision a managed PostgreSQL service for accounts and watchlists.

## Disclaimer

AlphaMind is a research and analytics tool, not a broker or personalised investment adviser. Data can be delayed or incomplete. Verify information independently.
