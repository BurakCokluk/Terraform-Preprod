#!/bin/bash
set -e

# Log all output
exec > >(tee -i /var/log/monitoring-startup.log)
exec 2>&1

echo "[$(date)] Starting monitoring stack startup script..."

# Update system
apt-get update
apt-get install -y docker.io docker-compose curl git jq

# Add ubuntu user to docker group
usermod -aG docker ubuntu

# Start Docker daemon
systemctl start docker
systemctl enable docker

# Create monitoring directory
mkdir -p /opt/monitoring
cd /opt/monitoring

# Create directories for persistent volumes
mkdir -p prometheus/data grafana/provisioning/datasources grafana/provisioning/dashboards loki

# Create Prometheus configuration
cat > prometheus/prometheus.yml << EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s
  external_labels:
    environment: 'preprod'

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'fastapi-app'
    static_configs:
      - targets: ['${APP_SERVER_IP}:8000']
    metrics_path: '/metrics'
    scrape_interval: 10s

  # Grafana self-monitoring
  - job_name: 'grafana'
    static_configs:
      - targets: ['localhost:3000']
    metrics_path: '/metrics'
    scrape_interval: 30s
EOF

# Create Loki configuration
cat > loki/loki-config.yml << EOF
auth_enabled: false

ingester:
  chunk_idle_period: 3m
  max_chunk_age: 1h
  max_streams_per_user: 10000
  chunk_retain_period: 1m
  max_retention_period: 200h
  lifecycler:
    ring:
      kvstore:
        store: inmemory
      replication_factor: 1

limits_config:
  enforce_metric_name: false
  reject_old_samples: true
  reject_old_samples_max_age: 168h

schema_config:
  configs:
    - from: 2020-10-24
      store: boltdb-shipper
      object_store: filesystem
      schema:
        version: v11
        index:
          prefix: index_
          period: 24h

storage_config:
  boltdb_shipper:
    active_index_directory: /loki/boltdb-shipper-active
    cache_location: /loki/boltdb-shipper-cache
  filesystem:
    directory: /loki/chunks

chunk_store_config:
  max_look_back_period: 0s

table_manager:
  retention_deletes_enabled: false
EOF

# Create Grafana datasource configuration
cat > grafana/provisioning/datasources/prometheus.yml << EOF
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: true

  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
    editable: true
EOF

# Create Grafana dashboard provisioning
cat > grafana/provisioning/dashboards/provisioning.yml << EOF
apiVersion: 1

providers:
  - name: 'default'
    orgId: 1
    folder: ''
    type: file
    disableDeletion: false
    editable: true
    options:
      path: /etc/grafana/provisioning/dashboards
EOF

# Create a simple Grafana dashboard
cat > grafana/provisioning/dashboards/preprod-dashboard.json << EOF
{
  "annotations": {
    "list": [
      {
        "builtIn": 1,
        "datasource": "-- Grafana --",
        "enable": true,
        "hide": true,
        "iconColor": "rgba(0, 211, 255, 1)",
        "name": "Annotations & Alerts",
        "type": "dashboard"
      }
    ]
  },
  "editable": true,
  "gnetId": null,
  "graphTooltip": 0,
  "id": null,
  "links": [],
  "panels": [
    {
      "datasource": "Prometheus",
      "fieldConfig": {
        "defaults": {
          "color": {
            "mode": "palette-classic"
          },
          "custom": {
            "axisLabel": "",
            "axisPlacement": "auto",
            "barAlignment": 0,
            "drawStyle": "line",
            "fillOpacity": 0,
            "gradientMode": "none",
            "hideFrom": {
              "tooltip": false,
              "viz": false,
              "legend": false
            },
            "lineInterpolation": "linear",
            "lineWidth": 1,
            "pointSize": 5,
            "scaleDistribution": {
              "type": "linear"
            },
            "showPoints": "auto",
            "spanNulls": false,
            "stacking": {
              "group": "A",
              "mode": "none"
            },
            "thresholdsStyle": {
              "mode": "off"
            }
          },
          "mappings": [],
          "thresholds": {
            "mode": "absolute",
            "steps": [
              {
                "color": "green",
                "value": null
              },
              {
                "color": "red",
                "value": 80
              }
            ]
          }
        },
        "overrides": []
      },
      "gridPos": {
        "h": 8,
        "w": 12,
        "x": 0,
        "y": 0
      },
      "id": 2,
      "options": {
        "tooltip": {
          "mode": "single"
        },
        "legend": {
          "calcs": [],
          "displayMode": "list",
          "placement": "bottom"
        }
      },
      "targets": [
        {
          "expr": "rate(app_requests_total[5m])",
          "refId": "A"
        }
      ],
      "title": "Request Rate (per minute)",
      "type": "timeseries"
    },
    {
      "datasource": "Prometheus",
      "fieldConfig": {
        "defaults": {
          "color": {
            "mode": "thresholds"
          },
          "mappings": [],
          "thresholds": {
            "mode": "absolute",
            "steps": [
              {
                "color": "green",
                "value": null
              },
              {
                "color": "yellow",
                "value": 500
              },
              {
                "color": "red",
                "value": 1000
              }
            ]
          }
        },
        "overrides": []
      },
      "gridPos": {
        "h": 8,
        "w": 12,
        "x": 12,
        "y": 0
      },
      "id": 3,
      "options": {
        "colorMode": "background",
        "graphMode": "none",
        "justifyMode": "center",
        "orientation": "auto",
        "reduceOptions": {
          "values": false,
          "calcs": [
            "lastNotNull"
          ],
          "fields": ""
        },
        "text": {},
        "textMode": "auto"
      },
      "pluginVersion": "8.0.0",
      "targets": [
        {
          "expr": "increase(app_requests_total[5m])",
          "refId": "A"
        }
      ],
      "title": "Total Requests (5m)",
      "type": "stat"
    }
  ],
  "refresh": "10s",
  "schemaVersion": 27,
  "style": "dark",
  "tags": ["preprod", "monitoring"],
  "templating": {
    "list": []
  },
  "time": {
    "from": "now-6h",
    "to": "now"
  },
  "timepicker": {},
  "timezone": "",
  "title": "PreProd Monitoring Dashboard",
  "uid": "preprod-dash",
  "version": 1
}
EOF

