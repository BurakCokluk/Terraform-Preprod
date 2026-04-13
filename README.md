# 🚀 GCP Pre-Production Environment - Terraform

**Production-grade Terraform configuration for deploying a complete Pre-Prod environment on Google Cloud Platform with enterprise security, networking, monitoring, and SSO integration.**

---

## 📋 Quick Summary

This Terraform project deploys a **complete, secure pre-production (Pre-Prod) environment on GCP** with:

| Component | Details |
|-----------|---------|
| **Networking** | Custom VPC, public/private subnets, Cloud NAT, managed firewalls |
| **Compute** | 3 instances: Nginx proxy, FastAPI app, Prometheus/Grafana/Loki stack |
| **Security** | SSH key management, IAM service accounts, firewall network tags, IAP tunneling |
| **Monitoring** | Prometheus metrics, Grafana dashboards, Loki log aggregation |
| **SSO** | Google OAuth 2.0 integration for Grafana |
| **CI/CD** | GitLab CI pipeline with manual approval gates |
| **State** | Local state management (terraform.tfstate) - no remote backend |

---

## 🎯 Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                      Internet (0.0.0.0/0)                  │
└─────────────────────────────────────────────────────────────┘
                              │
                    ┌─────────▼─────────┐
                    │   Firewall Rules  │
                    │  Allow: 80, 443   │
                    └─────────┬─────────┘
                              │
           ┌──────────────────┴──────────────────┐
           │                                     │
      ┌────▼────────────────────────────────────▼──┐
      │          Custom VPC: vpc-preprod           │
      │          CIDR: 10.0.0.0/16                │
      └─────────────┬───────────────────┬──────────┘
                    │                   │
      ┌─────────────▼──┐    ┌──────────▼────────┐
      │  PUBLIC SUBNET │    │  PRIVATE SUBNET   │
      │  10.0.1.0/24   │    │   10.0.2.0/24     │
      │ (europe-west4) │    │ (europe-west4)    │
      └────────┬───────┘    └─────────┬─────────┘
               │                      │
        ┌──────▼──────┐      ┌────────▼────────────┐
        │   NGINX     │      │   INTERNAL SUBNET   │
        │  PROXY      │      │   (No Ext IP)       │
        │ e2-micro    │      │                     │
        │ +Public IP  │      ├─────────┬───────────┤
        └──────┬──────┘      │         │           │
               │             │         │           │
               │      ┌──────▼───┐  ┌──▼─────────┐│
               │      │   APP    │  │ MONITORING ││
               │      │ SERVER   │  │  STACK     ││
               │      │ e2-mid   │  │ e2-mid     ││
               │      │          │  │            ││
               │      │ FastAPI  │  │ Prometheus ││
               │      │  :8000   │  │ Grafana    ││
               │      │          │  │ Loki       ││
               └──────┼──────────┼──┼────────────┘│
                      └──────────┴──┴─────────────┘
                              │
                    ┌─────────▼──────────┐
                    │  Cloud Router +    │
                    │  Cloud NAT Gateway │
                    │  (Private egress)  │
                    └────────────────────┘
