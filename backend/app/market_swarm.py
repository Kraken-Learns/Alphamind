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
signal_agent = specialist("Signal Synthesis Analyst", "Synthesize specialist findings into a research-only bullish, bearish or neutral assessment. Separate direction, horizon, evidence, confidence in evidence quality and uncertainty.")

market_coordinator = Agent(
    name="AlphaMind Market Research Coordinator",
    model=MODEL,
    instructions=("Coordinate all eight market specialists using the supplied data package. Invoke the relevant specialists. Never claim live data access unless data is explicitly supplied. Explicitly report which specialist domains abstained due to missing feeds. Return: ticker, market, horizon, source and timestamps, technical evidence, bullish factors, bearish factors, missing information, risk flags, neutral/bullish/bearish research stance and reasons. Do not produce personalised recommendations, target prices, or guarantees. Label all output research-only."),
    tools=[
        news_agent.as_tool(tool_name="analyse_news", tool_description="Analyse supplied news context"),
        social_agent.as_tool(tool_name="analyse_social", tool_description="Analyse supplied social context"),
        fundamental_agent.as_tool(tool_name="analyse_fundamentals", tool_description="Analyse supplied financial data"),
        technical_agent.as_tool(tool_name="analyse_technicals", tool_description="Analyse supplied price/volume features"),
        macro_agent.as_tool(tool_name="analyse_macro", tool_description="Analyse supplied macro context"),
        quant_agent.as_tool(tool_name="analyse_quant", tool_description="Assess supplied quantitative features"),
        risk_agent.as_tool(tool_name="assess_risk", tool_description="Identify risks and data limitations"),
        signal_agent.as_tool(tool_name="synthesise_research", tool_description="Synthesize research-only assessment"),
    ],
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
        "market_data": {key: value for key, value in market_data.items() if key != "bars"},
        "technical_analysis": technical_analysis,
        "available_domains": ["OHLCV technical analysis"],
        "unavailable_domains": ["news", "social sentiment", "company fundamentals", "macro"],
        "instruction": "Do not infer unavailable domains. Treat the indicator alignment score as a heuristic, never as a probability.",
    }
    result = await Runner.run(market_coordinator, json.dumps(evidence_package))
    return result.final_output
