# ✅ Pre-Deployment Checklist

**Use this checklist to ensure you're ready to deploy the Pre-Prod environment.**

---

## 1. Prerequisites Verification

- [ ] **Terraform installed** (`terraform version` ≥ 1.0)
  ```bash
  terraform version
  ```

- [ ] **Google Cloud SDK installed** (`gcloud version` ≥ 400)
  ```bash
  gcloud version
  ```

- [ ] **SSH client available**
  ```bash
  which ssh
  which ssh-keygen
  ```

- [ ] **curl installed** (for testing)
  ```bash
  which curl
  ```

- [ ] **jq installed** (optional, for JSON parsing)
  ```bash
  which jq  # Not required but helpful
  ```

- [ ] **GCP account with active billing**
  - Open https://console.cloud.google.com
  - Verify billing is enabled

- [ ] **GCP project selected**
  ```bash
  gcloud projects list
  gcloud config set project YOUR_PROJECT_ID
  gcloud auth list
  ```

---

## 2. GCP Project Configuration

- [ ] **APIs will be enabled automatically by Terraform** (Compute, IAM, Logging)
  - No manual action needed - verify after deployment with:
    ```bash
    gcloud services list --enabled
    ```

- [ ] **Service quotas verified**
  - Check: https://console.cloud.google.com/iam-admin/quotas
  - Ensure Compute API quotas are sufficient

- [ ] **Billing account linked**
  - Verify: https://console.cloud.google.com/billing

---

## 3. Google OAuth Setup (CRITICAL ⭐)

**⚠️ This MUST be completed before terraform apply**

- [ ] **OAuth consent screen created**
  - Navigate: APIs & Services → OAuth consent screen
  - Type: External
  - App name: "PreProd Environment"
  - Support email: Your email
  - Developer contact: Your email
  - Scopes: userinfo.email, userinfo.profile

- [ ] **OAuth 2.0 credentials created**
  - Navigate: APIs & Services → Credentials
  - Create OAuth client ID (Web application)
  - Name: "Grafana PreProd"

- [ ] **OAuth Client ID saved** ✅
  ```
  Client ID: 12345678901-abcdefgh.apps.googleusercontent.com
  ```
  - [ ] Stored securely (not in git)
  - [ ] Test users added (if external)

- [ ] **OAuth Client Secret saved** ✅
  ```
  Client Secret: GOCSPX-xxxxxxxxxxxxxxxxxxxx
  ```
  - [ ] Stored securely (not in git)
  - [ ] Never committed to version control

- [ ] **OAuth Redirect URIs configured**
  - [ ] `http://YOUR_NGINX_PUBLIC_IP/grafana/login/google`
  - [ ] `http://YOUR_NGINX_PUBLIC_IP:3000/login/google`
  - [ ] `http://localhost:3000/login/google`
  - [ ] `http://localhost/grafana/login/google`

- [ ] **JavaScript Origin URLs configured**
  - [ ] `http://YOUR_NGINX_PUBLIC_IP`
  - [ ] `http://localhost:3000`
  - [ ] `http://localhost`

---

## 4. SSH Key Configuration

- [ ] **SSH key pair generated** (if needed)
  ```bash
  ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa -N ""
  ```

- [ ] **Public key extracted**
  ```bash
  cat ~/.ssh/id_rsa.pub
  ```
  - [ ] Saved to a temporary location
  - [ ] Ready to paste into terraform.tfvars

- [ ] **Private key permissions correct**
  ```bash
  chmod 600 ~/.ssh/id_rsa
  chmod 644 ~/.ssh/id_rsa.pub
  ```

- [ ] **SSH key tested** (optional)
  ```bash
  ssh -i ~/.ssh/id_rsa localhost
  ```

---

## 5. Terraform Configuration

- [ ] **terraform.tfvars.example reviewed**
  ```bash
  cat terraform.tfvars.example
  ```

- [ ] **terraform.tfvars created**
  ```bash
  cp terraform.tfvars.example terraform.tfvars
  ```

- [ ] **Project ID entered**
  ```hcl
  project_id = "my-project-12345"
  ```

- [ ] **SSH public key entered**
  ```hcl
  ssh_public_key = "ssh-rsa AAAB3Nz... your@host"
  ```

- [ ] **Grafana OAuth Client ID entered**
  ```hcl
  grafana_google_client_id = "12345678901-abcdefgh.apps.googleusercontent.com"
  ```

