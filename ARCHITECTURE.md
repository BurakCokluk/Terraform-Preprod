# 🏗️ Architecture Diagrams

## Network Architecture (ASCII)

```
┌──────────────────────────────────────────────────────────────────────────┐
│                            INTERNET (0.0.0.0/0)                         │
│                           (Users, External Services)                     │
└───────────────────────────────────┬──────────────────────────────────────┘
                                    │
                        ┌───────────▼──────────────┐
                        │   GCP Cloud Firewall    │
                        │  Rules:                 │
                        │  • 80, 443: dmz-proxy   │
                        │  • 22: all sources      │
                        │  • internal: tags       │
                        └───────────┬──────────────┘
                                    │
        ┌───────────────────────────┴───────────────────────────┐
        │                                                       │
        │       ┌─────────────────────────────────────────┐    │
        │       │       Custom VPC: vpc-preprod          │    │
        │       │       CIDR: 10.0.0.0/16 (Regional)     │    │
        │       │                                         │    │
        │   ┌───┴───────────────────────────┬────────────┘    │
        │   │                               │                 │
        │   │                          ┌────▼──────────┐      │
        │   │                          │  Cloud Router │      │
        │   │                          └───────┬───────┘      │
        │   │                                  │              │
        │   │                          ┌───────▼────────┐     │
        │   │                          │  Cloud NAT     │     │
        │   │                          │  (Private egr) │     │
        │   │                          └────────────────┘     │
        │   │                                                 │
        │   │  ┌──────────────────────────────────────────┐  │
        │   │  │   PUBLIC SUBNET (DMZ)                    │  │
        │   │  │   subnet-public                          │  │
        │   │  │   CIDR: 10.0.1.0/24                      │  │
        │   │  │   Zone: europe-west4-a                   │  │
        │   │  │                                          │  │
        │   │  │  ┌────────────────────────────────────┐ │  │
        │   │  │  │  nginx-proxy-preprod               │ │  │
        │   │  │  │ ┌──────────────────────────────┐   │ │  │
        │   │  │  │ │ Nginx Reverse Proxy         │   │ │  │
        │   │  │  │ │ - Listen: 80, 443         │   │ │  │
        │   │  │  │ │ - /api → App (8000)       │   │ │  │
        │   │  │  │ │ - /grafana → Mon (3000)   │   │ │  │
        │   │  │  │ │ - OAuth redirect handler  │   │ │  │
        │   │  │  │ └──────────────────────────────┘   │ │  │
        │   │  │  │ OS: Ubuntu 22.04 LTS              │ │  │
        │   │  │  │ Type: e2-micro                    │ │  │
        │   │  │  │ External IP: ✓ YES (Static)       │ │  │
        │   │  │  │ Tags: dmz-proxy, web               │ │  │
        │   │  │  └────────────────────────────────────┘ │  │
        │   │  │         ▲              ▲                 │  │
        │   │  │         │              │                 │  │
        │   │  └─────────┼──────────────┼─────────────────┘  │
        │   │            │              │                    │
        │   │  ┌─────────▼──────────────▼──────────────────┐ │
        │   │  │   PRIVATE SUBNET (Internal)              │ │
        │   │  │   subnet-private                         │ │
        │   │  │   CIDR: 10.0.2.0/24                      │ │
        │   │  │   Zone: europe-west4-a                   │ │
        │   │  │   Access: Cloud NAT only (no public IP)  │ │
        │   │  │                                          │ │
        │   │  │  ┌──────────────────┐ ┌──────────────┐  │ │
        │   │  │  │ app-server-      │ │  monitoring- │  │ │
        │   │  │  │ preprod          │ │  server-     │  │ │
        │   │  │  │ ┌──────────────┐ │ │  preprod     │  │ │
        │   │  │  │ │  FastAPI     │ │ │ ┌──────────┐ │  │ │
        │   │  │  │ │  App         │ │ │ │Prometheus│ │  │ │
        │   │  │  │ │ :8000        │ │ │ │ :9090    │ │  │ │
        │   │  │  │ │              │ │ │ │          │ │  │ │
        │   │  │  │ │ • Python3.10 │ │ │ │ Grafana  │ │  │ │
        │   │  │  │ │ • Uvicorn    │ │ │ │ :3000    │ │  │ │
        │   │  │  │ │ • Metrics    │ │ │ │ (OAuth)  │ │  │ │
        │   │  │  │ │ • Sim errors │ │ │ │          │ │  │ │
        │   │  │  │ │ • Sim delays │ │ │ │ Loki     │ │  │ │
        │   │  │  │ │              │ │ │ │ :3100    │ │  │ │
        │   │  │  │ └──────────────┘ │ │ │ (Logs)   │ │  │ │
        │   │  │  │ OS: Ubuntu 22.04 │ │ │ (Docker) │ │  │ │
        │   │  │  │ Type: e2-medium  │ │ │          │ │  │ │
        │   │  │  │ External IP: ✗   │ │ │ OS:Ubun. │ │  │ │
        │   │  │  │ Tags:            │ │ │ Type:e2- │ │  │ │
        │   │  │  │  internal-server │ │ │ medium   │ │  │ │
        │   │  │  │  api             │ │ │ External │ │  │ │
        │   │  │  └──────────────────┘ │ │ IP: ✗    │ │  │ │
        │   │  │                        │ │ Tags:    │ │  │ │
        │   │  │    (via Cloud NAT)     │ │ internal │ │  │ │
        │   │  │                        │ │ monitor  │ │  │ │
        │   │  │                        │ └──────────┘ │  │ │
        │   │  │                        │              │  │ │
        │   │  │                        │  (via Cloud) │  │ │
        │   │  └────────────────────────┴──────────────┘  │ │
        │   └──────────────────────────────────────────────┘ │
        │                                                     │
        └─────────────────────────────────────────────────────┘

Legend:
✓ = Has external IP
✗ = No external IP (uses Cloud NAT)
```

