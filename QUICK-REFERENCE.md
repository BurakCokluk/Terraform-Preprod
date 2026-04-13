# 🚀 Quick Reference Guide

## One-Line Commands

### Setup
```bash
# 1. Initialize
terraform init

# 2. Copy config template
cp terraform.tfvars.example terraform.tfvars

# 3. Edit with your values
nano terraform.tfvars

# 4. Deploy
terraform apply
```

### Getting Started
```bash
# Generate SSH key
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""

# Get public key for terraform.tfvars
cat ~/.ssh/id_rsa.pub

# Get deployed IP
terraform output nginx_public_ip

# Get Grafana URL
terraform output grafana_access_url
```

### Access Services
```bash
# Nginx proxy (direct SSH)
ssh -i ~/.ssh/id_rsa ubuntu://$(terraform output -raw nginx_public_ip)

# App server (via IAP)
gcloud compute ssh app-server-preprod --zone=europe-west4-a --tunnel-through-iap

# Monitoring server (via IAP)
gcloud compute ssh monitoring-server-preprod --zone=europe-west4-a --tunnel-through-iap
```

### Test Services
```bash
# Test health
NGINX_IP=$(terraform output -raw nginx_public_ip)
curl http://$NGINX_IP/health

# Test API
curl http://$NGINX_IP/api/status
curl http://$NGINX_IP/api/data

# View Prometheus metrics
curl http://$NGINX_IP/api/metrics | head -20
```

### Cleanup
```bash
# Destroy all resources
terraform destroy -auto-approve

# Remove local files
rm -rf .terraform/ terraform.tfstate*

# Clean everything
make clean
```

---

## Terraform Commands

| Command | Purpose |
|---------|---------|
| `terraform init` | Initialize workspace |
| `terraform validate` | Check syntax |
| `terraform fmt -recursive .` | Format code |
| `terraform plan` | Preview changes |
| `terraform apply` | Deploy infrastructure |
| `terraform destroy` | Remove resources |
| `terraform output` | Display outputs |
| `terraform state list` | List resources |
| `terraform state show <resource>` | Show resource details |
| `terraform refresh` | Update state file |
| `terraform graph \| dot -Tpng > graph.png` | Visualize dependencies |

---

## GCP Commands

| Command | Purpose |
|---------|---------|
| `gcloud config set project PROJECT_ID` | Set project |
| `gcloud compute instances list` | List VMs |
| `gcloud compute ssh INSTANCE --zone=ZONE` | SSH to VM |
| `gcloud compute ssh INSTANCE --zone=ZONE --tunnel-through-iap` | SSH via IAP (private VMs) |
| `gcloud compute instances get-serial-port-output INSTANCE --zone=ZONE` | View startup logs |
| `gcloud compute addresses list` | List external IPs |
| `gcloud compute networks list` | List VPCs |
| `gcloud compute firewall-rules list` | List firewall rules |

---

## Useful Aliases

Add to `~/.bashrc` or `~/.zshrc`:

```bash
# Terraform shortcuts
alias tf='terraform'
alias tfi='terraform init'
alias tfp='terraform plan'
alias tfa='terraform apply'
alias tfd='terraform destroy'
alias tfo='terraform output'
alias tfv='terraform validate'
alias tff='terraform fmt -recursive .'

# GCP shortcuts
alias gcp-project='gcloud config set project'
alias gcp-list='gcloud compute instances list'
alias gcp-ssh='gcloud compute ssh'

# This project
alias preprod='cd ~/GoogleProjelerim/terraform-preprod'
alias nginx-ip='terraform output -raw nginx_public_ip'
alias grafana-url='terraform output -raw grafana_access_url'
```

---

## Common Issues & Fixes

### Issue: "Error: Service Disabled"
```bash
# Enable required APIs
gcloud services enable compute.googleapis.com \
  iam.googleapis.com \
  logging.googleapis.com
```

### Issue: "SSH Key Permission Denied"
```bash
# Fix SSH key permissions
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub
```

### Issue: "Terraform State Locked"
```bash
# Force unlock (use carefully!)
terraform force-unlock LOCK_ID
```

### Issue: "Startup Script Failed"
```bash
# Check logs on instance
gcloud compute instances get-serial-port-output INSTANCE \
  --zone=ZONE --project=PROJECT
```

