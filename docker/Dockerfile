# ─────────────────────────────────────────────────────────────────────────────
# BCA Project - Auto-Scaling Inference Engine
# Multi-stage Dockerfile: installs deps, then BAKES model into image.
#
# WHY bake the model?
#   Old approach: model downloads at container startup → pods take 3–5 min to
#   become ready → K8s marks them as failed → the "0/1" problem.
#   New approach: model is in the image → pods are ready in ~15 seconds.
# ─────────────────────────────────────────────────────────────────────────────

FROM python:3.11-slim AS base

WORKDIR /app

# System deps - only what we actually need
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    && rm -rf /var/lib/apt/lists/*

# ── Stage 1: Install Python dependencies ─────────────────────────────────────
# Copy requirements first so Docker caches this layer separately.
# Reinstalling deps only happens when requirements.txt changes.
COPY app/requirements.txt ./requirements.txt

RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir \
        fastapi==0.111.0 \
        "uvicorn[standard]==0.29.0" \
        "pydantic==1.10.17" && \
    pip install --no-cache-dir "numpy<2" && \
    pip install --no-cache-dir \
        torch==2.2.2 \
        --extra-index-url https://download.pytorch.org/whl/cpu && \
    pip install --no-cache-dir \
        transformers==4.40.2

# ── Stage 2: Pre-download and cache the model ─────────────────────────────────
# This runs ONCE during `docker build`, not at container startup.
# The model files (~260MB) are stored at /app/model_cache/ inside the image.
ENV TRANSFORMERS_CACHE=/app/model_cache
ENV HF_HOME=/app/model_cache

RUN python -c "\
from transformers import pipeline; \
print('Downloading model...'); \
pipe = pipeline('sentiment-analysis', \
    model='distilbert-base-uncased-finetuned-sst-2-english'); \
result = pipe(['Build test: model works!']); \
print(f'Model verified: {result}'); \
print('Model baked into image successfully.')"

# ── Stage 3: Copy application code ───────────────────────────────────────────
COPY app/ ./app/

# Non-root user for security best practice
RUN useradd -m -u 1000 appuser && chown -R appuser:appuser /app
USER appuser

# Expose the port
EXPOSE 8000

# Health check so Docker itself knows if the container is healthy
HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=3 \
    CMD curl -f http://localhost:8000/health || exit 1

# Start with:
#   --workers 1         → single worker (HPA scales pods, not workers)
#   --timeout-keep-alive → prevent connection drops under load
CMD ["uvicorn", "app.main:app", \
     "--host", "0.0.0.0", \
     "--port", "8000", \
     "--workers", "1", \
     "--timeout-keep-alive", "30", \
     "--access-log"]
