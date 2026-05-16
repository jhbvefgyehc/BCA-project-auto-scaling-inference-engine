"""
Model manager with background loading and thread-safe state.
The model loads ONCE and is reused for all requests.
"""

import threading
import logging
from typing import List, Dict, Any, Optional

logger = logging.getLogger(__name__)

MODEL_NAME = "distilbert-base-uncased-finetuned-sst-2-english"


class ModelManager:
    """
    Thread-safe singleton model manager.

    The model loads in a background thread so the container starts instantly.
    The /health endpoint returns 503 until is_ready() is True — this is what
    fixes the "pod showing 0/1" problem from the previous sprint.
    """

    def __init__(self):
        self.model_name = MODEL_NAME
        self._pipeline = None
        self._ready = threading.Event()
        self._error: Optional[str] = None
        self._lock = threading.Lock()

    def load(self):
        """Load the model. Called in a background thread during startup."""
        try:
            logger.info(f"[ModelManager] Loading model: {self.model_name}")
            from transformers import pipeline
            pipe = pipeline(
                "sentiment-analysis",
                model=self.model_name,
            )
            # Warm-up: run one inference to JIT-compile and pre-load weights
            pipe(["Warming up the model for fast first response."])
            with self._lock:
                self._pipeline = pipe
            self._ready.set()
            logger.info("[ModelManager] ✅ Model loaded and warmed up successfully")
        except Exception as e:
            self._error = str(e)
            logger.error(f"[ModelManager] ❌ Failed to load model: {e}")

    def is_ready(self) -> bool:
        return self._ready.is_set() and self._pipeline is not None

    def has_error(self) -> bool:
        return self._error is not None

    def get_error(self) -> Optional[str]:
        return self._error

    def predict(self, texts: List[str]) -> List[Dict[str, Any]]:
        """Run batch inference. Thread-safe."""
        with self._lock:
            if self._pipeline is None:
                raise RuntimeError("Model not loaded")
            results = self._pipeline(texts, truncation=True, max_length=512)
        return [
            {
                "label": r["label"].lower(),
                "score": round(r["score"], 4),
                "confidence_pct": round(r["score"] * 100, 1),
            }
            for r in results
        ]