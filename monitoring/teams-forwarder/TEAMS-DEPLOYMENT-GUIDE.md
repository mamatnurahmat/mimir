# Deployment Guide - Microsoft Teams Integration

## Overview
Mengganti notifikasi dari ntfy.sh ke Microsoft Teams webhook menggunakan Adaptive Cards untuk tampilan yang lebih profesional.

## Features
✅ Adaptive Cards dengan color coding  
✅ Critical alerts (🔴 Red)  
✅ Warning alerts (⚠️ Yellow)  
✅ Resolved alerts (✅ Green)  
✅ Structured information dengan FactSet  
✅ Timestamp otomatis  
✅ Support firing dan resolved notifications  

## Deployment Steps

### Step 1: Deploy Teams Webhook Forwarder

```bash
# Deploy forwarder
kubectl apply -f teams-forwarder.yaml

# Verify deployment
kubectl get pods -n monitoring -l app=teams-forwarder
kubectl get svc -n monitoring teams-webhook-forwarder

# Check logs
kubectl logs -n monitoring -l app=teams-forwarder -f
```

Expected output:
```
 * Running on all addresses (0.0.0.0)
 * Running on http://127.0.0.1:5000
 * Running on http://10.x.x.x:5000
```

### Step 2: Update Prometheus Configuration

```bash
# Apply updated Prometheus config
kubectl apply -f prometheus-teams.yaml

# OR sync via ArgoCD
argocd app sync prometheus-remote-develop-qoin

# Verify Alertmanager config
kubectl get configmap -n monitoring prometheus-alertmanager -o yaml | grep teams
```

### Step 3: Verify Webhook Connection

```bash
# Port forward to forwarder
kubectl port-forward -n monitoring svc/teams-webhook-forwarder 5000:5000

# Test health endpoint
curl http://localhost:5000/health

# Expected: {"status":"healthy"}
```

### Step 4: Test Alert Notifications

```bash
# Send test firing alert
curl -X POST http://localhost:5000/webhook \
  -H "Content-Type: application/json" \
  -d '{
    "status": "firing",
    "alerts": [{
      "labels": {
        "alertname": "TestAlert",
        "severity": "warning",
        "pod": "test-pod-123",
        "namespace": "monitoring"
      },
      "annotations": {
        "description": "This is a test alert from Prometheus"
      }
    }]
  }'

# Check Teams channel - you should see a yellow warning card
```

```bash
# Send test resolved alert
curl -X POST http://localhost:5000/webhook \
  -H "Content-Type: application/json" \
  -d '{
    "status": "resolved",
    "alerts": [{
      "labels": {
        "alertname": "TestAlert",
        "severity": "warning",
        "pod": "test-pod-123",
        "namespace": "monitoring"
      },
      "annotations": {
        "description": "This is a test alert from Prometheus"
      }
    }]
  }'

# Check Teams channel - you should see a green resolved card
```

### Step 5: Run Load Test

```bash
# Run full load test
./run-load-test.sh
```

## Expected Teams Card Format

### Critical Alert (Firing)
```
┌─────────────────────────────────────┐
│ 🔴 CRITICAL ALERT               [Red]│
├─────────────────────────────────────┤
│ PodCrashing                          │
├─────────────────────────────────────┤
│ Pod:         test-pod-123            │
│ Namespace:   monitoring              │
│ Severity:    CRITICAL                │
│ Status:      FIRING                  │
│ Time:        2026-02-11 10:30:45     │
├─────────────────────────────────────┤
│ Description                          │
│ Pod test-pod-123 di namespace        │
│ monitoring sedang crash              │
│ (CrashLoopBackOff)                   │
└─────────────────────────────────────┘
```

### Warning Alert (Firing)
```
┌─────────────────────────────────────┐
│ ⚠️ WARNING                   [Yellow]│
├─────────────────────────────────────┤
│ PodHighCPUUsage                      │
├─────────────────────────────────────┤
│ Pod:         stress-test-app-xxx     │
│ Namespace:   monitoring              │
│ Severity:    WARNING                 │
│ Status:      FIRING                  │
│ Time:        2026-02-11 10:32:15     │
├─────────────────────────────────────┤
│ Description                          │
│ Pod stress-test-app-xxx di namespace │
│ monitoring menggunakan CPU lebih     │
│ dari 1 core (1.85 cores)             │
└─────────────────────────────────────┘
```

### Resolved Alert
```
┌─────────────────────────────────────┐
│ ✅ RESOLVED                   [Green]│
├─────────────────────────────────────┤
│ PodHighCPUUsage                      │
├─────────────────────────────────────┤
│ Pod:         stress-test-app-xxx     │
│ Namespace:   monitoring              │
│ Severity:    WARNING                 │
│ Status:      RESOLVED                │
│ Time:        2026-02-11 10:37:45     │
├─────────────────────────────────────┤
│ Description                          │
│ Resource usage sudah kembali normal  │
└─────────────────────────────────────┘
```

## Architecture

```
┌─────────────┐      ┌──────────────┐      ┌─────────────────┐      ┌──────────────┐
│ Prometheus  │─────>│ Alertmanager │─────>│ Teams Webhook   │─────>│ MS Teams     │
│             │      │              │      │ Forwarder       │      │ Channel      │
└─────────────┘      └──────────────┘      └─────────────────┘      └──────────────┘
                                                   │
                                                   │ Convert to
                                                   │ Adaptive Card
                                                   ▼
                                            ┌──────────────┐
                                            │ - Color      │
                                            │ - FactSet    │
                                            │ - Timestamp  │
                                            │ - Status     │
                                            └──────────────┘
```

## Troubleshooting

### 1. Forwarder Pod Not Running

