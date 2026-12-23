from statistics import mean

def run_sma_backtest(bars: list[dict], cost_bps: float = 5.0) -> dict:
    """One-bar-lagged long/flat SMA20/50 backtest; never uses the next bar to form a position."""
    if not 0 <= cost_bps <= 100:
        raise ValueError("cost_bps must be between 0 and 100")
    closes = [float(bar["close"]) for bar in bars]
    if len(closes) < 52:
        raise ValueError("At least 52 valid bars are required for this backtest.")
    cost = cost_bps / 10_000
    strategy_returns = []
    benchmark_returns = []
    previous_position = 0
    for i in range(49, len(closes) - 1):
        sma20 = mean(closes[i - 19:i + 1])
        sma50 = mean(closes[i - 49:i + 1])
        position = 1 if sma20 > sma50 else 0
        next_return = closes[i + 1] / closes[i] - 1 if closes[i] else 0
        turnover = abs(position - previous_position)
        strategy_returns.append(position * next_return - turnover * cost)
        benchmark_returns.append(next_return)
        previous_position = position

    def metrics(returns: list[float]) -> dict:
        equity = 1.0
        peak = 1.0
        max_drawdown = 0.0
        for value in returns:
            equity *= 1 + value
            peak = max(peak, equity)
            if peak:
                max_drawdown = max(max_drawdown, (peak - equity) / peak)
        return {
            "total_return_pct": round((equity - 1) * 100, 3),
            "max_drawdown_pct": round(max_drawdown * 100, 3),
            "positive_periods_pct": round(sum(x > 0 for x in returns) / len(returns) * 100, 2) if returns else 0,
        }

    return {
        "method": "SMA20>SMA50 long/flat; position established at close and applied to next bar",
        "cost_bps_per_position_change": cost_bps,
        "observations": len(strategy_returns),
        "strategy": metrics(strategy_returns),
        "buy_and_hold_benchmark": metrics(benchmark_returns),
        "exposure_pct": round(sum(1 for i in range(49, len(closes) - 1) if mean(closes[i - 19:i + 1]) > mean(closes[i - 49:i + 1])) / len(strategy_returns) * 100, 2),
        "limitations": [
            "Historical simulation only; not a prediction or evidence of future returns.",
            "Uses close-to-close bars and a simplified one-bar execution assumption.",
            "Does not model spreads, slippage, market impact, taxes, financing, corporate actions or survivorship bias.",
            "Small samples and provider data quality can materially distort results; use out-of-sample walk-forward validation.",
        ],
    }
