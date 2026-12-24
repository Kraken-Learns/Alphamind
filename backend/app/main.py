from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from backend.app.demo import demo_signals
from backend.app.schemas import ResearchRequest, ResearchResponse, EngineeringReviewRequest, EngineeringReviewResponse
from backend.app.market_swarm import run_market_research
from backend.app.market_data import fetch_bars, MarketDataUnavailable
from backend.app.fundamentals import fetch_fundamentals, FundamentalsUnavailable
from backend.app.indicators import analyse_bars
from backend.app.backtest import run_sma_backtest
from backend.app.engineering_swarm import run_engineering_review
from backend.app.config import settings
from backend.app.usage_budget import reserve_ai_call, AIBudgetExceeded
from backend.app.scanner import DEFAULT_US_UNIVERSE, normalise_tickers, rank_scan_results
from backend.app.accounts import (router as accounts_router, initialize_database, optional_current_user, get_optional_db, save_research_run, User)
from backend.app.portfolio_risk import router as portfolio_risk_router

app = FastAPI(title="AlphaMind API", version="0.3.0", description="Research-only US equities intelligence API. Demo signals are synthetic; live analysis requires a configured licensed data provider.")
app.include_router(accounts_router)
app.include_router(portfolio_risk_router)

@app.on_event("startup")
def startup_database():
    initialize_database()

app.add_middleware(CORSMiddleware, allow_origins=[origin.strip() for origin in settings.cors_origins.split(",") if origin.strip()], allow_origin_regex=r"^https?://(localhost|127.0.0.1)(:\d+)?$", allow_credentials=False, allow_methods=["GET", "POST", "DELETE"], allow_headers=["Content-Type", "Authorization"])

@app.get("/health")
def health():
    return {"status": "ok", "service": "alphamind-api"}

@app.get("/api/v1/signals")
def signals():
    return {"mode": "demo", "signals": demo_signals()}

@app.get("/api/v1/market/universe")
def market_universe():
    return {
        "market": "US",
        "universe": DEFAULT_US_UNIVERSE,
        "count": len(DEFAULT_US_UNIVERSE),
        "note": "Starter scan universe, not a recommendation or a comprehensive market listing.",
    }

@app.get("/api/v1/market/scan")
async def market_scan(
    tickers: str = Query(default=",".join(DEFAULT_US_UNIVERSE), description="Comma-separated US ticker symbols; maximum 10."),
    horizon: str = Query(default="swing", pattern="^(intraday|swing)$"),
):
    try:
        symbols = normalise_tickers(tickers)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))

    analyses = []
    failures = []
    # Deliberately sequential: keeps provider request bursts bounded on the starter plan.
    for symbol in symbols:
        try:
            data = await fetch_bars(symbol, "US", horizon)
            analyses.append(analyse_bars(data, horizon))
        except MarketDataUnavailable as exc:
            failures.append({"ticker": symbol, "error": str(exc)})
        except Exception as exc:
            failures.append({"ticker": symbol, "error": f"Analysis failed: {type(exc).__name__}"})

    ranked = rank_scan_results(analyses)
    return {
        "market": "US",
        "horizon": horizon,
        "requested": len(symbols),
        "analysed": len(ranked),
        "failed": len(failures),
        "status": "ok" if not failures else "partial" if ranked else "unavailable",
        "ranking_method": "absolute distance from neutral heuristic score; not predictive confidence",
        "results": ranked,
        "failures": failures,
    }


@app.get("/api/v1/market/{ticker}/fundamentals")
async def market_fundamentals(ticker: str, market: str = Query(default="US", pattern="^US$")):
    try:
        return await fetch_fundamentals(ticker)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))
    except FundamentalsUnavailable as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Fundamentals request failed: {type(exc).__name__}")

@app.get("/api/v1/market/{ticker}/analysis")
async def market_analysis(ticker: str, market: str = Query(default="US", pattern="^US$"), horizon: str = Query(default="swing", pattern="^(intraday|swing)$")):
    try:
        data = await fetch_bars(ticker, market, horizon)
        return analyse_bars(data, horizon)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))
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
async def research(request: ResearchRequest, user: User | None = Depends(optional_current_user), db = Depends(get_optional_db)):
    try:
        reserve_ai_call()
        analysis = await run_market_research(request.ticker.upper(), request.market, request.horizon, request.question, request.depth)
        if user is not None and db is not None:
            save_research_run(db, user, ticker=request.ticker.upper(), market=request.market,
                              horizon=request.horizon, question=request.question,
                              depth=request.depth, analysis=analysis)
        return ResearchResponse(ticker=request.ticker.upper(), market=request.market, horizon=request.horizon, analysis=analysis)
    except AIBudgetExceeded as exc:
        raise HTTPException(status_code=429, detail=str(exc))
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Research run failed: {type(exc).__name__}")