```

---

## 📁 Project Structure

```
terraform-preprod/
├── 📄 main.tf                    # Core infrastructure (VPC, NAT, Firewall, VMs)
├── 📄 variables.tf               # Variable definitions & config schema
├── 📄 outputs.tf                 # Output values (IPs, URLs, SSH commands)
├── 📄 terraform.tfvars           # Variable values (GITIGNORED - create from example)
├── 📄 terraform.tfvars.example   # Template for terraform.tfvars
├── 📄 DEPLOYMENT.md              # Complete deployment guide ⭐ START HERE
├── 📄 README.md                  # This file
├── 📄 .gitlab-ci.yml             # GitLab CI/CD pipeline configuration
├── 📁 scripts/                   # Instance startup scripts
│   ├── nginx-startup.sh          # Nginx reverse proxy setup
│   ├── app-startup.sh            # FastAPI application setup
│   └── monitoring-startup.sh     # Prometheus, Grafana, Loki setup
└── 📁 .terraform/                # Local Terraform state (auto-created, GITIGNORED)
```

---

## ⚙️ Infrastructure Components

### 1. **Networking (VPC)**
- **Custom VPC**: `vpc-preprod` (10.0.0.0/16)
- **Public Subnet**: `subnet-public` (10.0.1.0/24) - DMZ for Nginx
- **Private Subnet**: `subnet-private` (10.0.2.0/24) - Internal services

### 2. **Network Services**
- **Cloud Router**: Handles NAT and routing
- **Cloud NAT**: Enables private subnet egress without external IPs
- **Firewall Rules**: Using network tags for security zones
  - `dmz-proxy`: Nginx access from internet
  - `internal-server`: App & Monitoring servers
  - `all`: SSH access for all instances

### 3. **Compute Instances**

| Instance | Type | Subnet | External IP | Role |
|----------|------|--------|-------------|------|
| **nginx-proxy-preprod** | e2-micro | Public | YES | Reverse proxy, OAuth redirect |
| **app-server-preprod** | e2-medium | Private | NO | FastAPI app, metrics :8000 |
| **monitoring-server-preprod** | e2-medium | Private | NO | Prometheus, Grafana, Loki |

### 4. **SSH Key Management**
- SSH keys configured via instance metadata
- Support for custom SSH users
- Terraform variables: `ssh_user`, `ssh_public_key`

### 5. **IAM & Service Accounts**
- Dedicated service account for compute instances
- Cloud Logging write permissions for log shipping
- IAP (Identity-Aware Proxy) ready for private instance access

---

## 🔐 Security Features

✅ **Network Isolation**
- Private subnet for internal services (app, monitoring)
- Public subnet for external-facing proxy only

✅ **Firewalls**
- Inbound: Limited to necessary ports (80, 443, 22)
- Internal: Network tags isolate DMZ from internal

✅ **SSH**
- Key-based SSH only (no password auth)
- IAP tunnel for private instances
- Configurable SSH user

✅ **IAM**
- Service accounts with minimal permissions
- No default compute service account
- Cloud Logging integration

✅ **Network Access Control**
- Cloud NAT for private subnet egress
- No exposed internal IPs to internet

---

## 📊 Monitoring & Observability

### Prometheus
- **Metrics**: FastAPI app metrics, Grafana self-monitoring
- **Scrape interval**: 15 seconds (configurable)
- **Storage**: 15 days retention

### Grafana
- **SSO**: Google OAuth 2.0 integration (requires setup)
- **Datasources**: Prometheus, Loki
- **Dashboards**: PreProd monitoring dashboard included
- **Access**: Via Nginx reverse proxy `/grafana/`

### Loki
- **Log aggregation**: Centralized logging
- **Retention**: Configurable (default 200 hours)
- **Storage**: Local filesystem (can be upgraded to cloud storage)

---

## 🚀 Getting Started

### **Quick Start (5 minutes)**

1. **Prerequisites**
   ```bash
   # Verify tools installed
   terraform version  # >= 1.0
   gcloud version     # >= 400.0
   which ssh-keygen   # For SSH keys
   ```

2. **Clone/Setup Project**
   ```bash
   cd terraform-preprod
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Configure GCP Project**
   ```bash
   export PROJECT_ID="your-gcp-project-id"
   gcloud config set project $PROJECT_ID
   gcloud auth login
   ```

