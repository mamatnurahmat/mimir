#!/bin/bash

# Script untuk setup Mimir data source dan import dashboard Loki ke Grafana
# Usage: ./setup-mimir-datasource.sh [GRAFANA_URL] [MIMIR_URL] [ORG_ID]

set -e

# Default values
GRAFANA_URL="${1:-http://localhost:3000}"
MIMIR_URL="${2:-http://193.0.3.231:9009/prometheus}"
ORG_ID="${3:-demo}"
GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASSWORD="${GRAFANA_PASSWORD:-admin}"

echo "================================================"
echo "Setup Mimir Data Source di Grafana"
echo "================================================"
echo "Grafana URL: $GRAFANA_URL"
echo "Mimir URL: $MIMIR_URL"
echo "Org ID: $ORG_ID"
echo "================================================"
echo ""

# Function to check if Grafana is accessible
check_grafana() {
    echo "Checking Grafana availability..."
    if curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" "$GRAFANA_URL/api/health" > /dev/null; then
        echo "✓ Grafana is accessible"
        return 0
    else
        echo "✗ Cannot connect to Grafana at $GRAFANA_URL"
        return 1
    fi
}

# Function to check if Mimir is accessible
check_mimir() {
    echo "Checking Mimir availability..."
    if curl -s -H "X-Scope-OrgID: $ORG_ID" "$MIMIR_URL/api/v1/status/buildinfo" > /dev/null; then
        echo "✓ Mimir is accessible"
        return 0
    else
        echo "⚠ Warning: Cannot connect to Mimir at $MIMIR_URL"
        echo "  Continuing anyway..."
        return 0
    fi
}

# Function to create or update data source
setup_datasource() {
    echo ""
    echo "Setting up Mimir data source..."
    
    # Check if datasource already exists
    DATASOURCE_ID=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
        "$GRAFANA_URL/api/datasources/name/Mimir" | \
        grep -o '"id":[0-9]*' | grep -o '[0-9]*' || echo "")
    
    DATASOURCE_JSON='{
        "name": "Mimir",
        "type": "prometheus",
        "url": "'"$MIMIR_URL"'",
        "access": "proxy",
        "basicAuth": false,
        "isDefault": false,
        "jsonData": {
            "httpHeaderName1": "X-Scope-OrgID",
            "httpMethod": "POST"
        },
        "secureJsonData": {
            "httpHeaderValue1": "'"$ORG_ID"'"
        }
    }'
    
    if [ -n "$DATASOURCE_ID" ]; then
        echo "Data source 'Mimir' already exists (ID: $DATASOURCE_ID), updating..."
        RESPONSE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
            -X PUT \
            -H "Content-Type: application/json" \
            -d "$DATASOURCE_JSON" \
            "$GRAFANA_URL/api/datasources/$DATASOURCE_ID")
    else
        echo "Creating new data source 'Mimir'..."
        RESPONSE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
            -X POST \
            -H "Content-Type: application/json" \
            -d "$DATASOURCE_JSON" \
            "$GRAFANA_URL/api/datasources")
    fi
    
    if echo "$RESPONSE" | grep -q '"message":"Datasource\|"datasource"'; then
        echo "✓ Data source configured successfully"
        echo "$RESPONSE" | grep -o '"id":[0-9]*' | head -1
    else
        echo "✗ Error configuring data source:"
        echo "$RESPONSE"
        return 1
    fi
}

# Function to test data source
test_datasource() {
    echo ""
    echo "Testing Mimir data source connection..."
    
    # Get datasource UID
    DATASOURCE_UID=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
        "$GRAFANA_URL/api/datasources/name/Mimir" | \
        grep -o '"uid":"[^"]*"' | cut -d'"' -f4)
    
    if [ -z "$DATASOURCE_UID" ]; then
        echo "✗ Could not find data source UID"
        return 1
    fi
    
    RESPONSE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
        "$GRAFANA_URL/api/datasources/uid/$DATASOURCE_UID/health")
    
    if echo "$RESPONSE" | grep -q '"status":"OK"'; then
        echo "✓ Data source connection test passed"
    else
        echo "⚠ Data source connection test warning:"
        echo "$RESPONSE"
    fi
}

