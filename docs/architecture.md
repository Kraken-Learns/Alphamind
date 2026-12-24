# AlphaMind architecture

## Product boundary

AlphaMind is an AI-assisted market intelligence and research product for US equities, covering intraday and 1–10 day swing horizons. It is research-only: it does not connect to a broker, place orders, or provide personalised investment advice.

## Current application architecture

- **Flutter client:** one Flutter codebase for web, Android and iOS.
- **FastAPI service:** versioned REST API for scanning, technical analysis, fundamentals, historical simulation, accounts, watchlists and AI research.
- **Market data:** Twelve Data supplies OHLCV history and company statistics. Provider keys stay server-side.
- **Deterministic analysis:** SMA20, SMA50, RSI14, momentum and a transparent alignment heuristic. Scores are not calibrated probabilities.
- **AI research:** optional OpenAI interpretation. Lean mode uses one coordinator call; deep mode invokes specialist agents. The evidence packet includes fundamentals when the provider returns them.
- **Persistence:** PostgreSQL stores accounts, password hashes, private watchlists and bounded per-user research history. SQLite is for local tests only.
- **Deployment:** Railway runs the API, web frontend and PostgreSQL as separate services.

## Evidence pipeline

1. Validate the requested US ticker and horizon.
2. Retrieve provider OHLCV and company statistics through bounded caches.
3. Normalize provider data and retain source, retrieval and latest-bar timestamps.
4. Compute deterministic technical indicators and expose descriptive fundamental metrics.
5. If AI research is requested, pass only the available evidence to the coordinator and specialists.
6. Label missing evidence domains explicitly; the model must abstain rather than invent data.
7. Return research-only output with uncertainty and limitations.

## Evidence coverage

| Domain | Current status |
|---|---|
| US OHLCV / technicals | Connected through Twelve Data |
| Company statistics / fundamentals | Connected through Twelve Data |
| Historical strategy simulation | Implemented; simplified SMA20/SMA50 long/flat model |
| News and catalysts | Not integrated |
| Social sentiment | Not integrated |
| Macro data | Not integrated |
| UK equities | Not supported |
| Broker execution | Intentionally out of scope |

Do not describe unsupported domains as live evidence. Before adding news, social or macro feeds, verify contractual ingestion and redistribution rights and retain publisher, URL, publication time, retrieval time, content hash and licence metadata.

## Key invariants

- Missing or stale data must lower evidence quality or suppress output; never fabricate.
- LLMs interpret evidence; deterministic services own arithmetic, thresholds and risk constraints.
- Scores are heuristics, not probabilities or guarantees.
- Backtests must disclose assumptions and must not be presented as proof of a trading edge.
- User data is private and scoped by authenticated account.
- Subscription entitlements must be enforced server-side, never only in Flutter.
- Engineering agents may propose and test changes, but humans approve merges, production releases and model promotions.

## Next architecture milestones

1. Shared, durable per-account quotas and rate limits before horizontal scaling or public signup.
2. Email verification, password reset, login throttling, audit/security monitoring and account recovery.
3. Durable signal/evidence records with source provenance, freshness checks and expiry.
4. Point-in-time datasets, realistic execution costs, walk-forward validation and out-of-sample evaluation.
5. Licensed news, filings and macro integrations; social data only where permitted.
6. Server-side subscription entitlements and billing before paid launch.
7. Database migrations, automated backups and tested restore procedures.
8. Observability, alerting, incident runbooks and a release checklist.

## Operating model

The product has two bounded systems:

1. Market intelligence: provider ingestion -> normalization -> evidence -> specialist analysis -> deterministic risk gates -> research output -> evaluation.
2. Engineering improvement: telemetry/issues -> proposal -> human approval -> isolated branch -> CI/security review -> staging -> human release approval.

The systems must remain separated: market agents cannot change their own evaluation gates, and engineering agents cannot self-approve, merge or deploy.
