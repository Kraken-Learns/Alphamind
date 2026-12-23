from statistics import mean

def _sma(values: list[float], period: int) -> float:
    return mean(values[-period:])

def _rsi(values: list[float], period: int = 14) -> float:
    changes = [values[i] - values[i - 1] for i in range(1, len(values))]
    recent = changes[-period:]
    gains = [max(change, 0.0) for change in recent]
    losses = [max(-change, 0.0) for change in recent]
    avg_gain, avg_loss = mean(gains), mean(losses)
    if avg_loss == 0:
        return 100.0 if avg_gain > 0 else 50.0
    return 100 - (100 / (1 + avg_gain / avg_loss))

def analyse_bars(market_data: dict, horizon: str) -> dict:
    bars = market_data["bars"]
    closes = [bar["close"] for bar in bars]
    sma20 = _sma(closes, 20)
    sma50 = _sma(closes, 50) if len(closes) >= 50 else None
    rsi14 = _rsi(closes)
    latest = closes[-1]
    previous = closes[-2]
    momentum_pct = ((latest / previous) - 1) * 100 if previous else 0.0

    # Transparent heuristic, not a trained or calibrated predictive model.
    components = []
    if latest > sma20:
        components.append(1)
    elif latest < sma20:
        components.append(-1)
    if sma50 is not None:
        components.append(1 if sma20 > sma50 else -1 if sma20 < sma50 else 0)
    if 50 < rsi14 < 70:
        components.append(1)
    elif 30 < rsi14 < 50:
        components.append(-1)
    elif rsi14 >= 70:
        components.append(-1)
    elif rsi14 <= 30:
        components.append(1)
    if momentum_pct > 0:
        components.append(1)
    elif momentum_pct < 0:
        components.append(-1)

    score = round(50 + (sum(components) / max(len(components), 1)) * 25, 1)
    direction = "bullish" if score >= 60 else "bearish" if score <= 40 else "neutral"
    return {
        "ticker": market_data["ticker"],
        "market": market_data["market"],
        "horizon": horizon,
        "direction": direction,
        "score": score,
        "score_type": "heuristic_alignment_not_probability",
        "indicators": {
            "last_close": round(latest, 4),
            "sma20": round(sma20, 4),
            "sma50": round(sma50, 4) if sma50 is not None else None,
            "rsi14": round(rsi14, 2),
            "latest_bar_momentum_pct": round(momentum_pct, 4),
        },
        "evidence": [
            {"factor": "price_vs_sma20", "value": "above" if latest > sma20 else "below" if latest < sma20 else "equal"},
            {"factor": "sma20_vs_sma50", "value": ("above" if sma20 > sma50 else "below" if sma20 < sma50 else "equal") if sma50 is not None else "insufficient_history"},
            {"factor": "rsi14", "value": round(rsi14, 2)},
            {"factor": "latest_bar_momentum_pct", "value": round(momentum_pct, 4)},
        ],
        "data": {
            "provider": market_data["provider"],
            "interval": market_data["interval"],
            "retrieved_at": market_data["retrieved_at"],
            "latest_bar_at": market_data["latest_bar_at"],
            "bars_count": len(bars),
        },
        "limitations": [
            "This is a transparent technical heuristic, not a trained predictive model.",
            "The score is not a probability of profit or price direction.",
            "No news, fundamentals, transaction costs, liquidity or event risk are included.",
            "Provider timestamps and exchange entitlements should be checked before commercial use.",
        ],
        "status": "research_only",
    }
