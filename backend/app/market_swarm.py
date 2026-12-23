from agents import Agent, Runner
from backend.app.config import settings

MODEL = settings.openai_model

def specialist(name: str, remit: str) -> Agent:
    return Agent(name=name, model=MODEL, instructions=(f"You are AlphaMind's {name}. {remit} Use only evidence provided in the task. Do not invent facts, prices, filings, news, social posts, or citations. State missing data. This is research, not personalised investment advice. Return concise findings, uncertainty, timestamps if supplied, and source identifiers if supplied."))

news_agent = specialist("News Intelligence Analyst", "Extract company events, catalysts, materiality, freshness and potential ambiguity from supplied news.")
social_agent = specialist("Social Sentiment Analyst", "Assess supplied social discussion, bot/manipulation caveats, representativeness and sentiment dispersion.")
fundamental_agent = specialist("Fundamental Analyst", "Interpret supplied financial statements, earnings, guidance, leverage and valuation context.")
technical_agent = specialist("Technical Analyst", "Interpret supplied OHLCV, trend, momentum, volume and volatility features; do not fabricate indicators.")
macro_agent = specialist("Macro Analyst", "Assess supplied rates, inflation, FX, commodities and macro regime context.")
quant_agent = specialist("Quantitative Research Analyst", "Assess supplied features, horizons, baseline comparisons, calibration and statistical limitations.")
risk_agent = specialist("Risk Analyst", "Identify liquidity, volatility, event, concentration, data-quality and model risks; flag insufficient evidence.")
signal_agent = specialist("Signal Synthesis Analyst", "Synthesize specialist findings into a research-only bullish, bearish or neutral assessment. Separate direction, horizon, evidence, confidence in evidence quality and uncertainty.")

market_coordinator = Agent(name="AlphaMind Market Research Coordinator", model=MODEL, instructions=("Coordinate the market research specialists. Invoke relevant specialists using supplied context. Never claim live data access unless data is explicitly supplied. Return a structured narrative with: ticker, market, horizon, evidence by source, bullish factors, bearish factors, missing information, risk flags, neutral/bullish/bearish research stance, and reasons. Do not produce personalised recommendations, target prices, or guarantees. Label all output research-only."), tools=[news_agent.as_tool(tool_name="analyse_news", tool_description="Analyse supplied news context"), social_agent.as_tool(tool_name="analyse_social", tool_description="Analyse supplied social context"), fundamental_agent.as_tool(tool_name="analyse_fundamentals", tool_description="Analyse supplied financial data"), technical_agent.as_tool(tool_name="analyse_technicals", tool_description="Analyse supplied price/volume features"), macro_agent.as_tool(tool_name="analyse_macro", tool_description="Analyse supplied macro context"), quant_agent.as_tool(tool_name="analyse_quant", tool_description="Assess supplied quantitative features"), risk_agent.as_tool(tool_name="assess_risk", tool_description="Identify risks and data limitations"), signal_agent.as_tool(tool_name="synthesise_research", tool_description="Synthesize research-only assessment")])

async def run_market_research(ticker: str, market: str, horizon: str, question: str) -> str:
    if not settings.openai_api_key:
        raise RuntimeError("OPENAI_API_KEY is not configured")
    prompt = f"Ticker: {ticker}\nMarket: {market}\nHorizon: {horizon}\nUser research question: {question}\nNo external market data has been attached. Explicitly state this limitation. Do not infer current conditions from memory."
    result = await Runner.run(market_coordinator, prompt)
    return result.final_output
