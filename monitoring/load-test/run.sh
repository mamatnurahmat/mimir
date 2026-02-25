#!/bin/bash

# Script untuk load testing Prometheus alerts
# Scenario: Test Memory dan CPU alerts dengan notifikasi naik dan turun

set -e

NAMESPACE="monitoring"
POD_NAME=""
NTFY_TOPIC="doi-notif"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Prometheus Alert Load Test Scenario${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Function to print colored messages
print_step() {
    echo -e "${GREEN}[STEP]${NC} $1"
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Step 1: Deploy the stress test application
print_step "1. Deploying stress test application..."
kubectl apply -f load-test-deployment.yaml

print_info "Waiting for pod to be ready..."
kubectl wait --for=condition=ready pod -l app=stress-test -n $NAMESPACE --timeout=120s

# Get pod name
POD_NAME=$(kubectl get pods -n $NAMESPACE -l app=stress-test -o jsonpath='{.items[0].metadata.name}')
print_info "Pod name: $POD_NAME"
echo ""

# Step 2: Verify current resource usage
print_step "2. Checking baseline resource usage..."
kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || print_warning "Metrics not available yet, continuing..."
echo ""

# Step 3: CPU Load Test
print_step "3. Starting CPU Load Test (> 1 core)..."
print_info "This will trigger: PodHighCPUUsage alert"
print_info "Expected: Notifikasi ke ntfy.sh/$NTFY_TOPIC dalam ~2-3 menit"

kubectl exec -n $NAMESPACE $POD_NAME -- stress --cpu 2 --timeout 300s &
STRESS_CPU_PID=$!

print_info "CPU stress started with 2 workers for 5 minutes"
echo ""

# Monitor CPU usage
print_info "Monitoring CPU usage for 3 minutes..."
for i in {1..6}; do
    sleep 30
    echo -e "${YELLOW}Time: ${i}x30s${NC}"
    kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || echo "Metrics loading..."
done
echo ""

print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see CPU alert by now!"
read -p "Press Enter to continue after verifying CPU alert..."
echo ""

# Step 4: Wait for CPU to normalize
print_step "4. Waiting for CPU to return to normal..."
print_info "Waiting for stress process to complete..."
wait $STRESS_CPU_PID 2>/dev/null || true

print_info "Waiting 3 minutes for CPU metrics to normalize..."
for i in {1..6}; do
    sleep 30
    echo -e "${YELLOW}Time: ${i}x30s${NC}"
    kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || echo "Metrics loading..."
done
echo ""

print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see CPU RESOLVED alert!"
read -p "Press Enter to continue after verifying CPU resolved alert..."
echo ""

# Step 5: Memory Load Test
print_step "5. Starting Memory Load Test (> 1 GB)..."
print_info "This will trigger: PodHighMemoryUsage alert"
print_info "Expected: Notifikasi ke ntfy.sh/$NTFY_TOPIC dalam ~2-3 menit"

# Allocate 1.2 GB memory
kubectl exec -n $NAMESPACE $POD_NAME -- stress --vm 1 --vm-bytes 1200M --timeout 300s &
STRESS_MEM_PID=$!

print_info "Memory stress started: 1.2GB allocation for 5 minutes"
echo ""

# Monitor Memory usage
print_info "Monitoring Memory usage for 3 minutes..."
for i in {1..6}; do
    sleep 30
    echo -e "${YELLOW}Time: ${i}x30s${NC}"
    kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || echo "Metrics loading..."
done
echo ""

print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see Memory alert by now!"
read -p "Press Enter to continue after verifying Memory alert..."
echo ""

# Step 6: Wait for Memory to normalize
print_step "6. Waiting for Memory to return to normal..."
print_info "Waiting for stress process to complete..."
wait $STRESS_MEM_PID 2>/dev/null || true

print_info "Waiting 3 minutes for Memory metrics to normalize..."
for i in {1..6}; do
    sleep 30
    echo -e "${YELLOW}Time: ${i}x30s${NC}"
    kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || echo "Metrics loading..."
done
echo ""

print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see Memory RESOLVED alert!"
read -p "Press Enter to continue after verifying Memory resolved alert..."
echo ""

# Step 7: Combined Load Test (Optional)
print_step "7. BONUS - Combined CPU + Memory Load Test..."
read -p "Do you want to test both alerts simultaneously? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    print_info "Starting combined stress test..."
    kubectl exec -n $NAMESPACE $POD_NAME -- stress --cpu 2 --vm 1 --vm-bytes 1200M --timeout 180s &
    STRESS_BOTH_PID=$!
    
    print_info "Monitoring combined stress for 3 minutes..."
    for i in {1..6}; do
        sleep 30
        echo -e "${YELLOW}Time: ${i}x30s${NC}"
        kubectl top pod $POD_NAME -n $NAMESPACE 2>/dev/null || echo "Metrics loading..."
    done
    
    print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see BOTH alerts!"
    wait $STRESS_BOTH_PID 2>/dev/null || true
    
    print_info "Waiting for normalization..."
    sleep 180
    print_warning "Check ntfy.sh/$NTFY_TOPIC - You should see BOTH resolved alerts!"
fi
echo ""

# Summary
print_step "8. Test Summary"
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Expected notifications on ntfy.sh/$NTFY_TOPIC:${NC}"
echo -e "  1. ⚠️ High CPU: $POD_NAME"
echo -e "  2. ✅ CPU Normal: $POD_NAME"
echo -e "  3. ⚠️ High Memory: $POD_NAME"
echo -e "  4. ✅ Memory Normal: $POD_NAME"
echo -e "${GREEN}========================================${NC}"
echo ""

# Cleanup
read -p "Do you want to cleanup the test deployment? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    print_step "Cleaning up..."
    kubectl delete -f load-test-deployment.yaml
    print_info "Cleanup complete!"
else
    print_info "Test pod kept running. To cleanup later, run:"
    print_info "kubectl delete -f load-test-deployment.yaml"
fi

echo ""
print_step "Load test completed! 🎉"
