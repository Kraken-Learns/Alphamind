from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from backend.app.demo import demo_signals
from backend.app.schemas import ResearchRequest, ResearchResponse
from backend.app.market_swarm import run_market_research

app = FastAPI(title="AlphaMind API", version="0.1.0", description="Market intelligence research API. Demo signals are synthetic.")
app.add_middleware(CORSMiddleware, allow_origins=["http://localhost:5000", "http://localhost:8000"], allow_credentials=False, allow_methods=["GET", "POST"], allow_headers=["Content-Type", "Authorization"])

@app.get("/health")
def health():
    return {"status": "ok", "service": "alphamind-api"}

@app.get("/api/v1/signals")
def signals():
    return {"mode": "demo", "signals": demo_signals()}

@app.post("/api/v1/research", response_model=ResearchResponse)
async def research(request: ResearchRequest):
    try:
        analysis = await run_market_research(request.ticker.upper(), request.market, request.horizon, request.question)
        return ResearchResponse(ticker=request.ticker.upper(), market=request.market, horizon=request.horizon, analysis=analysis)
    except RuntimeError as exc:
        raise HTTPException(status_code=503, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Research run failed: {type(exc).__name__}")
