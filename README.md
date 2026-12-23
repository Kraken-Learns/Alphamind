# AlphaMind

AI-assisted market intelligence for US and UK equities. Initial scope: intraday and 1–10 day swing research, with bullish and bearish signals.

## Status
Milestone 1 foundation. Any demo data is synthetic and must not be treated as investment advice. Live data ingestion, authentication, billing, broker integration, backtesting and production deployment are not yet implemented.

## Architecture
- `apps/mobile`: Flutter client for Android, iOS and Web.
- `backend`: FastAPI API and OpenAI agent orchestration.
- `infrastructure/db`: PostgreSQL schema.
- `agents`: agent roles and governance.
- `.github/workflows`: continuous integration.

## Local development
1. Copy `.env.example` to `.env`; set `OPENAI_API_KEY` for LLM research.
2. Run `docker compose up --build`.
3. API health: http://localhost:8000/health
4. API docs: http://localhost:8000/docs

## Agent governance
Agents provide research and engineering proposals. Market agents do not place trades. Engineering agents work on isolated branches and open pull requests; they cannot self-approve, merge, deploy, access production secrets or promote models. Human approval is required for releases and material model changes.

## Commercial and regulatory readiness
Confirm market-data licensing and redistribution rights before commercial use. Add authentication, subscription enforcement, audit logs, security review, monitoring, backtesting and compliance review before launch.

## Disclaimer
AlphaMind is a research and analytics tool, not a broker or personalised investment adviser. Data can be delayed or incomplete. Verify information independently and assess suitability before making financial decisions.
