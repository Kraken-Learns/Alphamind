"""Stateless, deterministic portfolio concentration analytics.

Inputs are user-supplied market values. This module does not fetch prices,
persist holdings, connect to brokers, or make investment recommendations.
"""
from __future__ import annotations

import math
import re
from collections import defaultdict

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict, Field, field_validator

router = APIRouter(prefix="/api/v1/portfolio", tags=["portfolio-risk"])
_TICKER = re.compile(r"^[A-Za-z0-9][A-Za-z0-9.\-^]{0,19}$")


class PortfolioPosition(BaseModel):
    model_config = ConfigDict(extra="forbid")

    ticker: str = Field(min_length=1, max_length=20)
    market_value: float = Field(gt=0, allow_inf_nan=False)
    currency: str = Field(default="USD", pattern="^(USD|GBP|EUR)$")
    sector: str | None = Field(default=None, max_length=80)
    asset_type: str = Field(default="equity", pattern="^(equity|etf|fund|bond|cash|other)$")

    @field_validator("ticker")
    @classmethod
    def validate_ticker(cls, value: str) -> str:
        value = value.strip().upper()
        if not _TICKER.fullmatch(value):
            raise ValueError("Ticker contains unsupported characters.")
        return value

    @field_validator("sector")
    @classmethod
    def normalise_sector(cls, value: str | None) -> str | None:
        return value.strip() or None if value is not None else None


class PortfolioRiskRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    positions: list[PortfolioPosition] = Field(min_length=1, max_length=100)


def calculate_portfolio_risk(positions: list[PortfolioPosition]) -> dict:
    """Calculate weights and concentration from one consistent valuation snapshot."""
    if not positions:
        raise ValueError("At least one position is required.")

    tickers = [position.ticker for position in positions]
    if len(tickers) != len(set(tickers)):
        raise ValueError("Each ticker must appear only once; combine duplicate lots first.")

    currencies = {position.currency for position in positions}
    if len(currencies) != 1:
        raise ValueError("All positions must use the same currency; FX conversion is not available.")

    total = sum(position.market_value for position in positions)
    if not math.isfinite(total) or total <= 0:
        raise ValueError("Total portfolio value must be finite and positive.")

    weighted = []
    for position in positions:
        weight = position.market_value / total
        weighted.append({
            "ticker": position.ticker,
            "market_value": round(position.market_value, 2),
            "currency": position.currency,
            "sector": position.sector or "Unclassified",
            "asset_type": position.asset_type,
            "weight_pct": round(weight * 100, 2),
        })

    # Use unrounded source values for every calculation; rounding is presentation only.
    weights = [position.market_value / total for position in positions]
    hhi = sum(weight * weight for weight in weights)
    sector_values: dict[str, float] = defaultdict(float)
    currency_values: dict[str, float] = defaultdict(float)
    asset_values: dict[str, float] = defaultdict(float)
    for position, item in zip(positions, weighted):
        sector_values[item["sector"]] += position.market_value
        currency_values[item["currency"]] += position.market_value
        asset_values[item["asset_type"]] += position.market_value

    def exposure(values: dict[str, float]) -> list[dict]:
        return [
            {"name": name, "market_value": round(value, 2), "weight_pct": round(value / total * 100, 2)}
            for name, value in sorted(values.items(), key=lambda pair: (-pair[1], pair[0]))
        ]

    largest = sorted(weighted, key=lambda item: (-next(p.market_value for p in positions if p.ticker == item["ticker"]), item["ticker"]))
    largest_weight = max(weights)
    largest_sector = max(sector_values.values()) / total
    warnings = []
    if largest_weight >= 0.25:
        warnings.append({
            "code": "SINGLE_POSITION_CONCENTRATION",
            "severity": "high" if largest_weight >= 0.40 else "medium",
            "message": "A single position represents at least 25% of the supplied portfolio value.",
        })
    if largest_sector >= 0.40:
        warnings.append({
            "code": "SECTOR_CONCENTRATION",
            "severity": "high" if largest_sector >= 0.60 else "medium",
            "message": "One sector represents at least 40% of the supplied portfolio value.",
        })

    return {
        "status": "calculated",
        "valuation_basis": "user_supplied_market_values",
        "total_market_value": round(total, 2),
        "position_count": len(weighted),
        "positions": largest,
        "concentration": {
            "hhi": round(hhi, 4),
            "effective_number_of_positions": round(1 / hhi, 2),
            "largest_position_weight_pct": round(largest_weight * 100, 2),
            "top_five_weight_pct": round(sum(position.market_value for position in sorted(positions, key=lambda p: (-p.market_value, p.ticker))[:5]) / total * 100, 2),
            "sectors": exposure(sector_values),
            "currencies": exposure(currency_values),
            "asset_types": exposure(asset_values),
        },
        "warnings": warnings,
        "limitations": [
            "Uses only the market values and classifications supplied in this request; no prices are fetched or refreshed.",
            "All positions must use one currency; mixed-currency portfolios are rejected until sourced FX conversion is implemented.",
            "Does not calculate volatility, drawdown, liquidity, covariance, factor exposure, taxes or transaction costs.",
            "Concentration metrics describe this snapshot and are not a forecast or personalised investment recommendation.",
            "This endpoint is stateless; submitted holdings are not persisted by this calculation.",
        ],
    }


@router.post("/risk-snapshot")
def portfolio_risk_snapshot(request: PortfolioRiskRequest):
    try:
        return calculate_portfolio_risk(request.positions)
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc))
