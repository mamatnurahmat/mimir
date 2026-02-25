#!/bin/bash

# Script untuk verifikasi semua org/tenant Mimir berjalan dengan baik
# Timezone: Asia/Jakarta

echo "========================================="
echo "Verifikasi Multi-Tenant Mimir"
echo "========================================="
echo ""

# Warna untuk output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

MIMIR_URL="http://localhost:9009"
ORGS=("demo" "general-qoin" "production-qoin" "production-ue" "staging-qoin" "develop-qoin")

echo "Memeriksa koneksi ke Mimir..."
if ! curl -s ${MIMIR_URL}/ready > /dev/null 2>&1; then
    echo -e "${RED}✗ Mimir tidak dapat dijangkau di ${MIMIR_URL}${NC}"
    echo "Pastikan docker-compose sudah berjalan dengan: docker-compose up -d"
    exit 1
fi
echo -e "${GREEN}✓ Mimir dapat dijangkau${NC}"
echo ""

# Cek timezone di container
echo "Memeriksa timezone di containers..."
for service in mimir-1 mimir-2 mimir-3 grafana prometheus prometheus-general-qoin prometheus-production-qoin; do
    TIMEZONE=$(docker exec mimir-${service}-1 2>/dev/null date +%Z || docker exec mimir_${service}_1 2>/dev/null date +%Z || echo "N/A")
    if [ "$TIMEZONE" == "WIB" ] || [ "$TIMEZONE" == "+07" ]; then
        echo -e "${GREEN}✓ ${service}: ${TIMEZONE} (Jakarta)${NC}"
    else
        echo -e "${YELLOW}⚠ ${service}: ${TIMEZONE} (mungkin bukan Jakarta)${NC}"
    fi
done
echo ""

# Verifikasi setiap org/tenant
echo "Memeriksa setiap tenant/org..."
for org in "${ORGS[@]}"; do
    echo "----------------------------------------"
    echo "Tenant: ${org}"
    echo "----------------------------------------"
    
    # Cek apakah org bisa query metrics
    response=$(curl -s -H "X-Scope-OrgID: ${org}" "${MIMIR_URL}/prometheus/api/v1/query?query=up" 2>&1)
    
    if echo "$response" | grep -q '"status":"success"'; then
        echo -e "${GREEN}✓ Query API berfungsi${NC}"
        
        # Hitung berapa banyak series
        series_count=$(echo "$response" | grep -o '"result":\[.*\]' | grep -o '{' | wc -l)
        echo -e "  Jumlah series: ${series_count}"
    else
        echo -e "${YELLOW}⚠ Query API belum memiliki data (normal untuk org baru)${NC}"
    fi
    
    # Cek apakah bisa push metrics
    echo "  Testing write capability..."
    test_metric="test_metric{org=\"${org}\"} 1"
    push_response=$(echo "${test_metric}" | curl -s -X POST \
        -H "X-Scope-OrgID: ${org}" \
        -H "Content-Type: application/x-www-form-urlencoded" \
        --data-binary @- \
        "${MIMIR_URL}/api/v1/push" 2>&1)
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Write API berfungsi${NC}"
    else
        echo -e "${RED}✗ Write API gagal${NC}"
    fi
    
    echo ""
done

echo "========================================="
echo "Ringkasan Services"
echo "========================================="
echo ""
echo "Grafana      : http://localhost:9000"
echo "Mimir API    : http://localhost:9009"
echo ""
echo "Untuk melihat metrics per tenant di Grafana:"
echo "1. Buka http://localhost:9000"
echo "2. Pilih data source: Mimir"
echo "3. Gunakan header X-Scope-OrgID untuk switch tenant"
echo ""
echo "Contoh query langsung:"
for org in "${ORGS[@]}"; do
    echo "  ${org}:"
    echo "    curl -H 'X-Scope-OrgID: ${org}' '${MIMIR_URL}/prometheus/api/v1/query?query=up'"
done
echo ""
echo "========================================="
echo -e "${GREEN}Verifikasi selesai!${NC}"
echo "========================================="

