# AlphaMind

AI-assisted market intelligence for US and UK equities. Initial scope: intraday and 1–10 day swing research, with bullish, bearish and neutral/abstain outcomes.

## Current implementation

- Flutter client foundation for Android, iOS and Web.
- FastAPI backend with health, demo-signal, live technical-analysis and AI research endpoints.
- Twelve Data OHLCV adapter for US and London Stock Exchange instruments.
- Transparent deterministic technical heuristic: SMA20, SMA50, RSI14 and latest-bar momentum.
- OpenAI Agents SDK market swarm: seven independent analysts run concurrently, followed by signal synthesis and coordinator QA.
- OpenAI Agents SDK engineering swarm: five independent product, architecture, implementation, QA and security reviews run concurrently, followed by a ranked proposal.
- PostgreSQL schema for users, subscriptions, assets, sources, signals, evidence, evaluations, agent runs and improvement proposals.
- GitHub Actions backend test workflow.

## Local development

1. Copy `.env.example` to `.env`.
2. Add `TWELVEDATA_API_KEY` for live OHLCV analysis. Add `OPENAI_API_KEY` for LLM research.
3. Run `docker compose up --build`.
4. API health: http://localhost:8000/health
5. API docs: http://localhost:8000/docs

#
### Run the Flutter client

```bash
cd apps/mobile
flutter create . --platforms=android,ios
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000
```

For an Android emulator, use `--dart-define=API_BASE_URL=http://10.0.2.2:8000`. For a physical device, use the development machine's LAN address and ensure the API CORS policy is configured for the client origin.

## API examples

- `GET /api/v1/signals` — synthetic fixtures only; response mode and each record are labelled DEMO.
- `GET /api/v1/market/AAPL/analysis?market=US&horizon=swing` — provider-backed OHLCV analysis.
- `GET /api/v1/market/VOD/analysis?market=UK&horizon=swing` — London Stock Exchange analysis (provider symbol mapping/entitlement may vary).
- `GET /api/v1/market/AAPL/backtest?market=US&horizon=swing&cost_bps=5` — historical SMA20/SMA50 long/flat simulation against buy-and-hold, with configurable per-change costs.
- `POST /api/v1/engineering/review` — run the parallel engineering swarm on supplied product/technical context; returns a proposal only.
- `POST /api/v1/research` — OpenAI multi-agent research narrative. No external data is implicitly supplied to this endpoint.

The live endpoint fails closed when the provider key is missing, the provider returns an error, or insufficient bars are available. It never substitutes demo fixtures.

## Signal methodology and limitations

The initial score is a transparent indicator-alignment heuristic, not a trained model and not a probability of profit or price direction. It uses SMA20, SMA50 when enough history exists, RSI14 and latest-bar momentum. It does not yet include news, fundamentals, transaction costs, liquidity, corporate actions, event risk, walk-forward validation or calibrated confidence. Do not interpret it as a validated trading edge.

Provider data may be delayed and is subject to plan-specific entitlements and redistribution restrictions. Confirm commercial rights before displaying or redistributing market data.

## Agent governance

Market specialists analyse only supplied evidence; they must identify missing information and cannot place trades. Engineering agents propose improvements and tests; they cannot self-approve, merge, deploy, access production secrets or promote models. Production releases and material model changes require human review.

## Not yet production-ready

Authentication, subscription enforcement, user/watchlist persistence, billing, comprehensive news/fundamental connectors, backtesting, monitoring, mobile release signing, store submission and production deployment remain future milestones.

## Disclaimer

AlphaMind is a research and analytics tool, not a broker or personalised investment adviser. Data can be delayed or incomplete. Verify information independently and assess suitability before making decisions.
