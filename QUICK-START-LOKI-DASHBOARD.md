# Quick Start: Dashboard Loki dengan Mimir Data Source

## 📋 Ringkasan

Anda memiliki dashboard Loki (`loki-dash.yaml`) yang perlu digunakan dengan Mimir sebagai data source. Ada **2 cara mudah** untuk melakukannya:

## 🚀 Cara 1: Update Data Source yang Ada (TERMUDAH)

Dashboard Anda sudah menggunakan datasource dengan nama `"uid": "prometheus"`. Yang perlu dilakukan adalah **update datasource "prometheus" di Grafana agar mengarah ke Mimir**.

### Langkah-langkah:

1. **Buka Grafana** → Configuration → Data Sources

2. **Cari datasource bernama "prometheus"** (atau buat baru jika belum ada)

3. **Update konfigurasi**:
   - **Name**: `prometheus`
   - **URL**: `http://193.0.3.231:9009/prometheus`
   - **Custom HTTP Headers**:
     - Header name: `X-Scope-OrgID`
     - Header value: `demo`

4. **Save & Test**

5. **Import dashboard**:
   ```bash
   # Rename file dulu (karena isi sebenarnya JSON)
   cd /home/ec2-user/mimir-2.17.1/docs/sources/mimir/get-started/play-with-grafana-mimir
   cp loki-dash.yaml loki-dash.json
   
   # Import via Grafana UI
   # - Buka Grafana → Dashboards → Import
   # - Upload file loki-dash.json
   # - Click Import
   ```

✅ **SELESAI!** Dashboard akan langsung bekerja dengan Mimir sebagai backend.

---

## 🔧 Cara 2: Gunakan Script Otomatis

Saya sudah membuat script untuk otomatis setup:

```bash
cd /home/ec2-user/mimir-2.17.1/docs/sources/mimir/get-started/play-with-grafana-mimir

# Jalankan script
./setup-mimir-datasource.sh

# Atau dengan custom parameters
./setup-mimir-datasource.sh http://localhost:3000 http://193.0.3.231:9009/prometheus demo
```

Script akan:
- ✓ Check koneksi ke Grafana dan Mimir
- ✓ Create/update data source "Mimir"
- ✓ Test koneksi
- ✓ (Optional) Import dashboard

---

## 🧪 Verifikasi Setup

### 1. Test Query di Grafana Explore

1. Buka Grafana → Explore
2. Pilih data source "prometheus" atau "Mimir"
3. Jalankan query:
   ```promql
   up{job=~"loki-.*"}
   ```

Jika berhasil, Anda akan melihat metrics dari Loki instances.

### 2. Test via API

```bash
# Test Mimir dengan org ID demo
curl -H "X-Scope-OrgID: demo" \
  "http://193.0.3.231:9009/prometheus/api/v1/query?query=up{job=~\"loki-.*\"}"
```

### 3. Check Dashboard

Buka dashboard yang sudah di-import dan pastikan semua panel menampilkan data.

---

## 📊 Dashboard Panels

Dashboard ini memonitor:

### Overview
- **Loki Read/Write/Backend Instances**: Jumlah instance yang up
- **Request Rate**: Request per second
- **Ingestion Rate**: Bytes per second yang masuk
- **Error Rate**: 5xx errors

### Ingestion
- **Ingestion Rate by Container**: Bytes received per container
- **Log Lines Ingestion Rate**: Lines per second
- **Active Streams**: Jumlah stream aktif
- **Discarded Samples**: Samples yang di-reject

### Query Performance
- **Query Request Rate**: QPS per route
- **Query Latency**: p50, p95, p99 latency
- **Query Bytes Processed**: Throughput query
- **Chunks Flushed**: Rate chunks ditulis ke storage

### Storage
- **Chunk Store Write Rate**: Bytes ditulis ke storage
- **BoltDB Shipper Operations**: Index operations
- **BoltDB Shipper Latency**: Storage latency
- **Memory Chunks**: Chunks di memory

