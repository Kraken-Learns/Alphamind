from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from backend.app.demo import demo_signals
from backend.app.schemas import ResearchRequest, ResearchResponse, EngineeringReviewRequest, EngineeringReviewResponse
from backend.app.market_swarm import run_market_research
from backend.app.market_data import fetch_bars, MarketDataUnavailable
from backend.app.indicators import analyse_bars
from backend.app.backtest import run_sma_backtest
from backend.app.engineering_swarm import run_engineering_review
from backend.app.config import settings
from backend.app.usage_budget import reserve_ai_call, AIBudgetExceeded

app = FastAPI(title="AlphaMind API", version="0.3.0", description="Research-only US equities intelligence API. Demo signals are synthetic; live analysis requires a configured licensed data provider.")
app.add_middleware(CORSMiddleware, allow_origins=[origin.strip() for origin in settings.cors_origins.split(",") if origin.strip()], allow_origin_regex=r"^https?://(localhost|127.0.0.1)(:\\d+)?$", allow_credentials=False, allow_methods=["GET", "POST"], allow_headers=["Content-Type", "Authorization"])

@app.get("/health")
def health():
    return {"status": "ok", "service": "alphamind-api"}

@app.get("/api/v1/signals")
def signals():
    return {"mode": "demo", "signals": demo_signals()}

@app.get("/api/v1/market/{ticker}/analysis")
async def market_analysis(ticker: str, market: str = Query(default="US", pattern="^US$"), horizon: str = Query(default="swing", pattern="^(intraday|swing)$")):
    if not ticker or len(ticker) > 15:
        raise HTTPException(status_code=422, detail="Ticker must contain 1–15 characters.")
    try:
        data = await fetch_bars(ticker, market, horizon)
        return analyse_bars(data, horizon)
    except MarketDataUnavailable as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Market data request failed: {type(exc).__name__}")

@app.get("/api/v1/market/{ticker}/backtest")
async def market_backtest(ticker: str, market: str = Query(default="US", pattern="^US$"), horizon: str = Query(default="swing", pattern="^(intraday|swing)$"), cost_bps: float = Query(default=5.0, ge=0, le=100)):
    try:
        data = await fetch_bars(ticker, market, horizon)
        result = run_sma_backtest(data["bars"], cost_bps)
        return {"ticker": ticker.upper(), "market": market, "horizon": horizon, "provider": data["provider"], "interval": data["interval"], "retrieved_at": data["retrieved_at"], "latest_bar_at": data["latest_bar_at"], "status": "historical_simulation_only", **result}
    except MarketDataUnavailable as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Backtest request failed: {type(exc).__name__}")

@app.post("/api/v1/engineering/review", response_model=EngineeringReviewResponse)
async def engineering_review(request: EngineeringReviewRequest):
    try:
        reserve_ai_call()
        proposal = await run_engineering_review(request.area, request.context, request.depth)
        return EngineeringReviewResponse(area=request.area, proposal=proposal)
    except AIBudgetExceeded as exc:
        raise HTTPException(status_code=429, detail=str(exc))
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Engineering review failed: {type(exc).__name__}")

@app.post("/api/v1/research", response_model=ResearchResponse)
async def research(request: ResearchRequest):
    try:
        reserve_ai_call()
        analysis = await run_market_research(request.ticker.upper(), request.market, request.horizon, request.question, request.depth)
        return ResearchResponse(ticker=request.ticker.upper(), market=request.market, horizon=request.horizon, analysis=analysis)
    except AIBudgetExceeded as exc:
        raise HTTPException(status_code=429, detail=str(exc))
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Research run failed: {type(exc).__name__}")
