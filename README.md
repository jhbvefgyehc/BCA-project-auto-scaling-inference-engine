# ⚡ BCA Project – Auto-Scaling Inference Engine

**Sentiment Analysis API that automatically scales on Kubernetes using HPA.**

> Built from scratch — Version 2.0 — Fixes all Sprint 1–4 issues

---

## 🔧 What Was Wrong Before (and What's Fixed)

| Problem | Root Cause | Fix in v2.0 |
|---|---|---|
| Pods showing `0/1` during demo | No readiness probe — K8s didn't know when model was ready | `/health` returns 503 while loading, 200 when ready → pod is only marked Ready when it truly is |
| Pods crashing silently | 512Mi memory limit → OOMKilled (BERT needs ~900MB) | Limits set to 1.5Gi — no more crashes |
| Slow pod startup (5+ min) | Model downloaded from internet at every container start | Model is **baked into the Docker image** at build time — pods ready in ~20s |
| No dashboard | Nothing | Beautiful real-time dashboard with charts, pod status, live predictions |
| Requests dropped during scale-down | No graceful shutdown | `preStop` hook gives 15s drain time |

---

## 📁 Project Structure

```
BCA-project-auto-scaling-inference-engine/
│
├── app/                          ← FastAPI application
│   ├── main.py                   ← Routes: /, /health, /predict, /stats, /metrics
│   ├── model.py                  ← Background model loading (fixes 0/1 problem)
│   ├── schemas.py                ← Pydantic request/response models
│   └── requirements.txt
│
├── docker/
│   └── Dockerfile                ← Multi-stage, model pre-baked in image
│
├── k8s/                          ← Kubernetes manifests
│   ├── namespace.yaml
│   ├── deployment.yaml           ← Readiness/liveness probes, proper memory limits
│   ├── service.yaml              ← NodePort on 30080
│   ├── hpa.yaml                  ← Scale 1→5 pods at 50% CPU
│   └── metrics-server/
│       └── components.yaml       ← Required for HPA to work
│
├── dashboard/
│   └── index.html                ← Real-time monitoring dashboard (open in browser)
│
├── load-test/
│   └── locustfile.py             ← Load test (generates traffic to trigger scaling)
│
├── scripts/
│   ├── 01-setup.sh               ← Check prerequisites, start Minikube
│   ├── 02-build.sh               ← Build Docker image into Minikube
│   ├── 03-deploy.sh              ← Deploy everything, wait for Ready
│   └── 04-test.sh                ← Run load test
│
└── README.md
```

---

## 🚀 Step-by-Step Setup (VS Code)

### Prerequisites

Install these first (all free):
- **Docker Desktop** → https://www.docker.com/products/docker-desktop
- **Minikube** → https://minikube.sigs.k8s.io/docs/start/
- **kubectl** → https://kubernetes.io/docs/tasks/tools/
- **VS Code** → https://code.visualstudio.com

**Recommended VS Code Extensions:**
- Docker
- Kubernetes (by Microsoft)
- Python

### Step 1 — Open in VS Code

```bash
# Open VS Code in the project folder
code BCA-project-auto-scaling-inference-engine
```

Open the integrated terminal: **Terminal → New Terminal** (Ctrl+`)

### Step 2 — Setup & Start Minikube

```bash
bash scripts/01-setup.sh
```

This checks all prerequisites and starts Minikube with enough RAM for the ML model.

### Step 3 — Build Docker Image

```bash
bash scripts/02-build.sh
```

**First time only:** Takes 5–10 minutes (downloads DistilBERT model ~260MB and bakes it in).  
**After that:** Takes ~1 minute (Docker cache).

### Step 4 — Deploy to Kubernetes

```bash
bash scripts/03-deploy.sh
```

This script:
1. Creates the `inference-engine` namespace
2. Deploys the app with proper readiness probes
3. Creates the service on port 30080
4. Creates the HPA (scales 1→5 pods at 50% CPU)
5. **Waits and shows progress until pod is genuinely 1/1 Ready** ✅

### Step 5 — Open the Dashboard

1. Open `dashboard/index.html` in your browser (just double-click the file)
2. Run `minikube ip` in terminal to get your IP
3. Enter `http://<minikube-ip>:30080` in the dashboard's API URL box
4. Click **Connect**

### Step 6 — Load Test (Watch Pods Scale!)

```bash
bash scripts/04-test.sh
```

Open `http://localhost:8089` in your browser, set:
- **Users:** 50  
- **Spawn rate:** 5/sec  
- **Host:** http://\<minikube-ip\>:30080

In another terminal window, watch pods scale:
```bash
watch kubectl get pods -n inference-engine
```

---

## 🌐 API Endpoints

| Endpoint | Method | Description |
|---|---|---|
| `/` | GET | Project info |
| `/health` | GET | **Readiness probe** — 200 when ready, 503 while loading |
| `/predict` | POST | Sentiment analysis |
| `/stats` | GET | Real-time stats for dashboard |
| `/metrics` | GET | Prometheus-format metrics |
| `/docs` | GET | Interactive Swagger UI |

### Example Request

```bash
curl -X POST http://<minikube-ip>:30080/predict \
  -H "Content-Type: application/json" \
  -d '{"texts": ["This project finally works perfectly!", "I hate bugs."]}'
```

### Example Response

```json
{
  "results": [
    {"label": "positive", "score": 0.9998, "confidence_pct": 99.98},
    {"label": "negative", "score": 0.9943, "confidence_pct": 99.43}
  ],
  "model": "distilbert-base-uncased-finetuned-sst-2-english",
  "latency_ms": 89.4,
  "timestamp": "2026-05-13T10:30:00Z"
}
```

---

## 🐳 Useful kubectl Commands

```bash
# See pods and their Ready status
kubectl get pods -n inference-engine

# Watch pods in real-time (great for demo)
watch kubectl get pods -n inference-engine

# Watch HPA scale up/down
watch kubectl get hpa -n inference-engine

# See pod logs (useful for debugging)
kubectl logs -n inference-engine -l app=inference-engine -f

# Check why a pod is not ready
kubectl describe pod -n inference-engine <pod-name>

# Manually scale to 3 replicas (to demo scaling)
kubectl scale deployment inference-engine -n inference-engine --replicas=3
```

---

## ❓ Troubleshooting

**Pod stuck in `0/1` for a very long time (>5 min)?**
```bash
kubectl describe pod -n inference-engine <pod-name>
# Look for Events section at the bottom — usually tells you the problem
```

**OOMKilled error?**
Your node doesn't have enough RAM. Check: `kubectl describe nodes`  
Try reducing `--memory=6144` to `--memory=4096` and rebuild.

**`metrics-server` pods not ready?**  
```bash
kubectl apply -f k8s/metrics-server/components.yaml
# Or enable via:
minikube addons enable metrics-server
```

**HPA shows `<unknown>` for CPU?**  
Wait 2–3 minutes after deployment. metrics-server needs time to start collecting.

---

## 👥 Team

Sachin S · Ananya Bhat · Sneha  
BCA Project — Auto-Scaling Inference Engine v2.0
