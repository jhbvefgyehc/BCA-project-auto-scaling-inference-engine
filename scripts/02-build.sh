#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# BCA Project - Script 2: Build Docker Image
# Builds the image INSIDE Minikube's Docker daemon so K8s can find it.
# This is the correct way for local development — no registry needed.
# Usage: bash scripts/02-build.sh
# ─────────────────────────────────────────────────────────────────────────────

set -e
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; RED='\033[0;31m'; NC='\033[0m'

echo -e "${BLUE}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   BCA Project – Script 2: Build Docker Image             ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

# Make sure Minikube is running
if ! minikube status | grep -q "Running"; then
    echo -e "${RED}Minikube is not running. Run: bash scripts/01-setup.sh${NC}"
    exit 1
fi

echo -e "${YELLOW}Switching Docker context to Minikube...${NC}"
echo -e "${YELLOW}(This makes docker build go into Minikube, not your laptop)${NC}"
eval $(minikube docker-env)
echo -e "  ${GREEN}✅ Docker now targets Minikube${NC}"

echo ""
echo -e "${YELLOW}Building image: inference-engine:latest${NC}"
echo -e "${YELLOW}Note: First build takes 5–10 min (downloads model ~260MB)${NC}"
echo -e "${YELLOW}      Subsequent builds are fast (Docker cache)${NC}"
echo ""

# Build from project root, using docker/Dockerfile
# The model is downloaded and baked into the image during build.
docker build \
    -t inference-engine:latest \
    -f docker/Dockerfile \
    . \
    --progress=plain

echo ""
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ Image built successfully!${NC}"
echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  Image size: $(docker images inference-engine:latest --format '{{.Size}}')"
echo ""
echo -e "  Next step: ${BLUE}bash scripts/03-deploy.sh${NC}"
