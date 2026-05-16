"""Pydantic request/response models."""

from typing import List, Dict, Any, Optional
from pydantic import BaseModel, Field, validator


class PredictRequest(BaseModel):
    texts: List[str] = Field(
        ...,
        min_items=1,
        max_items=32,
        description="List of texts to analyze (1–32 items)",
        example=["I love this project!", "This is frustrating."],
    )

    @validator("texts", each_item=True)
    def text_not_empty(cls, v):
        if not v.strip():
            raise ValueError("Text cannot be empty")
        return v.strip()


class PredictionResult(BaseModel):
    label: str
    score: float
    confidence_pct: float


class PredictResponse(BaseModel):
    results: List[Dict[str, Any]]
    model: str
    latency_ms: float
    timestamp: str


class HealthResponse(BaseModel):
    status: str
    model: str
    message: str


class StatsResponse(BaseModel):
    total_requests: int
    total_errors: int
    requests_last_5m: int
    requests_per_second: float
    avg_latency_ms: float
    max_latency_ms: float
    errors_last_5m: int
    uptime_seconds: float
    model_status: str
    pod_name: str
