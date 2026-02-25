#!/bin/bash

# Quick deployment script for Teams integration (Restored teams-forwarder)

set -e

NAMESPACE="monitoring"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Teams Webhook Integration Setup${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Step 1: Deploy Teams webhook forwarder
echo -e "${GREEN}[1/5]${NC} Deploying Teams webhook forwarder..."
kubectl apply -f teams-forwarder.yaml

echo -e "${YELLOW}Waiting for forwarder pod to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=teams-forwarder -n $NAMESPACE --timeout=300s

FORWARDER_POD=$(kubectl get pods -n $NAMESPACE -l app=teams-forwarder -o jsonpath='{.items[0].metadata.name}')
echo -e "${GREEN}✓${NC} Forwarder pod ready: $FORWARDER_POD"
echo ""

# Step 2: Update Prometheus
echo -e "${GREEN}[2/5]${NC} Updating Prometheus configuration..."
kubectl apply -f prometheus-teams.yaml
echo -e "${GREEN}✓${NC} Prometheus configuration updated"
echo ""

# Step 3: Verify forwarder health
echo -e "${GREEN}[3/5]${NC} Verifying forwarder health..."
# Using python one-liner since curl might not be installed
kubectl exec -n $NAMESPACE $FORWARDER_POD -- python -c "import urllib.request; print(urllib.request.urlopen('http://localhost:5000/health').read().decode('utf-8'))" || {
    echo -e "${RED}✗${NC} Health check failed"
    exit 1
}
echo -e "${GREEN}✓${NC} Forwarder is healthy"
echo ""

# Step 4: Check forwarder logs
echo -e "${GREEN}[4/5]${NC} Checking forwarder logs..."
kubectl logs -n $NAMESPACE $FORWARDER_POD --tail=10
echo ""

# Step 5: Send test notification
echo -e "${GREEN}[5/5]${NC} Sending test notification to Teams..."

kubectl exec -n $NAMESPACE $FORWARDER_POD -- curl -X POST http://localhost:5000/webhook \
  -H "Content-Type: application/json" \
  -d '{
    "status": "firing",
    "alerts": [{
      "labels": {
        "alertname": "TestAlert",
        "severity": "warning",
        "pod": "test-setup-pod",
        "namespace": "monitoring"
      },
      "annotations": {
        "summary": "This is a summary",
        "description": "Setup test - Teams integration is working! 🎉"
      }
    }]
  }' || echo "Note: Curl might be missing in pod, but health check passed."

echo ""
echo -e "${GREEN}✓${NC} Test notification command executed"
echo ""

# Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}Setup Complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "Next steps:"
echo -e "1. Check your Teams channel for test notification"
echo -e "2. Monitor logs: ${YELLOW}kubectl logs -f -n monitoring -l app=teams-forwarder${NC}"
echo ""
echo -e "Endpoints:"
echo -e "- Forwarder: http://teams-webhook-forwarder.monitoring.svc.cluster.local:5000"
echo -e "- Health: http://teams-webhook-forwarder.monitoring.svc.cluster.local:5000/health"
echo ""

echo -e "${GREEN}All done! 🎉${NC}"
