from typing import Literal
from pydantic import BaseModel, Field

Market = Literal["US", "UK"]
Horizon = Literal["intraday", "swing"]

class ResearchRequest(BaseModel):
    ticker: str = Field(min_length=1, max_length=15, pattern=r"^[A-Za-z0-9.\-]+$")
    market: Market
    horizon: Horizon
    question: str = Field(default="Summarise relevant market drivers", max_length=1000)

class ResearchResponse(BaseModel):
    ticker: str
    market: Market
    horizon: Horizon
    status: Literal["research_only"] = "research_only"
    disclaimer: str = "AI-generated research, not investment advice or a validated prediction."
    analysis: str

class EngineeringReviewRequest(BaseModel):
    area: str = Field(min_length=1, max_length=120)
    context: str = Field(min_length=20, max_length=6000)

class EngineeringReviewResponse(BaseModel):
    status: Literal["proposal_only"] = "proposal_only"
    area: str
    proposal: str
    disclaimer: str = "This is an AI-generated engineering proposal, not an executed change or release approval."
