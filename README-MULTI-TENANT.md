# Mimir Multi-Tenant Setup - QOIN

Dokumentasi setup Grafana Mimir dengan multi-tenant untuk QOIN Infrastructure.

## 📋 Daftar Isi

- [Overview](#overview)
- [Tenant/Organisasi](#tenantorganisasi)
- [Arsitektur](#arsitektur)
- [Instalasi](#instalasi)
- [Verifikasi](#verifikasi)
- [Penggunaan](#penggunaan)
- [Troubleshooting](#troubleshooting)

## Overview

Setup ini menggunakan Grafana Mimir sebagai long-term storage untuk metrics dengan support multi-tenant. Semua service dikonfigurasi menggunakan timezone **Asia/Jakarta (WIB)**.

### Komponen Utama

- **Grafana Mimir** (3 replicas): Time-series database untuk metrics
- **Grafana**: Dashboard dan visualization
- **Prometheus** (3 instances): Scraping dan remote write per tenant
- **MinIO**: Object storage backend untuk Mimir
- **Nginx**: Load balancer untuk Mimir cluster

## Tenant/Organisasi

Setup ini mendukung 3 tenant/organisasi:

| Tenant | Prometheus Service | Deskripsi |
|--------|-------------------|-----------|
| `demo` | `prometheus` | Demo environment (default) |
| `general-qoin` | `prometheus-general-qoin` | General QOIN environment |
| `production-qoin` | `prometheus-production-qoin` | Production QOIN environment |

Setiap tenant memiliki:
- ✅ Isolated metrics storage
- ✅ Dedicated Prometheus instance
- ✅ Independent configuration
- ✅ Timezone: Asia/Jakarta

## Arsitektur

```
┌─────────────────────────────────────────────────────────────┐
│                         Grafana                              │
│                    (Port 9000:3000)                          │
│                    TZ: Asia/Jakarta                          │
└─────────────────────┬───────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────┐
│                    Load Balancer (Nginx)                     │
│                      (Port 9009:9009)                        │
│                    TZ: Asia/Jakarta                          │
└──────────┬──────────────────────┬───────────────────────────┘
           │                      │
           ▼                      ▼
┌──────────────────┐   ┌──────────────────┐   ┌──────────────┐
│    Mimir-1       │   │    Mimir-2       │   │   Mimir-3    │
│  TZ: Asia/Jakarta│   │  TZ: Asia/Jakarta│   │TZ:Asia/Jakarta│
└──────────────────┘   └──────────────────┘   └──────────────┘
           │                      │                   │
           └──────────┬───────────┴───────────────────┘
                      ▼
           ┌─────────────────────┐
           │    MinIO (S3)       │
           │  TZ: Asia/Jakarta   │
           └─────────────────────┘

Prometheus Instances (semua TZ: Asia/Jakarta):
├── prometheus (demo)
├── prometheus-general-qoin
└── prometheus-production-qoin
```

## Instalasi

### Prerequisite

- Docker
- Docker Compose
- Minimal 4GB RAM available
- Port 9000 dan 9009 tersedia

### Langkah-langkah

1. **Clone repository** (jika belum):
```bash
cd /home/ec2-user/mimir
```

2. **Pastikan semua file konfigurasi ada**:
```bash
ls -la config/
# Harus ada:
# - mimir.yaml
# - prometheus.yaml
# - prometheus-general-qoin.yaml
# - prometheus-production-qoin.yaml
# - grafana-provisioning-dashboards.yaml
# - grafana-provisioning-datasources.yaml
# - nginx.conf
# - alertmanager-fallback-config.yaml
```

3. **Start semua services**:
```bash
docker-compose up -d
```

4. **Tunggu semua container ready** (~30 detik):
```bash
docker-compose ps
```

5. **Verifikasi timezone**:
```bash
# Cek timezone di salah satu container
docker exec mimir-mimir-1-1 date
# Output harus menunjukkan WIB atau +07
```

## Verifikasi

### Menggunakan Script Otomatis

Jalankan script verifikasi yang sudah disediakan:

```bash
./verify-orgs.sh
```

Script ini akan:
- ✅ Cek koneksi ke Mimir
- ✅ Verifikasi timezone di semua container
- ✅ Test query API untuk setiap tenant
- ✅ Test write API untuk setiap tenant
- ✅ Tampilkan ringkasan dan contoh penggunaan

### Verifikasi Manual

#### 1. Cek Service Health

```bash
# Cek semua container berjalan
docker-compose ps

# Cek Mimir ready
curl http://localhost:9009/ready

# Cek Grafana ready
curl http://localhost:9000/api/health
```

#### 2. Test Query per Tenant

**Demo:**
```bash
curl -H 'X-Scope-OrgID: demo' \
  'http://localhost:9009/prometheus/api/v1/query?query=up'
```

**General QOIN:**
```bash
curl -H 'X-Scope-OrgID: general-qoin' \
  'http://localhost:9009/prometheus/api/v1/query?query=up'
```

**Production QOIN:**
```bash
curl -H 'X-Scope-OrgID: production-qoin' \
  'http://localhost:9009/prometheus/api/v1/query?query=up'
```

#### 3. Test Write Metrics

```bash
# Push test metric ke general-qoin
echo 'test_metric{environment="general"} 42' | curl -X POST \
  -H 'X-Scope-OrgID: general-qoin' \
  -H 'Content-Type: text/plain' \
  --data-binary @- \
  http://localhost:9009/api/v1/push

# Verifikasi metric tersimpan
curl -H 'X-Scope-OrgID: general-qoin' \
  'http://localhost:9009/prometheus/api/v1/query?query=test_metric'
```

## Penggunaan

### Akses Grafana

1. Buka browser: http://localhost:9000
2. Login otomatis (anonymous auth enabled)
3. Pilih data source: **Mimir**

### Query Metrics per Tenant

Di Grafana, untuk melihat metrics specific tenant:

1. Go to **Explore**
2. Pilih data source **Mimir**
3. Di bagian **HTTP Headers**, tambahkan:
   - Header: `X-Scope-OrgID`
   - Value: `demo` atau `general-qoin` atau `production-qoin`
4. Masukkan PromQL query, contoh: `up`

### Remote Write dari Prometheus Eksternal

Jika Anda punya Prometheus instance lain yang ingin menulis ke Mimir:

```yaml
# prometheus.yml
remote_write:
  - url: http://localhost:9009/api/v1/push
    headers:
      X-Scope-OrgID: general-qoin  # Ganti sesuai tenant
```

### API Endpoints

| Endpoint | Method | Deskripsi |
|----------|--------|-----------|
| `/prometheus/api/v1/query` | GET | Query metrics (PromQL) |
| `/prometheus/api/v1/query_range` | GET | Query metrics dengan time range |
| `/prometheus/api/v1/series` | GET | List series |
| `/prometheus/api/v1/labels` | GET | List label names |
| `/api/v1/push` | POST | Push metrics (remote write) |
| `/ready` | GET | Health check |

**Note:** Semua endpoint (kecuali `/ready`) memerlukan header `X-Scope-OrgID`.

## Troubleshooting

### Container tidak start

```bash
# Cek logs
docker-compose logs mimir-1
docker-compose logs prometheus

# Restart
docker-compose restart
```

### Metrics tidak muncul

```bash
# Cek prometheus scraping
docker-compose logs prometheus-general-qoin

# Cek Mimir ingestion
docker-compose logs mimir-1 | grep general-qoin

# Pastikan remote write berfungsi
curl -H 'X-Scope-OrgID: general-qoin' \
  'http://localhost:9009/prometheus/api/v1/label/__name__/values'
```

### Timezone tidak sesuai

```bash
# Verifikasi TZ di container
for service in mimir-1 mimir-2 mimir-3; do
  echo "$service:"
  docker exec mimir-${service}-1 date
done

# Jika salah, rebuild container
docker-compose down
docker-compose up -d
```

### Port sudah digunakan

Jika port 9000 atau 9009 sudah digunakan, edit `docker-compose.yml`:

```yaml
# Contoh: ganti port Grafana
grafana:
  ports:
    - 9001:3000  # Ganti 9000 jadi 9001
```

### Disk penuh

Mimir menyimpan data di volumes. Untuk clean up:

```bash
# Lihat ukuran volumes
docker system df -v

# Hapus data (HATI-HATI: akan hilang semua metrics!)
docker-compose down -v

# Start ulang
docker-compose up -d
```

## Maintenance

### Backup Data

```bash
# Backup MinIO data (object storage)
docker run --rm -v mimir_minio-data:/data -v $(pwd)/backup:/backup \
  alpine tar czf /backup/minio-backup-$(date +%Y%m%d).tar.gz /data

# Backup Mimir local data
docker run --rm -v mimir_mimir-1-data:/data -v $(pwd)/backup:/backup \
  alpine tar czf /backup/mimir-1-backup-$(date +%Y%m%d).tar.gz /data
```

### Update Images

```bash
# Pull latest images
docker-compose pull

# Recreate containers
docker-compose up -d
```

### Monitoring

```bash
# Lihat resource usage
docker stats

# Cek logs real-time
docker-compose logs -f mimir-1

# Export metrics dari Mimir itself
curl http://localhost:9009/metrics
```

## File-file Penting

```
mimir/
├── docker-compose.yml                    # Main orchestration
├── verify-orgs.sh                        # Script verifikasi
├── README-MULTI-TENANT.md               # Dokumentasi ini
└── config/
    ├── mimir.yaml                       # Mimir config
    ├── prometheus.yaml                  # Prometheus demo
    ├── prometheus-general-qoin.yaml     # Prometheus general-qoin
    ├── prometheus-production-qoin.yaml  # Prometheus production-qoin
    ├── nginx.conf                       # Load balancer config
    ├── grafana-provisioning-*.yaml      # Grafana datasources/dashboards
    └── alertmanager-fallback-config.yaml # Alertmanager config
```

## Kontak & Support

Untuk pertanyaan atau issues terkait setup ini:
- Check logs: `docker-compose logs`
- Run verification: `./verify-orgs.sh`
- Grafana documentation: https://grafana.com/docs/mimir/
- Prometheus documentation: https://prometheus.io/docs/

---

**Timezone:** Asia/Jakarta (WIB)  
**Last Updated:** 2025-10-22  
**Version:** 1.0