```bash
# Check pod status
kubectl get pods -n monitoring -l app=teams-forwarder

# Describe pod for events
kubectl describe pod -n monitoring -l app=teams-forwarder

# Check logs
kubectl logs -n monitoring -l app=teams-forwarder --tail=50
```

### 2. Teams Not Receiving Messages

```bash
# Check forwarder logs for errors
kubectl logs -n monitoring -l app=teams-forwarder | grep -i error

# Test webhook URL manually
curl -X POST "https://qoinid.webhook.office.com/webhookb2/63088020-7311-4b72-89eb-bc9f58447c9f@e38b30ee-ec18-44bd-8385-08e0acf73344/IncomingWebhook/b4be7b66bfcf4d23b261f7849eed0a6c/3609c769-241b-4a44-86c7-f95526b7b84c/V229ikCnHqxBu5KjWP5TuV83m7ccE_LgxyUtifAx_pv1w1" \
  -H "Content-Type: application/json" \
  -d '{
    "text": "Test message from curl"
  }'
```

If successful, you should see:
```
1
```

### 3. Alertmanager Not Sending to Forwarder

```bash
# Check Alertmanager logs
kubectl logs -n monitoring -l app.kubernetes.io/name=alertmanager

# Port forward Alertmanager UI
kubectl port-forward -n monitoring svc/prometheus-alertmanager 9093:9093
# Open: http://localhost:9093

# Check webhook status in Alertmanager
# Navigate to Status -> Configuration
```

### 4. Adaptive Card Not Rendering

If the card doesn't render properly:
- Check Teams webhook URL is correct
- Verify Adaptive Card schema version (currently 1.4)
- Check forwarder logs for JSON formatting errors

```bash
# View detailed logs
kubectl logs -n monitoring -l app=teams-forwarder -f
```

### 5. Forwarder Can't Reach Teams

```bash
# Test network connectivity from pod
kubectl exec -n monitoring deployment/teams-webhook-forwarder -- \
  curl -I https://qoinid.webhook.office.com

# Should return HTTP 200 or 405
```

## Configuration Options

### Change Teams Webhook URL

Edit `teams-forwarder.yaml`:
```yaml
env:
- name: TEAMS_WEBHOOK_URL
  value: "YOUR_NEW_TEAMS_WEBHOOK_URL"
```

Then apply:
```bash
kubectl apply -f teams-forwarder.yaml
kubectl rollout restart deployment teams-webhook-forwarder -n monitoring
```

### Adjust Alert Grouping

Edit `prometheus-teams.yaml`:
```yaml
route:
  group_by: ['alertname', 'namespace', 'pod']  # Customize grouping
  group_wait: 10s        # Wait before sending first notification
  group_interval: 2m     # Wait before sending batch of new alerts
  repeat_interval: 4h    # Wait before re-sending same alert
```

### Change Color Scheme

Edit forwarder.py in `teams-forwarder.yaml`:
```python
if severity == 'critical':
    color = 'Attention'  # Red
elif severity == 'warning':
    color = 'Warning'    # Yellow
else:
    color = 'Good'       # Green
```

Available colors:
- `Attention` - Red
- `Warning` - Yellow/Orange
- `Good` - Green
- `Accent` - Blue
- `Default` - Gray

## Monitoring

### View Forwarder Logs
```bash
kubectl logs -n monitoring -l app=teams-forwarder -f
```

### Check Forwarder Metrics
```bash
# Port forward
kubectl port-forward -n monitoring svc/teams-webhook-forwarder 5000:5000

# Health check
curl http://localhost:5000/health
```

### Monitor Alertmanager
```bash
# Port forward Alertmanager
kubectl port-forward -n monitoring svc/prometheus-alertmanager 9093:9093

# Open browser
open http://localhost:9093
```

## Cleanup Old ntfy Setup

If you had ntfy forwarder before:
```bash
# Delete old ntfy forwarder
kubectl delete deployment ntfy-webhook-forwarder -n monitoring
kubectl delete svc ntfy-webhook-forwarder -n monitoring
kubectl delete configmap ntfy-webhook-forwarder -n monitoring
```

## Verification Checklist

- [ ] Teams webhook forwarder pod is running
- [ ] Service teams-webhook-forwarder is accessible
- [ ] Alertmanager config points to teams-webhook-forwarder
- [ ] Test firing alert received in Teams (yellow/red card)
- [ ] Test resolved alert received in Teams (green card)
- [ ] Adaptive cards render correctly
- [ ] Timestamps are correct
- [ ] All alert information is visible

## Security Notes

⚠️ **Important**: The Teams webhook URL is stored in plain text in the deployment YAML. For production:

1. Use Kubernetes Secret instead:
```bash
# Create secret
kubectl create secret generic teams-webhook \
  --from-literal=url='YOUR_WEBHOOK_URL' \
  -n monitoring

# Reference in deployment
env:
- name: TEAMS_WEBHOOK_URL
  valueFrom:
    secretKeyRef:
      name: teams-webhook
      key: url
```

2. Consider using Azure Key Vault or similar for webhook URL storage

3. Restrict webhook forwarder service to only accept traffic from Alertmanager

## Next Steps

1. ✅ Deploy and test the setup
2. ✅ Customize card colors and format if needed
3. ✅ Set up proper secret management for webhook URL
4. ✅ Add more alert rules as needed
5. ✅ Configure Teams notifications settings (mobile push, etc)
6. ✅ Consider adding @mentions for critical alerts

## Support

If you encounter issues:
1. Check forwarder logs: `kubectl logs -n monitoring -l app=teams-forwarder`
2. Check Alertmanager logs: `kubectl logs -n monitoring -l app.kubernetes.io/name=alertmanager`
3. Test webhook manually using curl commands above
4. Verify Teams webhook URL is still active in Teams connector settings