### Issue: "Grafana OAuth Not Working"
1. Check redirect URI matches OAuth config
2. Verify Client ID & Secret are correct
3. Check Docker logs: `docker-compose logs grafana` (on monitoring server)

---

## Environment Setup Script

Create `setup.sh`:

```bash
#!/bin/bash
set -e

echo "🚀 Setting up GCP Pre-Prod Environment..."

# Check prerequisites
echo "✓ Checking prerequisites..."
command -v terraform >/dev/null || { echo "❌ Terraform not installed"; exit 1; }
command -v gcloud >/dev/null || { echo "❌ gcloud CLI not installed"; exit 1; }
command -v ssh-keygen >/dev/null || { echo "❌ ssh-keygen not available"; exit 1; }

# Generate SSH key if needed
if [ ! -f ~/.ssh/id_rsa ]; then
    echo "📝 Generating SSH key..."
    ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
fi

# Create terraform.tfvars if needed
if [ ! -f terraform.tfvars ]; then
    echo "📝 Creating terraform.tfvars..."
    cp terraform.tfvars.example terraform.tfvars
    echo "⚠️  Edit terraform.tfvars with your values"
fi

# Initialize Terraform
echo "🔧 Initializing Terraform..."
terraform init

# Validate
echo "✅ Validating configuration..."
terraform validate

echo ""
echo "✅ Setup complete! Next steps:"
echo "1. Edit terraform.tfvars with your values"
echo "2. Run: terraform plan"
echo "3. Run: terraform apply"
```

---

## Performance Tips

### Faster Deployments
```bash
# Parallelize - run multiple operations
terraform apply -parallelism=10

# Skip some operations if in hurry (not recommended for prod)
terraform apply -var-file=tfvars -auto-approve
```

### Faster Destruction
```bash
# Destroy in parallel
terraform destroy -parallelism=10 -auto-approve
```

---

## Cost Monitoring

```bash
# Estimate hourly cost (rough)
# Nginx e2-micro: ~$0.015/hour
# App e2-medium: ~$0.038/hour
# Monitoring e2-medium: ~$0.038/hour
# External IP: ~$0.004/hour
# Total: ~$0.095/hour = ~$70/month

# Monitor spending in GCP Console:
# Billing → Reports → Usage

# Set budget alert:
# Budgets → Create Budget → Set threshold
```

---

## Backup & Recovery

```bash
# Backup state file
cp terraform.tfstate terraform.tfstate.backup.$(date +%Y%m%d)

# List recent backups
ls -lh terraform.tfstate.backup.*

# Restore from backup (if needed)
cp terraform.tfstate.backup.20240101 terraform.tfstate
terraform refresh
```

---

## Monitoring Checklist

- [ ] Grafana dashboard accessible
- [ ] Prometheus scraping targets healthy
- [ ] FastAPI metrics visible
- [ ] Nginx reverse proxy working
- [ ] OAuth login working
- [ ] Private subnets have internet access (Cloud NAT)
- [ ] Firewall rules allowing traffic
- [ ] SSH access working (direct & IAP)

---

## Security Checklist

- [ ] terraform.tfvars in .gitignore
- [ ] SSH keys secured (600 permissions)
- [ ] OAuth secrets not hardcoded
- [ ] Grafana password changed
- [ ] No unnecessary firewall rules
- [ ] Service accounts have minimal roles
- [ ] Regular key/credential rotation planned

---

## Production Readiness

Before going to production:

- [ ] -> Remote state backend (GCS)
- [ ] -> SSL/TLS certificates (Cloud Armor)
- [ ] -> DDoS protection (Cloud Armor)
- [ ] -> IAM integration (remove OAuth test users)
- [ ] -> Database backup strategy
- [ ] -> High availability (multiple zones)
- [ ] -> Auto-scaling groups
- [ ] -> Monitoring alerts
- [ ] -> Incident response plan
- [ ] -> Disaster recovery procedures

---

## Resources

- **Terraform Docs**: https://www.terraform.io/docs
- **Google Cloud Terraform Provider**: https://registry.terraform.io/providers/hashicorp/google/latest
- **GCP Console**: https://console.cloud.google.com
- **Cloud IAP Setup**: https://cloud.google.com/iap/docs/using-identity-aware-proxy
- **Grafana Auth**: https://grafana.com/docs/grafana/latest/auth/google/
- **Prometheus**: https://prometheus.io/docs

---

Generated: April 2026
