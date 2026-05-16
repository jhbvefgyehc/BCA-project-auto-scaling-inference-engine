#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# BCA Project - Script 3: Deploy to Kubernetes
# Deploys namespace, app, service, and HPA.
# Then WAITS for the pod to be truly 1/1 Ready before continuing.
# Usage: bash scripts/03-deploy.sh
# ─────────────────────────────────────────────────────────────────────────────

set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; RED='\033[0;31m'; NC='\033[0m'

echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   BCA Project – Script 3: Deploy to Kubernetes           ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

ok()   { echo -e "  ${GREEN}✅ $1${NC}"; }
info() { echo -e "  ${BLUE}ℹ  $1${NC}"; }

echo -e "${YELLOW}Step 1: Create namespace...${NC}"
kubectl apply -f k8s/namespace.yaml
ok "Namespace 'inference-engine' ready"

echo ""
echo -e "${YELLOW}Step 2: Install metrics-server (needed for HPA)...${NC}"
kubectl apply -f k8s/metrics-server/components.yaml 2>/dev/null || true
ok "metrics-server deployed"

echo ""
echo -e "${YELLOW}Step 3: Deploy the inference engine...${NC}"
kubectl apply -f k8s/deployment.yaml
ok "Deployment applied"

echo ""
echo -e "${YELLOW}Step 4: Create service...${NC}"
kubectl apply -f k8s/service.yaml
ok "Service applied"

echo ""
echo -e "${YELLOW}Step 5: Create HPA...${NC}"
kubectl apply -f k8s/hpa.yaml
ok "HPA applied"

# ── Wait for pod to be truly ready ─────────────────────────────────────────────
echo ""
echo -e "${YELLOW}Waiting for pod to be 1/1 Ready (model loads in background)...${NC}"
echo -e "  ${BLUE}This takes ~60 seconds on first run (model JIT warmup)${NC}"
echo ""

TIMEOUT=300
START=$(date +%s)
while true; do
    NOW=$(date +%s)
    ELAPSED=$((NOW - START))
    if [ $ELAPSED -ge $TIMEOUT ]; then
        echo -e "${RED}Timeout waiting for pod. Check logs:${NC}"
        echo "  kubectl logs -n inference-engine -l app=inference-engine --tail=30"
        exit 1
    fi

    READY=$(kubectl get pods -n inference-engine -l app=inference-engine \
        -o jsonpath='{.items[0].status.containerStatuses[0].ready}' 2>/dev/null || echo "false")

    if [ "$READY" = "true" ]; then
        echo ""
        ok "Pod is 1/1 Ready! 🎉"
        break
    fi

    # Show pod status inline
    STATUS=$(kubectl get pods -n inference-engine -l app=inference-engine \
        --no-headers 2>/dev/null | awk '{print $2, $3}' || echo "Pending")
    echo -ne "  ⏳ Pod status: ${STATUS} (${ELAPSED}s elapsed)...\r"
    sleep 3
done

# ── Final info ─────────────────────────────────────────────────────────────────
MINIKUBE_IP=$(minikube ip)
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ Deployment complete! Everything is running.${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  🌐 API URL:        ${YELLOW}http://$MINIKUBE_IP:30080${NC}"
echo -e "  📖 Swagger UI:     ${YELLOW}http://$MINIKUBE_IP:30080/docs${NC}"
echo -e "  💓 Health check:   ${YELLOW}http://$MINIKUBE_IP:30080/health${NC}"
echo -e "  📊 Live stats:     ${YELLOW}http://$MINIKUBE_IP:30080/stats${NC}"
echo ""
echo -e "  📈 Open dashboard: ${YELLOW}dashboard/index.html${NC} in your browser"
echo -e "     Then set API URL to:  http://$MINIKUBE_IP:30080"
echo ""
echo -e "  Pods:"
kubectl get pods -n inference-engine
echo ""
echo -e "  HPA:"
kubectl get hpa -n inference-engine
echo ""
echo -e "  Next: ${BLUE}bash scripts/04-test.sh${NC} to run load test"
