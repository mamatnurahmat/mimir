# Load Test Guide - Prometheus Alerts Testing

## Prerequisites
1. Kubernetes cluster dengan Prometheus sudah terinstall
2. kubectl configured dan bisa akses cluster
3. Namespace `monitoring` sudah ada
4. Metrics server sudah running (`kubectl top nodes` harus berfungsi)

## Quick Start

### 1. Deploy Test Pod
```bash
kubectl apply -f load-test-deployment.yaml
```

### 2. Run Automated Test
```bash
chmod +x run-load-test.sh
./run-load-test.sh
```

Script akan:
- Deploy stress test pod
- Test CPU alert (naik & turun)
- Test Memory alert (naik & turun)
- Monitor dan memberikan instruksi kapan harus cek ntfy.sh

## Manual Testing (Alternative)

Jika ingin test manual step-by-step:

### Setup
```bash
# Deploy pod
kubectl apply -f load-test-deployment.yaml

# Wait for ready
kubectl wait --for=condition=ready pod -l app=stress-test -n monitoring --timeout=120s

# Get pod name
export POD_NAME=$(kubectl get pods -n monitoring -l app=stress-test -o jsonpath='{.items[0].metadata.name}')
echo $POD_NAME
```

### Test 1: CPU Load (> 1 core)

```bash
# Start CPU stress - 2 cores untuk 5 menit
kubectl exec -n monitoring $POD_NAME -- stress --cpu 2 --timeout 300s &

# Monitor (jalankan di terminal terpisah)
watch -n 10 kubectl top pod $POD_NAME -n monitoring
```

**Expected Timeline:**
- T+0m: CPU stress dimulai
- T+2m: Alert `PodHighCPUUsage` trigger → Notif ke ntfy.sh ⚠️
- T+5m: Stress selesai, CPU turun
- T+7m: Alert resolved → Notif ke ntfy.sh ✅

**Check Notifikasi:**
Buka: https://ntfy.sh/doi-notif

### Test 2: Memory Load (> 1 GB)

```bash
# Start Memory stress - 1.2 GB untuk 5 menit
kubectl exec -n monitoring $POD_NAME -- stress --vm 1 --vm-bytes 1200M --timeout 300s &

# Monitor
watch -n 10 kubectl top pod $POD_NAME -n monitoring
```

**Expected Timeline:**
- T+0m: Memory stress dimulai
- T+2m: Alert `PodHighMemoryUsage` trigger → Notif ke ntfy.sh ⚠️
- T+5m: Stress selesai, memory turun
- T+7m: Alert resolved → Notif ke ntfy.sh ✅

### Test 3: Combined Load (CPU + Memory)

```bash
# Stress both CPU and Memory
kubectl exec -n monitoring $POD_NAME -- stress --cpu 2 --vm 1 --vm-bytes 1200M --timeout 300s &

# Monitor
watch -n 10 kubectl top pod $POD_NAME -n monitoring
```

**Expected:**
- Kedua alert (CPU & Memory) akan trigger
- Kedua notifikasi resolved akan muncul setelah stress selesai

## Monitoring Commands

### Check Current Resource Usage
```bash
kubectl top pod $POD_NAME -n monitoring
```

### Check Prometheus Alerts
```bash
# Port forward Prometheus
kubectl port-forward -n monitoring svc/prometheus-server 9090:80

# Buka browser: http://localhost:9090/alerts
```

### Check Alertmanager
```bash
# Port forward Alertmanager
kubectl port-forward -n monitoring svc/prometheus-alertmanager 9093:9093

# Buka browser: http://localhost:9093
```

### View Pod Logs
```bash
kubectl logs -f $POD_NAME -n monitoring
```

## Expected Notifications

Semua notifikasi akan muncul di: **https://ntfy.sh/doi-notif**

### CPU Alert (Active)
```
⚠️ High CPU: stress-test-app-xxxxx
Pod stress-test-app-xxxxx di namespace monitoring menggunakan CPU lebih dari 1 core (1.85 cores)
```

### CPU Alert (Resolved)
```
✅ CPU Normal: stress-test-app-xxxxx
Pod stress-test-app-xxxxx di namespace monitoring CPU usage sudah kembali normal (di bawah 1 core)
```

### Memory Alert (Active)
```
⚠️ High Memory: stress-test-app-xxxxx
Pod stress-test-app-xxxxx di namespace monitoring menggunakan memory lebih dari 1 GB (1.17 GB)
```

### Memory Alert (Resolved)
```
✅ Memory Normal: stress-test-app-xxxxx
Pod stress-test-app-xxxxx di namespace monitoring memory usage sudah kembali normal (di bawah 1 GB)
```

## Troubleshooting

### Alert tidak trigger
1. Check apakah metrics tersedia:
   ```bash
   kubectl top pod $POD_NAME -n monitoring
   ```

2. Check Prometheus targets:
   ```bash
   kubectl port-forward -n monitoring svc/prometheus-server 9090:80
   # Buka: http://localhost:9090/targets
   ```

3. Check Prometheus rules:
   ```bash
   # Buka: http://localhost:9090/rules
   ```

### Notifikasi tidak sampai ke ntfy.sh
1. Check Alertmanager logs:
   ```bash
   kubectl logs -n monitoring -l app.kubernetes.io/name=alertmanager
   ```

2. Check Alertmanager status:
   ```bash
   kubectl port-forward -n monitoring svc/prometheus-alertmanager 9093:9093
   # Buka: http://localhost:9093/#/status
   ```

3. Test manual webhook:
   ```bash
   curl -X POST https://ntfy.sh/doi-notif \
     -H "Content-Type: application/json" \
     -d '{"title":"Test","message":"Manual test dari curl"}'
   ```

### Metrics tidak muncul
1. Check metrics-server:
   ```bash
   kubectl get deployment metrics-server -n kube-system
   ```

2. Restart metrics-server jika perlu:
   ```bash
   kubectl rollout restart deployment metrics-server -n kube-system
   ```

## Cleanup

```bash
# Delete test deployment
kubectl delete -f load-test-deployment.yaml

# Verify deletion
kubectl get pods -n monitoring -l app=stress-test
```

## Timeline Summary

Total waktu testing: ~25-30 menit

1. CPU Test: ~10 menit
   - 2 menit untuk trigger alert
   - 5 menit stress
   - 3 menit untuk resolved

2. Memory Test: ~10 menit
   - 2 menit untuk trigger alert
   - 5 menit stress
   - 3 menit untuk resolved

3. Combined Test (optional): ~10 menit

## Notes

- Alert `for: 2m` berarti kondisi harus terpenuhi selama 2 menit sebelum trigger
- `send_resolved: true` memastikan notifikasi dikirim saat alert resolved
- Gunakan `watch` command untuk monitoring real-time
- ntfy.sh adalah public topic, semua orang bisa lihat. Untuk production gunakan topic yang private atau service lain
