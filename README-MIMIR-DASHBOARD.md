# Cara Setup Dashboard Loki di Grafana dengan Mimir sebagai Data Source

## Persiapan

### 1. Setup Data Source Mimir di Grafana

Pertama, tambahkan Mimir sebagai data source di Grafana:

**Via Grafana UI:**
1. Buka Grafana → Configuration → Data Sources
2. Click "Add data source"
3. Pilih "Prometheus"
4. Isi konfigurasi:
   - **Name**: `Mimir` atau `mimir`
   - **URL**: `http://193.0.3.231:9009/prometheus`
   - **Custom HTTP Headers**: 
     - Header: `X-Scope-OrgID`
     - Value: `demo`
5. Click "Save & Test"

**Via API (Automated):**

```bash
curl -X POST http://admin:admin@localhost:3000/api/datasources \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Mimir",
    "type": "prometheus",
    "url": "http://193.0.3.231:9009/prometheus",
    "access": "proxy",
    "basicAuth": false,
    "jsonData": {
      "httpHeaderName1": "X-Scope-OrgID"
    },
    "secureJsonData": {
      "httpHeaderValue1": "demo"
    }
  }'
```

### 2. Import Dashboard

**Via Grafana UI:**
1. Copy isi file `loki-mimir-dashboard.json`
2. Buka Grafana → Dashboards → Import
3. Paste JSON atau upload file
4. Pilih data source "Mimir" yang sudah dibuat
5. Click "Import"

**Via API:**

```bash
# Import dashboard
curl -X POST http://admin:admin@localhost:3000/api/dashboards/db \
  -H "Content-Type: application/json" \
  -d @loki-mimir-dashboard.json
```

## Perubahan dari Dashboard Original

Dashboard ini telah dikonversi dengan perubahan berikut:

1. **Data Source Variable**: Menggunakan `${datasource}` variable sehingga bisa memilih data source secara dinamis
2. **Mimir Compatible**: Semua query tetap menggunakan PromQL karena Mimir compatible dengan Prometheus API
3. **Org ID**: Data source sudah dikonfigurasi dengan header `X-Scope-OrgID: demo`

## Verifikasi

Setelah import, pastikan:

1. **Data Source terkoneksi**: Check di Settings → Data Sources → Mimir → Test
2. **Metrics tersedia**: Jalankan query sederhana di Explore:
   ```promql
   up{job=~"loki-.*"}
   ```
3. **Dashboard menampilkan data**: Buka dashboard dan pastikan panel menampilkan metrics

## Query yang Digunakan

Dashboard ini memonitor metrics Loki yang disimpan di Mimir, termasuk:

- `up{job=~"loki-.*"}` - Status instance Loki
- `loki_request_duration_seconds_count` - Request rate
- `loki_distributor_bytes_received_total` - Ingestion rate
- `loki_ingester_memory_streams` - Active streams
- `loki_discarded_samples_total` - Discarded samples
- Dan lainnya...

## Troubleshooting

### Dashboard tidak menampilkan data

1. **Check Prometheus metrics di Mimir**:
   ```bash
   curl -H "X-Scope-OrgID: demo" \
     "http://193.0.3.231:9009/prometheus/api/v1/query?query=up{job=~\"loki-.*\"}"
   ```

2. **Pastikan Prometheus remote_write berjalan**:
   ```bash
   # Check Prometheus logs
   docker logs prometheus
   # atau
   journalctl -u prometheus -f
   ```

3. **Verify data source configuration**:
   - URL harus: `http://193.0.3.231:9009/prometheus` (dengan `/prometheus` path)
   - Header `X-Scope-OrgID` harus di-set ke `demo`

### Metrics tidak ada

Pastikan Prometheus sudah scrape Loki metrics dan mengirim ke Mimir:

```yaml
# File: prometheus.yaml
scrape_configs:
  - job_name: 'loki-read'
    static_configs:
      - targets: ['loki-read:3100']
  
  - job_name: 'loki-write'
    static_configs:
      - targets: ['loki-write:3100']

  - job_name: 'loki-backend'
    static_configs:
      - targets: ['loki-backend:3100']

remote_write:
  - url: http://193.0.3.231:9009/api/v1/push
    headers:
      X-Scope-OrgID: demo
```

## Dashboard Lengkap

Jika Anda ingin dashboard dengan semua panel (Ingestion, Query Performance, Storage, Resources), dashboard original sudah bisa digunakan langsung dengan Mimir! 

**Cara termudah:**

1. Pastikan data source "prometheus" di Grafana mengarah ke Mimir:
   - Name: `prometheus`
   - URL: `http://193.0.3.231:9009/prometheus`
   - Header: `X-Scope-OrgID: demo`

2. Import file `loki-dash.yaml` (rename ke .json dulu) langsung ke Grafana

Dashboard akan otomatis menggunakan data source "prometheus" yang sudah dikonfigurasi dengan Mimir!

