#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# BCA Project - Script 4: Load Testing
# Runs Locust to generate traffic and watch pods auto-scale.
# Usage: bash scripts/04-test.sh
# ─────────────────────────────────────────────────────────────────────────────

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'

MINIKUBE_IP=$(minikube ip)
API_URL="http://$MINIKUBE_IP:30080"

echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   BCA Project – Script 4: Load Testing                   ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

echo -e "${YELLOW}API URL: $API_URL${NC}"
echo ""
echo -e "Open these in separate terminals while test runs:"
echo -e "  ${BLUE}watch kubectl get pods -n inference-engine${NC}     ← watch pods scale"
echo -e "  ${BLUE}watch kubectl get hpa -n inference-engine${NC}      ← watch CPU/scale"
echo ""

# Quick sanity check first
echo -e "${YELLOW}Quick health check before test...${NC}"
HEALTH=$(curl -s -o /dev/null -w "%{http_code}" "$API_URL/health" 2>/dev/null || echo "000")
if [ "$HEALTH" = "200" ]; then
    echo -e "  ${GREEN}✅ API is healthy (HTTP 200)${NC}"
else
    echo -e "  ❌ API returned HTTP $HEALTH — is the deployment running?"
    echo "     Run: bash scripts/03-deploy.sh"
    exit 1
fi

echo ""
echo -e "${YELLOW}Starting Locust load test UI...${NC}"
echo -e "  Open ${YELLOW}http://localhost:8089${NC} in your browser"
echo -e "  Recommended settings:"
echo -e "    • Number of users: ${YELLOW}50${NC}"
echo -e "    • Spawn rate:      ${YELLOW}5${NC} per second"
echo -e "    • Host:            ${YELLOW}$API_URL${NC}"
echo ""
echo -e "Press Ctrl+C to stop."
echo ""

# Install locust if not present
if ! python3 -c "import locust" &>/dev/null 2>&1; then
    echo -e "${YELLOW}Installing Locust...${NC}"
    pip3 install locust -q
fi

locust -f load-test/locustfile.py --host "$API_URL"
