from datetime import datetime, timezone

def demo_signals():
    # Deliberately synthetic sample records; never represent these as live market data.
    now = datetime.now(timezone.utc).isoformat()
    return [
        {"ticker": "AAPL", "company": "Apple", "market": "US", "direction": "bullish", "score": 71, "horizon": "swing", "status": "DEMO", "as_of": now, "summary": "Synthetic example: positive momentum and mixed sentiment."},
        {"ticker": "MSFT", "company": "Microsoft", "market": "US", "direction": "neutral", "score": 53, "horizon": "swing", "status": "DEMO", "as_of": now, "summary": "Synthetic example: mixed evidence; no directional conclusion."},
        {"ticker": "AZN.L", "company": "AstraZeneca", "market": "UK", "direction": "bearish", "score": 32, "horizon": "intraday", "status": "DEMO", "as_of": now, "summary": "Synthetic example: negative short-term momentum; verify source data."},
    ]