---

## Traffic Flow Diagram

```
Internet User
      │
      │ HTTPS/HTTP
      ▼
┌─────────────────────────┐
│  Nginx Proxy            │
│  (Public IP: 1.2.3.4)   │
├─────────────────────────┤
│ Port 80/443             │
└─────┬─────────┬─────────┘
      │         │
      │ /api    │ /grafana
      ▼         ▼
┌──────────┐ ┌──────────────┐
│   App    │ │  Monitoring  │
│ :8000    │ │  Stack       │
│ FastAPI  │ │  :3000       │
│ Metrics  │ │  Prometheus  │
│ Error    │ │  Loki        │
│ Sim      │ │  Grafana     │
└──────────┘ └──────────────┘
      │             │
      │             │
      ▼             ▼
 Prometheus   User (OAuth)
  Scrapes     - Google Login
 /metrics     - Dashboard
              - Alerts
```

---

## Mermaid Diagram: System Architecture

```mermaid
graph TB
    subgraph Internet["External: Internet & Users"]
        User["👤 End User / Admin"]
    end
    
    subgraph GCP["🏢 Google Cloud Platform"]
        subgraph Network["VPC: vpc-preprod (10.0.0.0/16)"]
            subgraph PublicSubnet["📡 Public Subnet (10.0.1.0/24)"]
                Nginx["Nginx Proxy<br/>e2-micro<br/>Port: 80/443<br/>External IP: ✓<br/>Tags: dmz-proxy"]
            end
            
            subgraph PrivateSubnet["🔒 Private Subnet (10.0.2.0/24)"]
                App["FastAPI App<br/>e2-medium<br/>Port: 8000<br/>External IP: ✗<br/>Tags: internal-server"]
                
                Monitoring["Monitoring Stack<br/>e2-medium<br/>Docker Compose<br/>External IP: ✗<br/>Tags: internal-server"]
                
                Prometheus["Prometheus<br/>Port: 9090<br/>Scrapes: App"]
                
                Grafana["Grafana<br/>Port: 3000<br/>OAuth: Google<br/>Datasources: Prom/Loki"]
                
                Loki["Loki<br/>Port: 3100<br/>Log Aggregation"]
            end
            
            subgraph Network_Services["Network Services"]
                CloudRouter["☁️ Cloud Router"]
                CloudNAT["☁️ Cloud NAT<br/>Private Egress Only"]
            end
            
            subgraph Security["🔐 Security"]
                FirewallRules["Firewall Rules<br/>- Allow Web: 80,443<br/>- Allow Internal<br/>- Allow SSH"]
            end
        end
    end
    
    User -->|HTTP/HTTPS| Nginx
    Nginx -->|Reverse Proxy| App
    Nginx -->|Reverse Proxy<br/>/grafana| Grafana
    
    App -->|Metrics| Prometheus
    Prometheus -->|Data Source| Grafana
    
    Loki -->|Log Source| Grafana
    
    Monitoring -->|Contains| Prometheus
    Monitoring -->|Contains| Grafana
    Monitoring -->|Contains| Loki
    
    App -->|Egress| CloudNAT
    Monitoring -->|Egress| CloudNAT
    
    CloudNAT -->|Routes| CloudRouter
    
    FirewallRules -->|Protects| Network
    
    classDef public fill:#fff4e6,stroke:#ff7700,stroke-width:2px
    classDef private fill:#f0f0f0,stroke:#333,stroke-width:2px
    classDef service fill:#e6f3ff,stroke:#0066cc,stroke-width:2px
    classDef external fill:#f0fff0,stroke:#008000,stroke-width:2px
    
    class Nginx public
    class App,Monitoring,Prometheus,Grafana,Loki private
    class CloudRouter,CloudNAT,FirewallRules service
    class User,Internet external
```

---

## Terraform Dependency Graph

```
Variables
    ↓
Project Setup
    ├─→ Services (Compute, IAM)
    │
    ├─→ VPC Network
    │   ├─→ Public Subnet
    │   ├─→ Private Subnet
    │   ├─→ Cloud Router
    │   └─→ Cloud NAT
    │
    ├─→ Service Accounts & IAM
    │
    ├─→ Firewall Rules (depends on VPC)
    │
    └─→ Compute Instances (depends on all above)
        ├─→ Nginx Proxy (public subnet)
        ├─→ App Server (private subnet)
        └─→ Monitoring Server (private subnet)
            └─→ Outputs
```