### Resources
- **CPU Usage by Container**: CPU utilization
- **Memory Usage by Container**: Memory usage
- **Goroutines**: Number of goroutines
- **GC Rate**: Garbage collection rate

---

## 🔍 Troubleshooting

### ❌ Dashboard tidak menampilkan data

**Problem**: Panel kosong atau "No data"

**Solution**:
1. Check data source configuration:
   ```bash
   curl -u admin:admin http://localhost:3000/api/datasources/name/prometheus
   ```

2. Pastikan URL dan header benar:
   - URL harus: `http://193.0.3.231:9009/prometheus` (dengan `/prometheus`)
   - Header `X-Scope-OrgID` = `demo`

3. Test query manual di Explore

### ❌ Data source connection failed

**Problem**: "Bad Gateway" atau "Connection refused"

**Solution**:
1. Pastikan Mimir running:
   ```bash
   curl http://193.0.3.231:9009/ready
   ```

2. Check Mimir bisa diakses dari Grafana container:
   ```bash
   docker exec grafana curl http://193.0.3.231:9009/prometheus/api/v1/status/buildinfo
   ```

3. Jika Grafana di container, gunakan host network atau service name

### ❌ Metrics tidak ada di Mimir

**Problem**: Query return empty results

**Solution**:
1. Check Prometheus remote_write logs:
   ```bash
   # Cari log seperti yang Anda kirim sebelumnya
   grep "QueueManager" /var/log/prometheus.log
   ```

2. Pastikan `dataPending=0` dan `dataOutRate > 0`

3. Verify metrics masuk ke Mimir:
   ```bash
   curl -H "X-Scope-OrgID: demo" \
     "http://193.0.3.231:9009/prometheus/api/v1/label/__name__/values" | \
     grep loki
   ```

---

## 📝 Catatan Penting

### Tentang File `loki-dash.yaml`

File ini sebenarnya **JSON dengan ekstensi .yaml**. Isinya adalah Grafana dashboard JSON yang valid.

### Tentang Data Source UID

Dashboard menggunakan:
```json
"datasource": {
  "type": "prometheus",
  "uid": "prometheus"
}
```

Ini artinya dashboard mencari datasource dengan UID "prometheus". Anda bisa:
- Option A: Buat datasource baru dengan name "prometheus"
- Option B: Edit dashboard JSON, ganti semua `"uid": "prometheus"` dengan UID datasource Anda

### Mimir vs Prometheus API

Mimir **100% compatible** dengan Prometheus Query API. Semua PromQL queries yang bekerja di Prometheus akan bekerja di Mimir.

Endpoint mapping:
- Prometheus: `http://prometheus:9090/api/v1/query`
- Mimir: `http://mimir:9009/prometheus/api/v1/query`

Perbedaan: Mimir butuh header `X-Scope-OrgID` untuk multi-tenancy.

---

## 🎯 Summary

**Setup Anda saat ini**:
- ✅ Prometheus remote_write ke Mimir (org ID: demo)
- ✅ Metrics dari Loki masuk ke Prometheus
- ✅ Prometheus forward metrics ke Mimir
- ✅ Data rate: ~4600 samples/s, no pending data

**Yang perlu dilakukan**:
1. Update Grafana datasource URL ke Mimir
2. Add header `X-Scope-OrgID: demo`
3. Import dashboard `loki-dash.yaml`
4. Enjoy! 🎉

---

## 📚 Resources

- **Mimir Documentation**: https://grafana.com/docs/mimir/latest/
- **Prometheus Remote Write**: https://prometheus.io/docs/prometheus/latest/configuration/configuration/#remote_write
- **Grafana Provisioning**: https://grafana.com/docs/grafana/latest/administration/provisioning/

---

**Need help?** Lihat file `README-MIMIR-DASHBOARD.md` untuk dokumentasi lengkap.

