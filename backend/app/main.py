from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from backend.app.demo import demo_signals
from backend.app.schemas import ResearchRequest, ResearchResponse
from backend.app.market_swarm import run_market_research
from backend.app.market_data import fetch_bars, MarketDataUnavailable
from backend.app.indicators import analyse_bars

app = FastAPI(title="AlphaMind API", version="0.2.0", description="Market intelligence research API. Demo signals are synthetic; live analysis requires a configured licensed data provider.")
app.add_middleware(CORSMiddleware, allow_origins=["http://localhost:5000", "http://localhost:8000", "http://localhost:3000"], allow_credentials=False, allow_methods=["GET", "POST"], allow_headers=["Content-Type", "Authorization"])

@app.get("/health")
def health():
    return {"status": "ok", "service": "alphamind-api"}

@app.get("/api/v1/signals")
def signals():
    return {"mode": "demo", "signals": demo_signals()}

@app.get("/api/v1/market/{ticker}/analysis")
async def market_analysis(
    ticker: str,
    market: str = Query(pattern="^(US|UK)$"),
    horizon: str = Query(default="swing", pattern="^(intraday|swing)$"),
):
    if not ticker or len(ticker) > 15:
        raise HTTPException(status_code=422, detail="Ticker must contain 1–15 characters.")
    try:
        market_data = await fetch_bars(ticker, market, horizon)
        return analyse_bars(market_data, horizon)
    except MarketDataUnavailable as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Market data request failed: {type(exc).__name__}")

@app.post("/api/v1/research", response_model=ResearchResponse)
async def research(request: ResearchRequest):
    try:
        analysis = await run_market_research(request.ticker.upper(), request.market, request.horizon, request.question)
        return ResearchResponse(ticker=request.ticker.upper(), market=request.market, horizon=request.horizon, analysis=analysis)
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Research run failed: {type(exc).__name__}")
