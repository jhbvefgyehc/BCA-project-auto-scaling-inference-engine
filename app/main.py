"""
BCA Project - Auto-Scaling Inference Engine
FastAPI application with health probes, Prometheus metrics, and real-time stats.
"""

import time
import threading
import os
from collections import deque
from datetime import datetime
from fastapi import FastAPI, HTTPException, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from app.schemas import PredictRequest, PredictResponse, HealthResponse, StatsResponse
from app.model import ModelManager

# ── App Setup ──────────────────────────────────────────────────────────────────
app = FastAPI(
    title="BCA Project - Auto-Scaling Inference Engine",
    description="Sentiment analysis API with auto-scaling on Kubernetes",
    version="2.0.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Global State (thread-safe) ─────────────────────────────────────────────────
model_manager = ModelManager()

class RequestTracker:
    """Thread-safe request statistics tracker."""
    def __init__(self, window: int = 300):  # 5-minute sliding window
        self._lock = threading.Lock()
        self._window = window
        self._times: deque = deque()          # timestamps of requests
        self._latencies: deque = deque()       # (timestamp, latency_ms)
        self._errors: deque = deque()          # timestamps of errors
        self._total = 0
        self._total_errors = 0
        self._start_time = time.time()

    def _cleanup(self, now: float):
        cutoff = now - self._window
        while self._times and self._times[0] < cutoff:
            self._times.popleft()
        while self._latencies and self._latencies[0][0] < cutoff:
            self._latencies.popleft()
        while self._errors and self._errors[0] < cutoff:
            self._errors.popleft()

    def record_request(self, latency_ms: float, is_error: bool = False):
        now = time.time()
        with self._lock:
            self._cleanup(now)
            self._times.append(now)
            self._latencies.append((now, latency_ms))
            self._total += 1
            if is_error:
                self._errors.append(now)
                self._total_errors += 1

    def get_stats(self):
        now = time.time()
        with self._lock:
            self._cleanup(now)
            count_5m = len(self._times)
            rps = count_5m / min(self._window, now - self._start_time + 1)
            latencies = [l for _, l in self._latencies]
            avg_latency = sum(latencies) / len(latencies) if latencies else 0
            max_latency = max(latencies) if latencies else 0
            errors_5m = len(self._errors)
            return {
                "total_requests": self._total,
                "total_errors": self._total_errors,
                "requests_last_5m": count_5m,
                "requests_per_second": round(rps, 2),
                "avg_latency_ms": round(avg_latency, 1),
                "max_latency_ms": round(max_latency, 1),
                "errors_last_5m": errors_5m,
                "uptime_seconds": round(now - self._start_time, 0),
            }

tracker = RequestTracker()

# ── Startup ────────────────────────────────────────────────────────────────────
@app.on_event("startup")
async def startup_event():
    """Load model in background so the container starts instantly."""
    thread = threading.Thread(target=model_manager.load, daemon=True)
    thread.start()


# ── Routes ─────────────────────────────────────────────────────────────────────

@app.get("/", tags=["Info"])
def root():
    return {
        "project": "BCA Project - Auto-Scaling Inference Engine",
        "version": "2.0.0",
        "status": "ready" if model_manager.is_ready() else "loading",
        "docs": "/docs",
    }


@app.get("/health", response_model=HealthResponse, tags=["Health"])
def health():
    """
    Kubernetes readiness & liveness probe endpoint.
    Returns 200 only when model is fully loaded and ready.
    Returns 503 while model is loading — this prevents K8s from sending
    traffic to a pod that isn't ready yet (fixes the 0/1 pod issue).
    """
    if model_manager.is_ready():
        return HealthResponse(
            status="ready",
            model=model_manager.model_name,
            message="Model loaded and ready for inference",
        )
    elif model_manager.has_error():
        raise HTTPException(status_code=500, detail=f"Model failed to load: {model_manager.get_error()}")
    else:
        return Response(
            content='{"status":"loading","message":"Model is loading, please wait"}',
            status_code=503,
            media_type="application/json",
        )


@app.post("/predict", response_model=PredictResponse, tags=["Inference"])
def predict(request: PredictRequest):
    """Run sentiment analysis on the input text."""
    if not model_manager.is_ready():
        raise HTTPException(
            status_code=503,
            detail="Model is still loading. Please retry in a few seconds.",
        )

    start = time.perf_counter()
    is_error = False
    try:
        results = model_manager.predict(request.texts)
        latency_ms = (time.perf_counter() - start) * 1000
        return PredictResponse(
            results=results,
            model=model_manager.model_name,
            latency_ms=round(latency_ms, 2),
            timestamp=datetime.utcnow().isoformat() + "Z",
        )
    except Exception as e:
        is_error = True
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        latency_ms = (time.perf_counter() - start) * 1000
        tracker.record_request(latency_ms, is_error)


@app.get("/stats", response_model=StatsResponse, tags=["Monitoring"])
def stats():
    """Real-time statistics for the dashboard."""
    s = tracker.get_stats()
    return StatsResponse(
        **s,
        model_status="ready" if model_manager.is_ready() else "loading",
        pod_name=os.getenv("HOSTNAME", "local"),
    )


@app.get("/metrics", tags=["Monitoring"])
def metrics():
    """Prometheus-compatible metrics endpoint."""
    s = tracker.get_stats()
    ready = 1 if model_manager.is_ready() else 0
    lines = [
        "# HELP inference_requests_total Total number of inference requests",
        "# TYPE inference_requests_total counter",
        f"inference_requests_total {s['total_requests']}",
        "",
        "# HELP inference_errors_total Total number of failed requests",
        "# TYPE inference_errors_total counter",
        f"inference_errors_total {s['total_errors']}",
        "",
        "# HELP inference_latency_ms_avg Average inference latency in milliseconds",
        "# TYPE inference_latency_ms_avg gauge",
        f"inference_latency_ms_avg {s['avg_latency_ms']}",
        "",
        "# HELP inference_requests_per_second Current requests per second",
        "# TYPE inference_requests_per_second gauge",
        f"inference_requests_per_second {s['requests_per_second']}",
        "",
        "# HELP model_ready Whether the ML model is loaded and ready",
        "# TYPE model_ready gauge",
        f"model_ready {ready}",
        "",
        "# HELP uptime_seconds Application uptime in seconds",
        "# TYPE uptime_seconds gauge",
        f"uptime_seconds {s['uptime_seconds']}",
        "",
    ]
    return Response(content="\n".join(lines), media_type="text/plain; charset=utf-8")
