import asyncio
import json
from agents import Agent, Runner
from backend.app.config import settings
from backend.app.market_data import fetch_bars
from backend.app.indicators import analyse_bars

MODEL = settings.openai_model

def specialist(name: str, remit: str) -> Agent:
    return Agent(name=name, model=MODEL, instructions=(f"You are AlphaMind's {name}. {remit} Use only evidence provided in the task. Do not invent facts, prices, filings, news, social posts, or citations. State missing data. This is research, not personalised investment advice. Return concise findings, uncertainty, timestamps if supplied, and source identifiers if supplied."))

news_agent = specialist("News Intelligence Analyst", "Extract company events, catalysts, materiality, freshness and potential ambiguity from supplied news. If no news feed is attached, explicitly abstain.")
social_agent = specialist("Social Sentiment Analyst", "Assess supplied social discussion, bot/manipulation caveats, representativeness and sentiment dispersion. If no social feed is attached, explicitly abstain.")
fundamental_agent = specialist("Fundamental Analyst", "Interpret supplied financial statements, earnings, guidance, leverage and valuation context. If no filings/fundamental data is attached, explicitly abstain.")
technical_agent = specialist("Technical Analyst", "Interpret supplied OHLCV, trend, momentum, volume and volatility features; do not fabricate indicators.")
macro_agent = specialist("Macro Analyst", "Assess supplied rates, inflation, FX, commodities and macro regime context. If no macro feed is attached, explicitly abstain.")
quant_agent = specialist("Quantitative Research Analyst", "Assess supplied features, baseline comparisons, calibration and statistical limitations. Do not call heuristic scores probabilities.")
risk_agent = specialist("Risk Analyst", "Identify liquidity, volatility, event, concentration, data-quality and model risks; flag insufficient evidence.")
signal_agent = specialist("Signal Synthesis Analyst", "Synthesize the supplied specialist findings into a research-only bullish, bearish or neutral assessment. Separate direction, horizon, evidence quality and uncertainty. Never invent evidence or make personalised recommendations.")

market_coordinator = Agent(
    name="AlphaMind Market Research Coordinator",
    model=MODEL,
    instructions=("You are the final quality-control coordinator. Review the supplied raw provider evidence and all eight specialist findings. Reconcile disagreements, distinguish observed facts from interpretation, call out missing news/social/fundamental/macro feeds, and produce: ticker, market, horizon, provider/timestamps, evidence by specialist, bullish factors, bearish factors, neutral/bullish/bearish research stance, uncertainty, risk flags and missing information. No target prices, guarantees or personalised recommendations. Label research-only."),
)

async def run_market_research(ticker: str, market: str, horizon: str, question: str) -> str:
    if not settings.openai_api_key:
        raise RuntimeError("OPENAI_API_KEY is not configured")
    try:
        market_data = await fetch_bars(ticker, market, horizon)
    except Exception as exc:
        raise RuntimeError(f"Cannot run evidence-based research without market data: {exc}") from exc
    technical_analysis = analyse_bars(market_data, horizon)
    evidence_package = {
        "ticker": ticker,
        "market": market,
        "horizon": horizon,
        "question": question,
        "market_data": market_data,
        "technical_analysis": technical_analysis,
        "available_domains": ["OHLCV technical analysis"],
        "unavailable_domains": ["news", "social sentiment", "company fundamentals", "macro"],
        "instruction": "Do not infer unavailable domains. Treat the indicator alignment score as a heuristic, never as a probability.",
    }
    context = json.dumps(evidence_package)
    agents = [
        ("news", news_agent),
        ("social", social_agent),
        ("fundamentals", fundamental_agent),
        ("technicals", technical_agent),
        ("macro", macro_agent),
        ("quantitative", quant_agent),
        ("risk", risk_agent),
    ]
    # Independent domain analysts run concurrently; synthesis is deliberately downstream.
    results = await asyncio.gather(*(Runner.run(agent, context) for _, agent in agents))
    specialist_findings = {name: result.final_output for (name, _), result in zip(agents, results)}
    synthesis_input = json.dumps({
        "evidence": evidence_package,
        "specialist_findings": specialist_findings,
    })
    signal_result = await Runner.run(signal_agent, synthesis_input)
    final_input = json.dumps({
        "evidence": evidence_package,
        "specialist_findings": specialist_findings,
        "signal_synthesis": signal_result.final_output,
    })
    final_result = await Runner.run(market_coordinator, final_input)
    return final_result.final_output
