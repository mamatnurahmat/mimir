# Quick Test Commands - Cheat Sheet

## 🚀 Quick Start (Automated)
```bash
kubectl apply -f load-test-deployment.yaml
chmod +x run-load-test.sh
./run-load-test.sh
```

## 📋 Manual Test Commands

### Setup
```bash
kubectl apply -f load-test-deployment.yaml
POD=$(kubectl get pod -n monitoring -l app=stress-test -o jsonpath='{.items[0].metadata.name}')
```

### CPU Test (> 1 core)
```bash
# Start CPU stress
kubectl exec -n monitoring $POD -- stress --cpu 2 --timeout 300s &

# Monitor
watch kubectl top pod $POD -n monitoring
```
✅ **Wait 2-3 min** → Check https://ntfy.sh/doi-notif for alert  
✅ **Wait 5 min** → Stress stops  
✅ **Wait 2-3 min** → Check ntfy.sh for resolved alert

### Memory Test (> 1 GB)
```bash
# Start Memory stress
kubectl exec -n monitoring $POD -- stress --vm 1 --vm-bytes 1200M --timeout 300s &

# Monitor
watch kubectl top pod $POD -n monitoring
```
✅ **Wait 2-3 min** → Check https://ntfy.sh/doi-notif for alert  
✅ **Wait 5 min** → Stress stops  
✅ **Wait 2-3 min** → Check ntfy.sh for resolved alert

### Combined Test (CPU + Memory)
```bash
kubectl exec -n monitoring $POD -- stress --cpu 2 --vm 1 --vm-bytes 1200M --timeout 300s &
watch kubectl top pod $POD -n monitoring
```

## 🔍 Monitoring

### Check Resources
```bash
kubectl top pod $POD -n monitoring
```

### Check Prometheus Alerts
```bash
kubectl port-forward -n monitoring svc/prometheus-server 9090:80
# http://localhost:9090/alerts
```

### Check Alertmanager
```bash
kubectl port-forward -n monitoring svc/prometheus-alertmanager 9093:9093
# http://localhost:9093
```

### View Alertmanager Logs
```bash
kubectl logs -n monitoring -l app.kubernetes.io/name=alertmanager -f
```

## 📱 Check Notifications
Open: **https://ntfy.sh/doi-notif**

## 🧹 Cleanup
```bash
kubectl delete -f load-test-deployment.yaml
```

## 📊 Expected Results

| Test | Wait Time | Expected Notification |
|------|-----------|----------------------|
| CPU Start | 2-3 min | ⚠️ High CPU: stress-test-app |
| CPU End | 2-3 min after stress | ✅ CPU Normal: stress-test-app |
| Memory Start | 2-3 min | ⚠️ High Memory: stress-test-app |
| Memory End | 2-3 min after stress | ✅ Memory Normal: stress-test-app |

## 🐛 Quick Troubleshooting

### No alerts?
```bash
# Check if metrics available
kubectl top pod $POD -n monitoring

# Check Prometheus targets
kubectl port-forward -n monitoring svc/prometheus-server 9090:80
# Go to: http://localhost:9090/targets
```

### No notifications?
```bash
# Check alertmanager logs
kubectl logs -n monitoring -l app.kubernetes.io/name=alertmanager --tail=50

# Test ntfy.sh manually
curl -d "Test message" https://ntfy.sh/doi-notif
```

## ⏱️ Timeline
- **Total**: ~25-30 minutes
- **CPU Test**: 10 min (2m trigger + 5m stress + 3m resolve)
- **Memory Test**: 10 min (2m trigger + 5m stress + 3m resolve)
- **Combined**: 10 min (optional)
