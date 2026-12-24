# AlphaMind

AI-assisted market intelligence for US equities: intraday and 1–10 day swing research, bullish/bearish/neutral outcomes. Research only; no broker execution.

## Lean MVP architecture

- Flutter client foundation for Android, iOS and Web.
- FastAPI API; deterministic Python technical analysis is the default and requires no LLM call.
- Optional OpenAI interpretation: one AI call by default (depth="lean"). Explicit depth="deep" retains the seven-specialist market swarm and multi-pass synthesis.
- Engineering review defaults to one coordinator call; depth="deep" opts into five parallel reviewers plus coordinator.
- Twelve Data OHLCV adapter for US and LSE symbols, with bounded in-process caching (60 seconds intraday, 15 minutes swing by default).
- Deterministic SMA20, SMA50, RSI14 and momentum indicators. Alignment score is a heuristic, not a probability.
- Daily AI request guard defaults to 100 calls per UTC day. Configure AI_DAILY_CALL_LIMIT; zero blocks AI requests.
- PostgreSQL, Redis, persistent agent workers and scheduled jobs are deferred until authentication, billing, durable history or queue workloads require them.
- GitHub Actions backend tests and Flutter checks.

## Local development

1. Copy .env.example to .env.
2. Add TWELVEDATA_API_KEY for live OHLCV. Add OPENAI_API_KEY only for AI research/review.
3. Run docker compose up --build (API only).
4. API health: http://localhost:8000/health; docs: http://localhost:8000/docs.

Run Flutter from apps/mobile: flutter pub get, then flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000. Android emulator: http://10.0.2.2:8000.

## API

- GET /api/v1/signals — synthetic fixtures only, explicitly labelled DEMO.
- GET /api/v1/market/AAPL/analysis?market=US&horizon=swing — deterministic provider-backed analysis, no AI call.
- GET /api/v1/market/VOD/analysis?market=UK&horizon=swing — LSE analysis; provider symbol mapping/entitlement may vary.
- GET /api/v1/market/AAPL/backtest?market=US&horizon=swing&cost_bps=5 — historical SMA20/SMA50 long/flat simulation.
- POST /api/v1/research — AI interpretation; defaults to one-call lean mode. Set depth to deep for the specialist swarm.
- POST /api/v1/engineering/review — proposal-only review; defaults to one call. Set depth to deep for five independent reviewers.

## Cost envelope and limits

Target: **£100/month for hosting and AI**, excluding Twelve Data commercial market-data licensing, app-store fees, tax and developer time. This is a budget target, not a price guarantee. Use one small API instance, deterministic calculations for routine requests, cached OHLCV and deep agents only on explicit demand. Configure Railway/OpenAI billing alerts and review actual usage weekly.

The in-process daily AI cap is a safety rail, not a monetary guarantee or per-user quota. It resets at UTC midnight and requires one API replica. Before scaling horizontally or opening public signup, implement shared per-account quotas and durable usage metering.

## Data and research limitations

Only US OHLCV technical evidence is currently connected. UK markets are out of scope. News, social sentiment, company fundamentals and macro agents must abstain until real feeds are integrated. Never fabricate evidence. Twelve Data plans have entitlements and redistribution restrictions; confirm commercial display/redistribution rights and obtain the appropriate business plan before serving paying customers. This licensing cost may be outside the £100 infrastructure/AI target.

The score is a transparent heuristic, not a trained model or probability of profit/direction. Backtests are simplified historical simulations and do not establish a trading edge.

## Product and release governance

Subscription SaaS (free and premium) remains the product direction, but authentication, server-side subscription enforcement, billing, user/watchlist persistence, monitoring, mobile signing/store submission and production deployment remain outstanding. No broker integration or order execution. Engineering agents only propose; humans approve code merges, deployments and model promotions.

## Deployment

See docs/railway-deployment.md. Railway API and Flutter web services are separate. Keep one API replica while using process-local cache and AI metering. Provision database/Redis only when a feature demonstrably requires them.

## Disclaimer

AlphaMind is a research and analytics tool, not a broker or personalised investment adviser. Data can be delayed or incomplete. Verify information independently.
