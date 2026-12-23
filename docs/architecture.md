# AlphaMind architecture decisions

## Two bounded systems
1. Market intelligence: ingestion -> normalization -> evidence store -> specialist analysis -> deterministic scoring/risk gates -> research signal -> evaluation.
2. Engineering improvement: telemetry/issues -> proposal -> human approval -> isolated branch/worktree -> CI -> security review -> staging -> human release approval.

## Key invariants
- Every signal stores as-of time, horizon, model version, source references and evidence quality.
- Missing or stale data must lower evidence quality or suppress output; never fabricate.
- LLMs interpret evidence; deterministic services own arithmetic, thresholds and risk constraints.
- Backtests use point-in-time data and realistic costs.
- Engineering agents cannot self-approve, merge, deploy or promote market models.
- Subscription entitlements are enforced server-side, never only in Flutter.

## Suggested event flow
Market provider adapters publish normalized events. A queue distributes them to deduplication and enrichment workers. Feature computation stores timestamped features. The research coordinator analyses a bounded evidence packet. A deterministic signal service validates score, freshness, liquidity and risk gates. The API serves versioned research records.

## First milestone limits
No live data provider, authentication, payments, broker integration, or production deployment is included. Demo data is synthetic. Research endpoint has no external market data context by default.