- [ ] **Grafana OAuth Client Secret entered**
  ```hcl
  grafana_google_client_secret = "GOCSPX-xxxxxxxxxxx"
  ```

- [ ] **Region verified** (default: europe-west4)
  ```hcl
  region = "europe-west4"  # Or your preferred region
  ```

- [ ] **terraform.tfvars added to .gitignore**
  - Already done, but verify:
    ```bash
    grep "terraform.tfvars" .gitignore
    ```

---

## 6. Pre-Deployment Validation

- [ ] **Terraform syntax validated**
  ```bash
  terraform validate
  ```
  - [ ] No errors reported

- [ ] **Code formatted correctly**
  ```bash
  terraform fmt -check -recursive .
  ```
  - [ ] All files pass format check

- [ ] **Plan generated and reviewed**
  ```bash
  terraform plan -out=tfplan
  ```
  - [ ] Creates 3 instances
  - [ ] Creates VPC & subnets
  - [ ] Creates firewall rules
  - [ ] Creates service account
  - [ ] Total resources: ~20

- [ ] **Architecture diagram reviewed**
  - [ ] Understand VPC topology
  - [ ] Understand instance placement
  - [ ] Understand network flows

- [ ] **Cost estimate reviewed**
  - Estimated: $60-80/month
  - [ ] Budget acceptable
  - [ ] Cost alerts configured

---

## 7. File Integrity Check

- [ ] **All Terraform files present**
  ```bash
  ls -lh *.tf
  ```
  - [ ] main.tf (600+ lines)
  - [ ] variables.tf
  - [ ] outputs.tf

- [ ] **All scripts present**
  ```bash
  ls -lh scripts/
  ```
  - [ ] nginx-startup.sh (150+ lines)
  - [ ] app-startup.sh (250+ lines)
  - [ ] monitoring-startup.sh (200+ lines)

- [ ] **All documentation present**
  ```bash
  ls -lh *.md
  ```
  - [ ] README.md
  - [ ] DEPLOYMENT.md ⭐
  - [ ] QUICK-REFERENCE.md
  - [ ] ARCHITECTURE.md
  - [ ] PROJECT-SUMMARY.md

- [ ] **Configuration files present**
  - [ ] terraform.tfvars.example
  - [ ] .gitlab-ci.yml
  - [ ] Makefile
  - [ ] .gitignore

---

## 8. GCP Project Permissions

- [ ] **Required roles assigned to your user**
  - [ ] `roles/compute.admin` (or `compute.instanceAdmin.v1`)
  - [ ] `roles/iam.securityAdmin` (or `iam.serviceAccountAdmin`)
  - [ ] `roles/compute.networkAdmin`
  - [ ] `roles/resourcemanager.projectIamAdmin` (for role assignments)

  Verify:
  ```bash
  gcloud projects get-iam-policy PROJECT_ID
  ```

- [ ] **Service account creation permission**
  - Verify in IAM → Roles: `Service Account Admin`

---

## 9. Network & Firewall Pre-checks

- [ ] **Reserved IPs verified**
  ```bash
  gcloud compute addresses list
  ```
  - No conflicts with public IP allocation

- [ ] **VPC quota verified**
  - Custom VPCs allowed: ≥ 1
  - Subnets allowed: ≥ 2

- [ ] **Firewall rules quota verified**
  - Firewall rules allowed: ≥ 5

---

## 10. Deployment Readiness

- [ ] **All documentation read**
  - [ ] README.md (overview)
  - [ ] DEPLOYMENT.md (detailed steps)
  - [ ] ARCHITECTURE.md (infrastructure)

- [ ] **Command reference prepared**
  ```bash
  # Have these commands ready
  terraform init
  terraform plan
  terraform apply
  terraform output
  ```

- [ ] **Post-deployment testing planned**
  - [ ] Know how to SSH to instances
  - [ ] Know URLs to test
  - [ ] Know how to check logs

- [ ] **Backup plan created**
  - [ ] Know how to destroy if needed
  - [ ] Know how to backup state file

---

## 11. Documentation & Notes

- [ ] **Project details saved**
  - [ ] Project ID: _________________
  - [ ] Region: _________________
  - [ ] OAuth Client ID: _________________
  - [ ] SSH key location: _________________
  - [ ] GCP Console link: https://console.cloud.google.com/project/_________