---

## CI/CD Pipeline Flow

```mermaid
graph LR
    A["Git Push"] -->|Trigger| B["validate<br/>fmt-check"]
    B -->|Pass| C["plan<br/>Show changes"]
    C -->|Review| D["plan:details<br/>JSON output"]
    D -->|Approved| E["apply ⏳<br/>Manual approval"]
    E -->|Deploy| F["outputs<br/>Show results"]
    F -->|Success| G["✅ Deployed"]
    
    E -->|Alternative| H["destroy ⏳<br/>Manual approval"]
    H -->|Cleanup| I["✅ Destroyed"]
    
    J["Branch: main"] ---|Controls| K["apply/destroy<br/>Manual gates"]
    
    style A fill:#e1f5ff
    style B fill:#fff3e0
    style E fill:#fff3e0
    style H fill:#ffebee
    style G fill:#c8e6c9
    style I fill:#c8e6c9
```

---

## Data Flow: Application Metrics

```
┌─────────────────┐
│  FastAPI App    │
│  Port: 8000     │
│  Endpoints:     │
│  • /            │
│  • /health      │
│  • /status      │
│  • /data        │
│  • /metrics     │
└────────┬────────┘
         │
    ┌────▼─────────┐
    │ Prometheus    │
    │ Scraper       │
    │ Interval: 15s │
    └────┬──────────┘
         │
    ┌────▼──────────────────────┐
    │ Prometheus Storage         │
    │ Retention: 15 days         │
    └────┬───────────────────────┘
         │
    ┌────▼──────────────────┐
    │ Grafana Dashboard      │
    │ Shows:                 │
    │ • Request Rate         │
    │ • Error Rate           │
    │ • Latency (P95)        │
    │ • Total Requests       │
    └────────────────────────┘
```

---

## Security Zones

```
┌────────────────────────────────────────────┐
│              INTERNET                      │
│          (0.0.0.0/0, Untrusted)            │
└────────────────┬─────────────────────────┘
                 │
        ┌────────▼────────┐
        │  Firewall Rules │
        │  Filter: 80,443 │
        └────────┬────────┘
                 │
    ┌────────────▼────────────────┐
    │    ✓ ZONE 1: DMZ (Public)   │
    │                             │
    │  Nginx Proxy                │
    │  • External IP              │
    │  • Tag: dmz-proxy           │
    │  • SSH: Yes (22)            │
    │  • HTTP/HTTPS: Yes (80,443) │
    │                             │
    └────────────┬────────────────┘
                 │ Firewall
    ┌────────────▼────────────────────────┐
    │  ✗ ZONE 2: PRIVATE (Internal)       │
    │                                     │
    │  App Server + Monitoring            │
    │  • No External IP                   │
    │  • Tag: internal-server             │
    │  • SSH: Via IAP Only                │
    │  • Egress: Cloud NAT Only           │
    │  • Internal: Network Tag Isolation  │
    │                                     │
    └─────────────────────────────────────┘
```

---

## Startup Sequence Timeline

```
Time    Event
──────────────────────────────────────────────────────────────
0:00    Terraform applies configuration
        └─ Instances created
        └─ Startup scripts triggered

0:10    nginx-startup.sh
        ├─ Install Nginx
        ├─ Configure reverse proxy
        └─ Start service
        ✅ Ready: http://PUBLIC_IP

0:15    app-startup.sh
        ├─ Install Python
        ├─ Setup virtualenv
        ├─ Install FastAPI
        ├─ Start Uvicorn
        └─ Start traffic generator
        ✅ Ready: http://10.0.2.x:8000

0:20    monitoring-startup.sh
        ├─ Install Docker
        ├─ Create config files
        ├─ Start Docker Compose
        │  ├─ Prometheus (scraping begins)
        │  ├─ Grafana (OAuth configured)
        │  └─ Loki (ready for logs)
        └─ Ready for access
        ✅ Ready: http://PUBLIC_IP/grafana

0:25    All services ready
        ├─ Prometheus scraping metrics
        ├─ Grafana dashboard populated
        └─ Apps processing traffic
        ✅ DEPLOYMENT COMPLETE
```

---

## Resource Naming Convention

```
Pattern: {resource-type}-{environment}

Resources:
├─ VPC
│  └─ vpc-preprod
├─ Subnets
│  ├─ subnet-public
│  └─ subnet-private
├─ Networking
│  ├─ router-preprod
│  └─ nat-preprod
├─ Firewall Rules
│  ├─ allow-web-preprod
│  ├─ allow-internal-preprod
│  └─ allow-ssh-preprod
├─ Service Accounts
│  └─ compute-preprod-sa
├─ Compute Instances
│  ├─ nginx-proxy-preprod
│  ├─ app-server-preprod
│  └─ monitoring-server-preprod
└─ External IPs
   └─ nginx-public-ip-preprod
```

---

Generated: April 2026
