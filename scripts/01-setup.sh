#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# BCA Project - Auto-Scaling Inference Engine
# SCRIPT 1: Prerequisites Check & Setup
# Run this FIRST before anything else.
# Usage: bash scripts/01-setup.sh
# ─────────────────────────────────────────────────────────────────────────────

set -e
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'

echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   BCA Project – Auto-Scaling Inference Engine            ║"
echo "║   Script 1: Prerequisites Check                          ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

ok()   { echo -e "  ${GREEN}✅ $1${NC}"; }
warn() { echo -e "  ${YELLOW}⚠️  $1${NC}"; }
fail() { echo -e "  ${RED}❌ $1${NC}"; }
info() { echo -e "  ${BLUE}ℹ  $1${NC}"; }

ERRORS=0

echo -e "\n${YELLOW}Checking required tools...${NC}"

# Docker
if command -v docker &>/dev/null; then
    VER=$(docker --version | grep -oP '\d+\.\d+\.\d+' | head -1)
    ok "Docker $VER found"
    if docker info &>/dev/null 2>&1; then
        ok "Docker daemon is running"
    else
        fail "Docker daemon is NOT running — start Docker Desktop"
        ERRORS=$((ERRORS+1))
    fi
else
    fail "Docker not found — install Docker Desktop from https://www.docker.com/products/docker-desktop"
    ERRORS=$((ERRORS+1))
fi

# kubectl
if command -v kubectl &>/dev/null; then
    VER=$(kubectl version --client --short 2>/dev/null | grep -oP 'v\d+\.\d+\.\d+' | head -1)
    ok "kubectl $VER found"
else
    fail "kubectl not found"
    info "Install: https://kubernetes.io/docs/tasks/tools/"
    ERRORS=$((ERRORS+1))
fi

# Minikube
if command -v minikube &>/dev/null; then
    VER=$(minikube version | grep -oP 'v\d+\.\d+\.\d+')
    ok "Minikube $VER found"
else
    fail "Minikube not found"
    info "Install: https://minikube.sigs.k8s.io/docs/start/"
    ERRORS=$((ERRORS+1))
fi

# Python (for load testing)
if command -v python3 &>/dev/null; then
    VER=$(python3 --version | grep -oP '\d+\.\d+\.\d+')
    ok "Python $VER found"
else
    warn "Python3 not found (needed for load testing only)"
fi

# Locust
if python3 -c "import locust" &>/dev/null 2>&1; then
    ok "Locust installed"
else
    warn "Locust not installed (needed for load testing)"
    info "Install: pip install locust"
fi

echo ""
if [ $ERRORS -gt 0 ]; then
    echo -e "${RED}Found $ERRORS missing prerequisites. Install them and re-run this script.${NC}"
    exit 1
fi

echo -e "${GREEN}All prerequisites satisfied!${NC}"

echo -e "\n${YELLOW}Starting Minikube...${NC}"
if minikube status | grep -q "Running"; then
    ok "Minikube already running"
else
    info "Starting Minikube with 4 CPUs and 6GB RAM (needed for ML model)..."
    minikube start --cpus=4 --memory=6144 --driver=docker
    ok "Minikube started"
fi

echo -e "\n${YELLOW}Enabling Minikube addons...${NC}"
minikube addons enable metrics-server 2>/dev/null && ok "metrics-server enabled" || warn "metrics-server already enabled or failed (will install manually)"

MINIKUBE_IP=$(minikube ip)
echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ Setup complete!${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  Minikube IP: ${YELLOW}$MINIKUBE_IP${NC}"
echo -e "  API will be at: ${YELLOW}http://$MINIKUBE_IP:30080${NC}"
echo ""
echo -e "  Next step: ${BLUE}bash scripts/02-build.sh${NC}"