- [ ] **Important URLs saved**
  - [ ] GCP Console: https://console.cloud.google.com
  - [ ] OAuth config: https://console.cloud.google.com/apis/credentials
  - [ ] Cloud Monitoring: https://console.cloud.google.com/monitoring
  - [ ] Cloud Logging: https://console.cloud.google.com/logs

- [ ] **Post-deployment contacts**
  - [ ] Cloud support email (if applicable)
  - [ ] Team members to notify
  - [ ] Escalation procedure

---

## 12. Final Security Checks

- [ ] **Secrets NOT in version control**
  ```bash
  grep -r "GF_AUTH_GOOGLE" .git/ 2>/dev/null || echo "✓ Safe"
  grep -r "ssh-rsa" .git/ 2>/dev/null || echo "✓ Safe"
  ```

- [ ] **Sensitive files have correct permissions**
  ```bash
  ls -la ~/.ssh/id_rsa*  # Should be 600/644
  ls -la terraform.tfvars 2>/dev/null || echo "Not created yet"
  ```

- [ ] **.gitignore verified**
  ```bash
  cat .gitignore | grep -E "tfstate|tfvars|ssh"
  ```

- [ ] **No hardcoded credentials in code**
  ```bash
  grep -r "GOCSPX-" . --exclude-dir=.git || echo "✓ Safe"
  grep -r "GF_AUTH_GOOGLE_CLIENT_SECRET=" . --exclude-dir=.git || echo "✓ Safe"
  ```

- [ ] **Service account keys secured**
  - Non-existent: Is this correct?
  - Or: Secured in password manager

---

## 🚀 Ready to Deploy!

If all checkboxes above are checked ✓, you're ready to proceed:

```bash
# Step 1: Initialize Terraform
terraform init

# Step 2: Verify plan
terraform plan -out=tfplan

# Step 3: Deploy infrastructure
terraform apply tfplan

# Step 4: Wait for completion (~2-3 minutes)
# Step 5: View outputs
terraform output

# Step 6: Test services
NGINX_IP=$(terraform output -raw nginx_public_ip)
curl http://$NGINX_IP/health
```

---

## 📋 Post-Deployment Checklist

After `terraform apply` succeeds:

- [ ] **Outputs displayed**
  ```bash
  terraform output
  ```

- [ ] **Nginx IP obtained**
  ```bash
  NGINX_IP=$(terraform output -raw nginx_public_ip)
  echo $NGINX_IP
  ```

- [ ] **Health check passed**
  ```bash
  curl http://$NGINX_IP/health
  ```

- [ ] **API responding**
  ```bash
  curl http://$NGINX_IP/api/status
  ```

- [ ] **Grafana accessible**
  ```bash
  open http://$NGINX_IP/grafana/
  ```

- [ ] **Grafana OAuth login tested**
  - Click "Sign in with Google"
  - Authenticate with your Google account
  - Verify dashboard loads

- [ ] **Prometheus metrics collected**
  - Grafana → Explore → Prometheus
  - Query test: `up`
  - Should show app target

- [ ] **Instance status verified**
  ```bash
  gcloud compute instances list
  ```
  - All 3 instances: RUNNING

- [ ] **Firewall rules verified**
  ```bash
  gcloud compute firewall-rules list
  ```
  - All 3 rules: ACTIVE

- [ ] **Network topology verified**
  ```bash
  gcloud compute networks list
  gcloud compute networks subnets list
  ```
  - VPC created, subnets created

---

## 🚨 If Something Goes Wrong

1. **Check logs immediately**
   ```bash
   # Startup script logs
   gcloud compute instances get-serial-port-output \
     nginx-proxy-preprod --zone=europe-west4-a
   ```

2. **Review error message**
   - Read terraform error output
   - Check GCP Console for resource errors

3. **Consult documentation**
   - DEPLOYMENT.md → Troubleshooting section

4. **Destroy and retry**
   ```bash
   terraform destroy -auto-approve
   # Fix issues
   terraform apply
   ```

---

## ✅ Success Criteria

Your deployment is successful when:
- ✅ All 3 instances created and RUNNING
- ✅ Nginx responds to HTTP requests
- ✅ Grafana accessible and OAuth working
- ✅ Prometheus scraping metrics
- ✅ Dashboard displays data
- ✅ All firewall rules active
- ✅ Cloud NAT working (private subnet egress)
- ✅ SSH access working (direct & IAP)

---

**Last Updated**: April 2026
**Checklist Version**: 1.0