# Function to import dashboard
import_dashboard() {
    echo ""
    echo "Dashboard import options:"
    echo "1. Use existing loki-dash.yaml (needs conversion)"
    echo "2. Use converted loki-mimir-dashboard.json"
    echo "3. Skip dashboard import"
    echo ""
    read -p "Select option [1-3]: " OPTION
    
    case $OPTION in
        1)
            if [ -f "loki-dash.yaml" ]; then
                echo "⚠ File loki-dash.yaml is in JSON format but has .yaml extension"
                echo "Importing dashboard..."
                
                DASHBOARD_JSON=$(cat loki-dash.yaml | sed 's/"uid": "prometheus"/"uid": "'"$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" "$GRAFANA_URL/api/datasources/name/Mimir" | grep -o '"uid":"[^"]*"' | cut -d'"' -f4)"'"/g')
                
                IMPORT_JSON='{
                    "dashboard": '"$DASHBOARD_JSON"',
                    "overwrite": true,
                    "inputs": [],
                    "folderId": 0
                }'
                
                RESPONSE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
                    -X POST \
                    -H "Content-Type: application/json" \
                    -d "$IMPORT_JSON" \
                    "$GRAFANA_URL/api/dashboards/import")
                
                if echo "$RESPONSE" | grep -q '"slug"'; then
                    echo "✓ Dashboard imported successfully"
                    SLUG=$(echo "$RESPONSE" | grep -o '"slug":"[^"]*"' | cut -d'"' -f4)
                    echo "  View at: $GRAFANA_URL/d/$SLUG"
                else
                    echo "✗ Error importing dashboard:"
                    echo "$RESPONSE"
                fi
            else
                echo "✗ File loki-dash.yaml not found"
            fi
            ;;
        2)
            if [ -f "loki-mimir-dashboard.json" ]; then
                echo "Importing dashboard..."
                RESPONSE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
                    -X POST \
                    -H "Content-Type: application/json" \
                    -d @loki-mimir-dashboard.json \
                    "$GRAFANA_URL/api/dashboards/db")
                
                if echo "$RESPONSE" | grep -q '"slug"'; then
                    echo "✓ Dashboard imported successfully"
                    SLUG=$(echo "$RESPONSE" | grep -o '"slug":"[^"]*"' | cut -d'"' -f4)
                    echo "  View at: $GRAFANA_URL/d/$SLUG"
                else
                    echo "✗ Error importing dashboard:"
                    echo "$RESPONSE"
                fi
            else
                echo "✗ File loki-mimir-dashboard.json not found"
            fi
            ;;
        3)
            echo "Skipping dashboard import"
            ;;
        *)
            echo "Invalid option"
            ;;
    esac
}

# Main execution
echo "Step 1: Checking services..."
check_grafana || exit 1
check_mimir

echo ""
echo "Step 2: Setting up data source..."
setup_datasource || exit 1

echo ""
echo "Step 3: Testing connection..."
test_datasource

echo ""
echo "Step 4: Dashboard import (optional)..."
import_dashboard

echo ""
echo "================================================"
echo "Setup completed!"
echo "================================================"
echo ""
echo "Next steps:"
echo "1. Open Grafana: $GRAFANA_URL"
echo "2. Go to Configuration → Data Sources"
echo "3. Verify 'Mimir' data source is working"
echo "4. Test with query: up{job=~\"loki-.*\"}"
echo ""
echo "Tip: Update existing 'prometheus' datasource to use Mimir:"
echo "  URL: $MIMIR_URL"
echo "  Header: X-Scope-OrgID = $ORG_ID"
echo ""

