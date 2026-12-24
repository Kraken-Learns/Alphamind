import asyncio
import json
from agents import Agent, Runner
from backend.app.config import settings
from backend.app.market_data import fetch_bars
from backend.app.indicators import analyse_bars
from backend.app.fundamentals import fetch_fundamentals, FundamentalsUnavailable

MODEL = settings.openai_model

def specialist(name: str, remit: str) -> Agent:
    return Agent(name=name, model=MODEL, instructions=(f"You are AlphaMind's {name}. {remit} Use only evidence provided. Do not invent facts, prices, filings, news, social posts or citations. State missing data. Research only; concise findings and uncertainty."))

news_agent = specialist("News Intelligence Analyst", "Extract catalysts from supplied news; abstain when no feed is attached.")
social_agent = specialist("Social Sentiment Analyst", "Assess supplied social discussion and manipulation caveats; abstain without a feed.")
fundamental_agent = specialist("Fundamental Analyst", "Interpret supplied statements and valuation; abstain without fundamentals.")
technical_agent = specialist("Technical Analyst", "Interpret supplied OHLCV and indicators.")
macro_agent = specialist("Macro Analyst", "Assess supplied macro evidence; abstain without a feed.")
quant_agent = specialist("Quantitative Research Analyst", "Assess features, baselines and statistical limitations. Never call heuristics probabilities.")
risk_agent = specialist("Risk Analyst", "Identify volatility, liquidity, event, data-quality and model risks.")
signal_agent = specialist("Signal Synthesis Analyst", "Synthesize findings into bullish, bearish or neutral research. Separate evidence quality and uncertainty; no personalised advice.")

market_coordinator = Agent(
    name="AlphaMind Market Research Coordinator", model=MODEL,
    instructions=("Quality-check the evidence and return concise research: ticker, market, horizon, data timestamp, bullish factors, bearish factors, neutral/bullish/bearish stance, uncertainty, risk flags and missing information. Distinguish observed facts from interpretation. Explicitly abstain on missing news, social, fundamentals and macro. No target prices, guarantees or personalised recommendations. The technical score is a heuristic, never a probability. Research only."),
)

async def run_market_research(ticker: str, market: str, horizon: str, question: str, depth: str = "lean") -> str:
    if not settings.openai_api_key:
        raise RuntimeError("OPENAI_API_KEY is not configured")
    try:
        market_data = await fetch_bars(ticker, market, horizon)
    except Exception as exc:
        raise RuntimeError(f"Cannot run evidence-based research without market data: {exc}") from exc
    technical_analysis = analyse_bars(market_data, horizon)
    try:
        fundamentals = await fetch_fundamentals(ticker)
    except (FundamentalsUnavailable, ValueError):
        fundamentals = None
    available_domains = ["OHLCV technical analysis"]
    if fundamentals is not None:
        available_domains.append("company fundamentals")
    unavailable_domains = ["news", "social sentiment", "macro"]
    if fundamentals is None:
        unavailable_domains.append("company fundamentals")
    evidence = {
        "ticker": ticker, "market": market, "horizon": horizon, "question": question,
        "market_data": market_data, "technical_analysis": technical_analysis,
        "fundamentals": fundamentals,
        "available_domains": available_domains,
        "unavailable_domains": unavailable_domains,
        "instruction": "Use only supplied evidence. Do not infer unavailable domains. Indicator alignment is a heuristic, not a probability.",
    }
    if depth == "lean":
        return (await Runner.run(market_coordinator, json.dumps(evidence))).final_output

    # Explicit deep mode preserves the full specialist swarm; it is not the default.
    agents = [
        ("news", news_agent), ("social", social_agent), ("fundamentals", fundamental_agent),
        ("technicals", technical_agent), ("macro", macro_agent), ("quantitative", quant_agent),
        ("risk", risk_agent),
    ]
    context = json.dumps(evidence)
    results = await asyncio.gather(*(Runner.run(agent, context) for _, agent in agents))
    findings = {name: result.final_output for (name, _), result in zip(agents, results)}
    synthesis = await Runner.run(signal_agent, json.dumps({"evidence": evidence, "specialist_findings": findings}))
    final = await Runner.run(market_coordinator, json.dumps({"evidence": evidence, "specialist_findings": findings, "signal_synthesis": synthesis.final_output}))
    return final.final_output
