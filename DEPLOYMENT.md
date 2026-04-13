# 📋 GCP Pre-Prod Environment - Deployment Guide

**Complete setup guide for deploying a production-grade pre-production environment on Google Cloud Platform using Terraform.**

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Directory Structure](#directory-structure)
3. [Google OAuth Setup (Required for Grafana SSO)](#google-oauth-setup-required-for-grafana-sso)
4. [GCP Project Setup](#gcp-project-setup)
5. [SSH Key Setup](#ssh-key-setup)
6. [Configuration Files](#configuration-files)
7. [Terraform Initialization & Deployment](#terraform-initialization--deployment)
8. [Accessing Services](#accessing-services)
9. [Verification & Testing](#verification--testing)
10. [Cleanup](#cleanup)
11. [Troubleshooting](#troubleshooting)

---

## Prerequisites

### Required Tools
- **Terraform** >= 1.0 ([Install Terraform](https://www.terraform.io/downloads.html))
- **Google Cloud SDK (gcloud)** ([Install gcloud CLI](https://cloud.google.com/sdk/docs/install))
- **SSH client** (built-in on macOS/Linux, available via WSL on Windows)
- **curl** (for API testing)
- **jq** (optional, for JSON parsing) - `brew install jq`

### Required GCP Permissions
Your GCP user must have the following roles in the target project:
- `Compute Admin` (compute.admin)
- `Security Admin` (iam.securityAdmin)
- `Networking Admin` (compute.networkAdmin)
- `Service Accounts Admin` (iam.serviceAccountAdmin)
- `Service Account User` (iam.serviceAccountUser)

### GCP Account Setup
- Active Google Cloud account with billing enabled
- Existing GCP project (or create a new one)
- Enable the required APIs (automatically done by Terraform):
  - Compute Engine API
  - Cloud IAM API
  - Cloud Logging API

---

## Directory Structure

```
terraform-preprod/
├── main.tf                      # Core infrastructure (VPC, Firewall, Compute)
├── variables.tf                 # Variable definitions
├── outputs.tf                   # Output values
├── terraform.tfvars             # Variable values (create from .example)
├── terraform.tfvars.example     # Example variable template
├── .gitlab-ci.yml               # GitLab CI/CD pipeline
├── DEPLOYMENT.md                # This file
├── scripts/
│   ├── nginx-startup.sh         # Nginx reverse proxy installation
│   ├── app-startup.sh           # FastAPI app installation
│   └── monitoring-startup.sh    # Prometheus, Grafana, Loki installation
└── .terraform/                  # Local Terraform state (auto-created)
```

---

## Google OAuth Setup (REQUIRED for Grafana SSO)

This is a **CRITICAL STEP** that must be completed before running `terraform apply`.

### Step 1: Create OAuth 2.0 Credentials in GCP Console

1. **Navigate to GCP Console**
   - Open [Google Cloud Console](https://console.cloud.google.com)
   - Select your project from the dropdown

2. **Access OAuth Consent Screen**
   - Left sidebar → **APIs & Services** → **OAuth consent screen**
   - If prompted to select internal/external:
     - Choose **External** for testing (Internal requires verification)
   - Click **Create**

3. **Fill the OAuth Consent Screen Form**
   - **App name**: "PreProd Environment"
   - **User support email**: Your email address
   - **Developer contact**: Your email address
   - Click **Save and Continue**

4. **Scopes Configuration**
   - Click **Add or Remove Scopes**
   - Search for and add:
     - `userinfo.email`
     - `userinfo.profile`
   - Click **Update**
   - Click **Save and Continue**

5. **Test Users (if External)**
   - Click **Add Users**
   - Add your email address and any other test accounts
   - Click **Save and Continue**

6. **Review and Confirm**
   - Click **Back to Dashboard**

### Step 2: Create OAuth 2.0 Client ID

1. **Navigate to Credentials**
   - Left sidebar → **APIs & Services** → **Credentials**
   - Click **+ Create Credentials** → **OAuth client ID**

2. **Select Application Type**
   - Choose **Web application**
   - Click **Create**

3. **Configure OAuth Settings**
   - **Name**: "Grafana PreProd"
   
   - **Authorized JavaScript origins**:
     - Add your external IP or domain:
       ```
       http://YOUR_NGINX_PUBLIC_IP
       http://localhost:3000
       http://localhost
       ```
   
   - **Authorized redirect URIs**:
     - Add Grafana OAuth callback URL:
       ```
       http://YOUR_NGINX_PUBLIC_IP/grafana/login/google
       http://YOUR_NGINX_PUBLIC_IP:3000/login/google
       http://localhost:3000/login/google
       ```
   
   - Click **Create**

4. **Copy Credentials**
   - **Client ID**: Should look like `1234567890-abcdefg.apps.googleusercontent.com`
   - **Client Secret**: A string like `GOCSPX-xxxxxxxxxxxx`
   - Keep these **SECURE** - do not commit to version control!

---

## GCP Project Setup

### Step 1: Create or Select a Project

```bash
# List available projects
gcloud projects list

# Create a new project (optional)
gcloud projects create my-preprod-project --name="PreProd Environment"

# Set your project as the current one
gcloud config set project YOUR_PROJECT_ID
```

### Step 2: Create a Service Account (Optional but Recommended)

For automated deployments, create a service account:

```bash
# Set project ID
export PROJECT_ID="your-gcp-project-id"

# Create service account
gcloud iam service-accounts create terraform-sa \
  --display-name="Terraform Service Account" \
  --project=$PROJECT_ID

# Grant necessary roles
gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:terraform-sa@$PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/compute.admin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:terraform-sa@$PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/iam.securityAdmin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:terraform-sa@$PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/compute.networkAdmin"

# Create and download service account key
gcloud iam service-accounts keys create terraform-key.json \
  --iam-account=terraform-sa@$PROJECT_ID.iam.gserviceaccount.com

# Set authentication
export GOOGLE_APPLICATION_CREDENTIALS="$(pwd)/terraform-key.json"
```

### Step 3: Verify API Access

```bash
# Enable required APIs
gcloud services enable compute.googleapis.com \
  iam.googleapis.com \
  logging.googleapis.com \
  storage-api.googleapis.com \
  --project=$PROJECT_ID

# Verify APIs are enabled
gcloud services list --enabled --project=$PROJECT_ID
```

---

## SSH Key Setup

### Step 1: Generate SSH Key Pair

```bash
# Generate a new SSH key (if you don't have one)
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""

# View your public key (you'll need this for Terraform)
cat ~/.ssh/id_rsa.pub
```

### Step 2: Store Public Key for Terraform

Copy the output and save it. You'll need it in the `terraform.tfvars` file.

Example:
```
ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDt3eFqAbcD... user@hostname
```

---

## Configuration Files

### Step 1: Create terraform.tfvars

```bash
# Copy the example file
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

### Step 2: Fill in Required Variables

```hcl
# terraform.tfvars

# Your GCP Project ID
project_id = "my-preprod-project-12345"

# SSH Configuration
ssh_user      = "ubuntu"
ssh_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDt3eFqAbcD... user@hostname"

# Google OAuth Credentials (from Step 2 above)
grafana_google_client_id     = "1234567890-abcdefghij.apps.googleusercontent.com"
grafana_google_client_secret = "GOCSPX-xxxxxxxxxxxxxxxxxxxx"

# Optional: Custom region
region = "europe-west4"
```

### Step 3: Add terraform.tfvars to .gitignore

```bash
# Ensure sensitive data is not committed
echo "terraform.tfvars" >> .gitignore
echo "terraform.tfstate*" >> .gitignore
echo "*.tfstate*" >> .gitignore
echo ".terraform/" >> .gitignore
```

---

## Terraform Initialization & Deployment

### Step 1: Initialize Terraform

```bash
cd terraform-preprod

# Initialize Terraform
terraform init

# Verify initialization
terraform version
terraform validate
```

### Step 2: Review the Plan

```bash
# Generate execution plan (review before applying)
terraform plan -out=tfplan

# Show detailed plan
terraform show tfplan

# Estimate costs (if using Terraform Cloud)
terraform plan -json | grep cost
```

### Step 3: Apply Configuration

```bash
# Apply the configuration
# Option 1: Use the saved plan
terraform apply tfplan

# Option 2: Apply directly (will prompt for confirmation)
terraform apply

# Confirm by typing 'yes' when prompted
```

### Step 4: Save Outputs

```bash
# Display all outputs
terraform output

# Export outputs as JSON
terraform output -json > outputs.json

# Get specific values
terraform output nginx_public_ip
terraform output grafana_access_url
terraform output ssh_commands
```

---

## Accessing Services

### 1. SSH Access to Instances

#### Access Nginx Proxy (via direct SSH)
```bash
# Get the public IP
NGINX_IP=$(terraform output -raw nginx_public_ip)

# SSH into Nginx
ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP
```

#### Access App Server (via IAP tunnel)
```bash
# Using Cloud IAP for private instances
PROJECT_ID=$(gcloud config get-value project)
ZONE="europe-west4-a"

gcloud compute ssh app-server-preprod \
  --zone=$ZONE \
  --project=$PROJECT_ID \
  --tunnel-through-iap
```

#### Access Monitoring Server (via IAP tunnel)
```bash
gcloud compute ssh monitoring-server-preprod \
  --zone=$ZONE \
  --project=$PROJECT_ID \
  --tunnel-through-iap
```

### 2. Web Service Access

#### Grafana (with Google OAuth SSO)
```bash
# Get public IP
NGINX_IP=$(terraform output -raw nginx_public_ip)

# Open in browser
open "http://$NGINX_IP/grafana/"
```

Grafana Initial Credentials:
- **Username**: admin
- **Password**: admin123
- **⚠️ ACTION REQUIRED**: Change password immediately on first login!

#### FastAPI App
```bash
# Health check
curl http://$NGINX_IP/health

# Get API status
curl http://$NGINX_IP/api/status

# Get sample data (with simulated delays)
curl http://$NGINX_IP/api/data

# View Prometheus metrics
curl http://$NGINX_IP/api/metrics
```

### 3. Direct Access to Internal Services (via Bastion)

If you need to access internal services directly:

```bash
# Create SSH tunnel to Nginx proxy (acts as bastion)
ssh -i ~/.ssh/id_rsa -L 3000:10.0.2.2:3000 ubuntu@$NGINX_IP

# Now access Grafana at http://localhost:3000
open http://localhost:3000
```

---

## Verification & Testing

### Step 1: Verify Network Connectivity

```bash
# SSH into Nginx and test internal connectivity
ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP

# From Nginx, test FastAPI app
curl http://10.0.2.1:8000/health

# Test Grafana
curl http://10.0.2.2:3000/api/health
```

### Step 2: Test Grafana OAuth

1. Open Grafana: `http://$NGINX_IP/grafana/`
2. Click **Sign in with Google**
3. Authenticate with your Google account
4. Verify you're logged in

### Step 3: Verify Prometheus Metrics Collection

```bash
# SSH to monitoring server
gcloud compute ssh monitoring-server-preprod \
  --zone=europe-west4-a \
  --project=$PROJECT_ID \
  --tunnel-through-iap

# Check Docker containers
docker-compose -f /opt/monitoring/docker-compose.yml ps

# View Prometheus targets
curl http://localhost:9090/api/v1/targets
```

### Step 4: Generate Test Traffic

```bash
# Test FastAPI endpoints multiple times
for i in {1..10}; do
  curl http://$NGINX_IP/api/data
  sleep 1
done

# Check metrics in Prometheus
# Navigate to http://$NGINX_IP/grafana/ → Data Source: Prometheus
# Query: rate(app_requests_total[5m])
```

### Step 5: Check Logs

```bash
# View startup script logs on instances
ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP
tail -f /var/log/nginx-startup.log
tail -f /var/log/syslog | grep nginx

# Check app server logs
gcloud compute ssh app-server-preprod --zone=europe-west4-a --tunnel-through-iap
tail -f /var/log/app-startup.log
journalctl -u fastapi-app -f --all

# Check monitoring logs
gcloud compute ssh monitoring-server-preprod --zone=europe-west4-a --tunnel-through-iap
cd /opt/monitoring
docker-compose logs -f
```

---

## Cleanup

### Destroy All Resources

```bash
# Review what will be destroyed
terraform plan -destroy

# Destroy the infrastructure
terraform destroy

# Confirm by typing 'yes'
```

### Manual Cleanup (if Terraform fails)

```bash
# You may need to manually delete:
# - Compute instances
# - External IPs
# - VPC networks
# - Firewall rules

# List all resources
gcloud compute instances list
gcloud compute addresses list
gcloud compute networks list
gcloud compute firewall-rules list

# Delete specific resource
gcloud compute instances delete nginx-proxy-preprod \
  --zone=europe-west4-a \
  --quiet
```

---

## Troubleshooting

### Issue 1: Terraform State Locked

```bash
# Check for lock files
ls -la .terraform/

# Force unlock (use with caution)
terraform force-unlock <LOCK_ID>
```

### Issue 2: SSH Key Permission Denied

```bash
# Fix SSH key permissions
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub

# Verify SSH key
ssh-keygen -y -f ~/.ssh/id_rsa
```

### Issue 3: Startup Scripts Failed

```bash
# Check startup script logs
gcloud compute instances get-serial-port-output <instance-name> \
  --zone=europe-west4-a \
  --project=$PROJECT_ID

# Or SSH into the instance and check
tail -f /var/log/*-startup.log
journalctl -xe
```

### Issue 4: Grafana OAuth Not Working

**Check 1: Verify Redirect URI**
```
Expected format: http://<PUBLIC_IP>/grafana/login/google
```

**Check 2: Verify Environment Variables**
```bash
# SSH to monitoring server
gcloud compute ssh monitoring-server-preprod --zone=europe-west4-a --tunnel-through-iap

# Check Docker environment
docker-compose -f /opt/monitoring/docker-compose.yml exec grafana env | grep GF_AUTH_GOOGLE
```

**Check 3: Verify Network Access**
```bash
# Test Grafana is running
curl http://localhost:3000

# Check Docker logs
docker-compose -f /opt/monitoring/docker-compose.yml logs grafana
```

### Issue 5: Private Subnet Cannot Reach Internet

```bash
# Verify Cloud NAT is working
gcloud compute routes list

# SSH to private instance and test
gcloud compute ssh app-server-preprod --zone=europe-west4-a --tunnel-through-iap
curl https://www.google.com
```

### Issue 6: API Quota Exceeded

```bash
# Increase API quotas in GCP Console
# APIs & Services → Libraries → Search "Compute Engine API"
# Click → Quotas → Select metric → Edit quota
```

---

## Monitoring & Operations

### View Real-time Logs

```bash
# Stream logs from a specific instance
gcloud compute instances get-serial-port-output nginx-proxy-preprod \
  --zone=europe-west4-a \
  --start-index 0 | tail -f
```

### Update Configuration

```bash
# Edit terraform.tfvars
nano terraform.tfvars

# Apply changes
terraform plan
terraform apply
```

### Scale Infrastructure

```bash
# Edit variables.tf to change machine types
# Then apply
terraform apply
```

---

## Cost Optimization

### Estimated Costs (EU region, monthly)
- **Nginx e2-micro**: ~$10-15/month
- **App e2-medium**: ~$20-30/month
- **Monitoring e2-medium**: ~$20-30/month
- **External IP**: ~$4/month
- **Egress (if applicable)**: Variable

### Cost Reduction Tips
1. Use **Compute Committed Discounts** for longer deployments
2. Use **e2-small** instead of e2-medium for dev/test
3. Schedule instances to shut down during off-hours
4. Use **Preemptible VMs** (shorter SLA but cheaper)

---

## Next Steps

1. ✅ Review and customize `terraform.tfvars`
2. ✅ Run `terraform plan` to preview changes
3. ✅ Run `terraform apply` to deploy
4. ✅ Access services via outputs
5. ✅ Configure automated backups (if needed)
6. ✅ Set up monitoring alerts
7. ✅ Plan disaster recovery procedures

---

## Support & Documentation

- [Terraform Documentation](https://www.terraform.io/docs)
- [Google Cloud Terraform Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [Grafana Official Docs](https://grafana.com/docs/)
- [Prometheus Documentation](https://prometheus.io/docs/)

---

**Last Updated**: April 2026
**Terraform Version**: >= 1.0
**Provider**: Google Cloud >= 5.0