# Create docker-compose.yml with Google OAuth configuration
cat > docker-compose.yml << EOF
version: '3.8'

services:
  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prometheus_data:/prometheus
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.path=/prometheus'
    restart: unless-stopped
    networks:
      - monitoring

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3000:3000"
    environment:
      # Google OAuth Configuration
      GF_AUTH_GOOGLE_ENABLED: "true"
      GF_AUTH_GOOGLE_CLIENT_ID: "${GRAFANA_CLIENT_ID}"
      GF_AUTH_GOOGLE_CLIENT_SECRET: "${GRAFANA_CLIENT_SECRET}"
      GF_AUTH_GOOGLE_ALLOW_SIGN_UP: "true"
      GF_AUTH_GOOGLE_SCOPES: "https://www.googleapis.com/auth/userinfo.profile https://www.googleapis.com/auth/userinfo.email"
      GF_AUTH_GOOGLE_AUTH_URL: "https://accounts.google.com/o/oauth2/v2/auth"
      GF_AUTH_GOOGLE_TOKEN_URL: "https://oauth2.googleapis.com/token"
      GF_AUTH_GOOGLE_ALLOWED_DOMAINS: ""
      
      # Server Configuration  
      GF_SERVER_ROOT_URL: "http://${NGINX_PUBLIC_IP}/grafana/"
      GF_SERVER_SERVE_FROM_SUB_PATH: "true"
      
      # Admin user (change in production!)
      GF_SECURITY_ADMIN_PASSWORD: "admin123"
      GF_SECURITY_ADMIN_USER: "admin"
      
      # Security
      GF_SECURITY_COOKIE_SAMESITE: "Lax"
      
      # Disable signup for non-OAuth users
      GF_USERS_ALLOW_SIGN_UP: "false"
    volumes:
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
      - grafana_data:/var/lib/grafana
    restart: unless-stopped
    networks:
      - monitoring
    depends_on:
      - prometheus

  loki:
    image: grafana/loki:latest
    container_name: loki
    ports:
      - "3100:3100"
    volumes:
      - ./loki/loki-config.yml:/etc/loki/local-config.yaml:ro
      - loki_data:/loki
    command: -config.file=/etc/loki/local-config.yaml
    restart: unless-stopped
    networks:
      - monitoring

networks:
  monitoring:
    driver: bridge

volumes:
  prometheus_data:
    driver: local
  grafana_data:
    driver: local
  loki_data:
    driver: local
EOF

# Replace placeholder variables with actual values
sed -i 's|GRAFANA_GOOGLE_CLIENT_ID|GRAFANA_GOOGLE_CLIENT_ID_PLACEHOLDER|g' docker-compose.yml
sed -i 's|GRAFANA_GOOGLE_CLIENT_SECRET|GRAFANA_GOOGLE_CLIENT_SECRET_PLACEHOLDER|g' docker-compose.yml
sed -i 's|NGINX_PUBLIC_IP|NGINX_PUBLIC_IP_PLACEHOLDER|g' docker-compose.yml
sed -i 's|APP_SERVER_IP|APP_SERVER_IP_PLACEHOLDER|g' prometheus/prometheus.yml

# Create a script to update environment variables at runtime
cat > /opt/monitoring/update-config.sh << BASHEOF
#!/bin/bash
set -e

GRAFANA_CLIENT_ID="$1"
GRAFANA_CLIENT_SECRET="$2"
NGINX_IP="$3"
APP_SERVER_IP="$4"

echo "[$(date)] Updating Grafana OAuth configuration..."
sed -i "s|GRAFANA_GOOGLE_CLIENT_ID_PLACEHOLDER|${GRAFANA_CLIENT_ID}|g" docker-compose.yml
sed -i "s|GRAFANA_GOOGLE_CLIENT_SECRET_PLACEHOLDER|${GRAFANA_CLIENT_SECRET}|g" docker-compose.yml
sed -i "s|NGINX_PUBLIC_IP_PLACEHOLDER|${NGINX_PUBLIC_IP}|g" docker-compose.yml
sed -i "s|APP_SERVER_IP_PLACEHOLDER|${APP_SERVER_IP}|g" prometheus/prometheus.yml

echo "[$(date)] Configuration updated. Starting services..."
docker-compose down
docker-compose up -d

echo "[$(date)] Monitoring stack is running!"
docker-compose ps
BASHEOF

chmod +x /opt/monitoring/update-config.sh

# Call the update script with Terraform-injected values
cd /opt/monitoring
/opt/monitoring/update-config.sh "${GRAFANA_CLIENT_ID}" "${GRAFANA_CLIENT_SECRET}" "${NGINX_PUBLIC_IP}" "${APP_SERVER_IP}"

echo "[$(date)] Monitoring startup script completed!"
echo "[$(date)] Docker Compose services are running!"