4. **Setup Google OAuth (REQUIRED)**
   - **See: [DEPLOYMENT.md - Google OAuth Setup](DEPLOYMENT.md#google-oauth-setup-required-for-grafana-sso)**
   - Takes ~10 minutes
   - Get: Client ID & Client Secret

5. **Generate SSH Key**
   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
   cat ~/.ssh/id_rsa.pub  # Copy this value
   ```

6. **Update terraform.tfvars**
   ```bash
   nano terraform.tfvars
   # Fill in:
   # - project_id: your GCP project ID
   # - ssh_public_key: output from above
   # - grafana_google_client_id: from OAuth setup
   # - grafana_google_client_secret: from OAuth setup
   ```

7. **Deploy**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

8. **Access Services**
   ```bash
   NGINX_IP=$(terraform output -raw nginx_public_ip)
   echo "Grafana: http://$NGINX_IP/grafana/"
   echo "API: http://$NGINX_IP/api/"
   ```

**⭐ For detailed instructions, see [DEPLOYMENT.md](DEPLOYMENT.md)**

---

## 📋 Configuration

### Variables

**Required:**
- `project_id` - GCP Project ID
- `ssh_public_key` - SSH public key for VMs
- `grafana_google_client_id` - Google OAuth Client ID
- `grafana_google_client_secret` - Google OAuth Client Secret

**Optional (with defaults):**
- `region` - Default: `europe-west4`
- `ssh_user` - Default: `ubuntu`
- `nginx_machine_type` - Default: `e2-micro`
- `app_machine_type` - Default: `e2-medium`
- `monitoring_machine_type` - Default: `e2-medium`
- `image_family` - Default: `ubuntu-2204-lts`

See [variables.tf](variables.tf) and [terraform.tfvars.example](terraform.tfvars.example) for details.

---

## 🎯 Usage

### Initialize
```bash
terraform init
```

### Validate
```bash
terraform validate
terraform fmt -recursive .
```

### Plan
```bash
terraform plan -out=tfplan
terraform show tfplan
```

### Apply
```bash
terraform apply tfplan
# or
terraform apply
```

### Outputs
```bash
# Show all outputs
terraform output

# Get specific values
terraform output nginx_public_ip
terraform output grafana_access_url

# Export as JSON
terraform output -json > outputs.json
```

### Destroy
```bash
terraform destroy
```

---

## 🔗 Service URLs

After deployment:

```bash
# Get the public IP
NGINX_IP=$(terraform output -raw nginx_public_ip)

# Grafana (with Google OAuth SSO)
http://$NGINX_IP/grafana/

# FastAPI App
http://$NGINX_IP/api/
http://$NGINX_IP/api/status
http://$NGINX_IP/api/data
http://$NGINX_IP/api/metrics

# Health Check
http://$NGINX_IP/health
```

---

## 🖥️ SSH Access

```bash
# SSH to Nginx (public instance - direct)
NGINX_IP=$(terraform output -raw nginx_public_ip)
ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP

# SSH to App Server (private - via IAP)
gcloud compute ssh app-server-preprod \
  --zone=europe-west4-a \
  --tunnel-through-iap

# SSH to Monitoring (private - via IAP)
gcloud compute ssh monitoring-server-preprod \
  --zone=europe-west4-a \
  --tunnel-through-iap
```

---

## 📊 Instance Details

### Nginx Proxy
- **OS**: Ubuntu 22.04 LTS
- **Services**:
  - Nginx (reverse proxy, OAuth redirect handler)
- **Config**: `/etc/nginx/sites-available/preprod-proxy`
- **Ports**: 80 (HTTP), 443 (HTTPS ready)

### FastAPI App
- **OS**: Ubuntu 22.04 LTS
- **Services**:
  - FastAPI application (Python)
  - Uvicorn ASGI server
- **Port**: 8000
- **Features**:
  - Prometheus `/metrics` endpoint
  - Simulated delays & errors (20% delays, 5% errors)
  - Auto-generated traffic for testing
- **Logs**: `/var/log/app-startup.log`, `journalctl -u fastapi-app`

### Monitoring Stack
- **OS**: Ubuntu 22.04 LTS
- **Services**:
  - **Prometheus**: Metrics collection & storage
  - **Grafana**: Visualization, Dashboard, Google OAuth SSO
  - **Loki**: Log aggregation
- **Ports**: Prometheus 9090, Grafana 3000, Loki 3100
- **Compose**: `/opt/monitoring/docker-compose.yml`
- **Logs**: `docker-compose logs -f` (in /opt/monitoring)

---

## 🔧 Customization

### Change Machine Types
```hcl
# In terraform.tfvars
app_machine_type = "e2-standard-2"
monitoring_machine_type = "e2-standard-2"
```

### Change Region
```hcl
region = "us-central1"
```

### Add More Firewall Rules
Edit [main.tf](main.tf) and add `google_compute_firewall` resources.

### Modify Startup Scripts
- Edit scripts in `scripts/` directory
- Re-apply: `terraform apply`
- Or SSH and restart services manually

---

## 📈 Monitoring & Alerts

### View Metrics
1. Access Grafana: `http://$NGINX_IP/grafana/`
2. Login with admin/admin123
3. Navigate to **Dashboards** → **PreProd Monitoring Dashboard**
4. View request rates, latency, error counts

### Common Queries

```promql
# Request rate
rate(app_requests_total[5m])

# Error rate
rate(app_errors_total[5m])

# Request latency P95
histogram_quantile(0.95, app_request_duration_seconds)
```

### Set Alerts
Configure in Grafana → **Alerting** → **Create Alert Rule**

---

## ⚠️ Important Notes

### Secrets Management
⛔ **DO NOT**:
- Commit `terraform.tfvars` to Git
- Hardcode OAuth secrets
- Use default Grafana passwords in production

✅ **DO**:
- Use `.gitignore` to exclude secrets
- Change Grafana password on first login
- Rotate OAuth credentials regularly
- Use Cloud Secret Manager for production

### State File
- **Location**: `.terraform/terraform.tfstate` (local)
- **Backup**: Created as `terraform.tfstate.backup`
- **⚠️ WARNING**: Local state is NOT suitable for team environments
- **Production**: Use remote backend (GCS, Terraform Cloud)

### Cost Optimization
- Typical monthly cost: $60-80 USD (EU region)
- Use preemptible VMs for cost savings
- Schedule shutdown during off-hours
- Monitor spending in GCP Console

---

## 🐛 Troubleshooting

| Issue | Solution |
|-------|----------|
| `terraform init` fails | Check GCP credentials: `gcloud auth list` |
| SSH key denied | Fix permissions: `chmod 600 ~/.ssh/id_rsa` |
| Grafana OAuth not working | Verify redirect URI matches in OAuth config |
| Private subnet no internet | Check Cloud NAT status: `gcloud compute routes list` |
| Instances not starting | Check startup logs: `gcloud compute instances get-serial-port-output` |

**Full troubleshooting guide**: See [DEPLOYMENT.md#troubleshooting](DEPLOYMENT.md#troubleshooting)

---

## 📚 Documentation

- 📄 [DEPLOYMENT.md](DEPLOYMENT.md) - **Complete deployment guide** ⭐ START HERE
- 📄 [terraform.tfvars.example](terraform.tfvars.example) - Variable template
- 📄 [main.tf](main.tf) - Infrastructure code
- 📄 [variables.tf](variables.tf) - Variable definitions

### External Documentation
- [Terraform Docs](https://www.terraform.io/docs)
- [Google Cloud Provider Docs](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [Grafana Docs](https://grafana.com/docs/)
- [Prometheus Docs](https://prometheus.io/docs/)

---

## 🤝 Contributing

To modify the infrastructure:

1. Edit `.tf` files
2. Run `terraform validate` & `terraform fmt`
3. Run `terraform plan` to preview changes
4. Run `terraform apply` to deploy

---

## 📝 License

This Terraform configuration is provided as-is for educational and PoC purposes.

---

## 📞 Support

For issues or questions:
1. Check [DEPLOYMENT.md#troubleshooting](DEPLOYMENT.md#troubleshooting)
2. Review Terraform logs: `TF_LOG=DEBUG terraform apply`
3. Check GCP Console for resource status
4. Review startup script logs on instances

---

## 🎓 Learning Resources

This project demonstrates:
- ✅ Infrastructure as Code (IaC) with Terraform
- ✅ GCP VPC networking & firewalls
- ✅ Linux system administration
- ✅ Container orchestration (Docker Compose)
- ✅ Monitoring & observability stack
- ✅ OAuth 2.0 SSO integration
- ✅ CI/CD pipeline design
- ✅ Cloud security best practices

---

**Last Updated**: April 2026 | **Terraform Version**: >= 1.0 | **Provider**: hashicorp/google >= 5.0
