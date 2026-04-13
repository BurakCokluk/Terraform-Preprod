#!/bin/bash

# Renk tanımlamaları
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color
BLUE='\033[0;34m'

PUBLIC_IP="34.12.81.229"
APP_PRIVATE_IP="10.0.2.2"
MONITORING_PRIVATE_IP="10.0.2.3"

echo -e "${BLUE}==================================================${NC}"
echo -e "${BLUE}🔍 GCP PREPROD INFRASTRUCTURE HEALTH CHECK${NC}"
echo -e "${BLUE}==================================================${NC}"

# 1. NGINX & ENTRY POINTS (Public)
echo -e "\n${BLUE}1️⃣ Testing Public Endpoints (via Nginx)${NC}"

# Health Check
if curl -s --head  --request GET http://$PUBLIC_IP/health | grep "200 OK" > /dev/null; then
    echo -e "[${GREEN}OK${NC}] Nginx Health Endpoint: http://$PUBLIC_IP/health"
else
    echo -e "[${RED}FAIL${NC}] Nginx Health Endpoint"
fi

# API Endpoint
if curl -s http://$PUBLIC_IP/api/ | grep "FastAPI" > /dev/null; then
    echo -e "[${GREEN}OK${NC}] FastAPI App: http://$PUBLIC_IP/api/"
else
    echo -e "[${RED}FAIL${NC}] FastAPI App (Check Docker on App Server)"
fi

# Grafana Endpoint
if curl -s -L http://$PUBLIC_IP/grafana/login | grep "Grafana" > /dev/null; then
    echo -e "[${GREEN}OK${NC}] Grafana UI: http://$PUBLIC_IP/grafana/"
else
    echo -e "[${RED}FAIL${NC}] Grafana UI (Check Subpath/Redirects)"
fi

# 2. INTERNAL SERVICES (Private)
echo -e "\n${BLUE}2️⃣ Testing Internal Stack (Backend Connectivity)${NC}"

# Loki Check (via Nginx if proxied, or we assume it's up if Grafana is up)
echo -e "${BLUE}Checking internal metrics ports...${NC}"
# Not: Public IP üzerinden bu portlara erişim kapalı olmalı (Security Rule)
# Bu yüzden sadece portun kapalı olduğunu teyit ediyoruz (Güvenlik Check)
if ! curl -s --connect-timeout 2 http://$PUBLIC_IP:3100 > /dev/null; then
    echo -e "[${GREEN}SECURE${NC}] Loki Port 3100 is not exposed to public."
else
    echo -e "[${RED}WARN${NC}] Loki Port 3100 is OPEN to public! Check Firewall."
fi

echo -e "\n${BLUE}==================================================${NC}"
echo -e "${GREEN}Check Complete!${NC}"
