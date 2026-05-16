"""
BCA Project - Load Testing with Locust
Run: locust -f load-test/locustfile.py --host http://<minikube-ip>:30080

Open http://localhost:8089 to control the test.
Recommended test: 50 users, spawn rate 5/sec, run for 5 minutes.
Watch pods scale up in a separate terminal:
    watch kubectl get pods -n inference-engine
"""

from locust import HttpUser, task, between, events
import json
import random

SAMPLE_TEXTS = [
    "This inference engine is incredible and works perfectly!",
    "I hate it when things break during presentations.",
    "Kubernetes auto-scaling is really impressive technology.",
    "The pod crashed again, I am so frustrated.",
    "FastAPI is fast and easy to use, great framework.",
    "The deployment failed for the third time today.",
    "Finally got all pods showing 1/1 ready, amazing!",
    "This project is a disaster, nothing works properly.",
    "Grafana dashboards look so professional and clean.",
    "I am excited to show this project at the presentation.",
    "Machine learning inference at scale is fascinating.",
    "Why are the pods not scaling up? This is annoying.",
    "The auto-scaler detected high CPU and added new pods.",
    "Response time is excellent, under 200ms consistently.",
    "Memory usage is within limits, no OOMKilled events.",
]


class InferenceUser(HttpUser):
    """
    Simulates a real user sending sentiment analysis requests.
    Each user sends a request every 1–3 seconds.
    """
    wait_time = between(1, 3)

    @task(5)
    def single_predict(self):
        """Most common: predict a single text."""
        text = random.choice(SAMPLE_TEXTS)
        with self.client.post(
            "/predict",
            json={"texts": [text]},
            catch_response=True,
            name="/predict [single]",
        ) as resp:
            if resp.status_code == 200:
                resp.success()
            elif resp.status_code == 503:
                resp.failure("Model not ready yet")
            else:
                resp.failure(f"Unexpected: {resp.status_code}")

    @task(2)
    def batch_predict(self):
        """Batch: predict 5 texts at once (more CPU intensive → triggers scaling)."""
        texts = random.sample(SAMPLE_TEXTS, min(5, len(SAMPLE_TEXTS)))
        with self.client.post(
            "/predict",
            json={"texts": texts},
            catch_response=True,
            name="/predict [batch-5]",
        ) as resp:
            if resp.status_code == 200:
                resp.success()
            elif resp.status_code == 503:
                resp.failure("Model not ready yet")
            else:
                resp.failure(f"Unexpected: {resp.status_code}")

    @task(1)
    def check_health(self):
        """Occasional health checks."""
        self.client.get("/health", name="/health")

    @task(1)
    def check_stats(self):
        """Check live stats (what the dashboard uses)."""
        self.client.get("/stats", name="/stats")


@events.init_command_line_parser.add_listener
def _(parser):
    parser.add_argument("--dry-run", action="store_true", default=False)


@events.test_start.add_listener
def on_test_start(environment, **kwargs):
    print("\n" + "="*60)
    print("  BCA Project - Auto-Scaling Inference Engine Load Test")
    print("="*60)
    print("Watch pods scale in another terminal:")
    print("  watch kubectl get pods -n inference-engine")
    print("Watch HPA in another terminal:")
    print("  watch kubectl get hpa -n inference-engine")
    print("="*60 + "\n")
