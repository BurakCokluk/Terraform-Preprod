#!/bin/bash
set -e

# Template variables (injected by Terraform)
APP_SERVER_IP="${APP_SERVER_IP}"
MONITORING_SERVER_IP="${MONITORING_SERVER_IP}"

# Log all output
exec > >(tee -i /var/log/nginx-startup.log)
exec 2>&1

echo "[$(date)] Starting Nginx startup script..."
echo "[$(date)] APP_SERVER_IP=$APP_SERVER_IP"
echo "[$(date)] MONITORING_SERVER_IP=$MONITORING_SERVER_IP"

# Update system
apt-get update
apt-get install -y nginx curl

# Create Nginx configuration for reverse proxy
cat > /etc/nginx/sites-available/preprod-proxy << EOF
upstream app_server {
    server ${APP_SERVER_IP}:8000;
}

upstream grafana_server {
    server ${MONITORING_SERVER_IP}:3000;
}

server {
    listen 80 default_server;
    server_name _;

    # Increase proxy buffer sizes for Grafana OAuth
    proxy_buffer_size 128k;
    proxy_buffers 4 256k;
    proxy_busy_buffers_size 256k;

    # API endpoints - reverse proxy to FastAPI app
    location /api/ {
        proxy_pass http://app_server/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        
        # Important for FastAPI metrics
        proxy_redirect off;
    }

    # Grafana reverse proxy
    location /grafana/ {
        proxy_pass http://grafana_server/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $server_name;
        proxy_set_header X-Forwarded-Port $server_port;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        
        # Important for Grafana OAuth
        proxy_redirect http://localhost:3000/ /grafana/;
        proxy_redirect / /grafana/;
    }

    # Health check endpoint
    location /health {
        access_log off;
        return 200 "OK\n";
        add_header Content-Type text/plain;
    }
}
EOF

# Enable the site
ln -sf /etc/nginx/sites-available/preprod-proxy /etc/nginx/sites-enabled/preprod-proxy
rm -f /etc/nginx/sites-enabled/default

# Test Nginx configuration
nginx -t

# Start and enable Nginx
systemctl start nginx
systemctl enable nginx

echo "[$(date)] Nginx startup script completed!"
