# 🚀 ONE-CLICK DEPLOYMENT GUIDE

## Overview

The `deploy.sh` script is the **orchestration bridge** between your local macOS environment and the complete GCP Pre-Prod infrastructure. It automates all pre-flight checks, credential handling, and Terraform execution in a single command.

### What This Script Solves

| Problem | Solution |
|---------|----------|
| gcloud not installed | Auto-detects and provides brew install command |
| Authentication fails | Auto-launches ADC (Application Default Credentials) login flow |
| Project not set | Interactive project selection/configuration |
| SSH key missing | Auto-generates if needed, validates before use |
| OAuth secrets lost | Interactive prompts with validation |
| terraform.tfvars errors | Auto-generates with user inputs via sed |
| Terraform syntax issues | Validates before running apply |

---

## Quick Start (5 minutes)

### Step 1: Make Script Executable
```bash
chmod +x deploy.sh
```

### Step 2: Prepare OAuth Credentials (10 minutes)
Before running the script, create Google OAuth credentials:

1. Go to: https://console.cloud.google.com/apis/credentials
2. Click **+ Create Credentials** → **OAuth client ID**
3. Select **Web application**
4. Set **Authorized redirect URIs** to:
   - `http://localhost:3000/login/google`
   - `http://localhost/grafana/login/google`
5. Copy the **Client ID** and **Client Secret**
6. Keep browser tab open for reference

### Step 3: Run Deployment Script
```bash
./deploy.sh
```

### Step 4: Follow Interactive Prompts
The script will guide you through:
- ✅ GCP CLI verification
- ✅ Authentication setup
- ✅ Project configuration
- ✅ SSH key setup
- ✅ OAuth credentials input
- ✅ Terraform plan & apply

---

## What Happens When You Run `./deploy.sh`

```
┌─────────────────────────────────────────────────────────────┐
│ 🚀 GCP Pre-Prod Environment - One-Click Deployment         │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Step 1: Verify gcloud CLI Installation                     │
│ └─ If missing: Show brew install command                   │
│ └─ If found: Display version & continue                    │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Step 2: Application Default Credentials (ADC)              │
│ └─ Try: gcloud auth application-default print-access-token│
│ └─ If fails: Auto-launch: gcloud auth application-default  │
│   login (opens browser)                                     │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Step 3: GCP Project Configuration                          │
│ └─ Detect current project (if any)                         │
│ └─ Prompt: Use it or enter new project ID                 │
│ └─ Validate: gcloud projects describe <PROJECT_ID>        │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Step 4: Interactive terraform.tfvars Generation            │
│ ├─ Prompt: SSH public key path (default: ~/.ssh/id_rsa.pub)│
│ │ └─ Validate: File exists, read contents                 │
│ │ └─ Generate SSH key if missing                          │
│ ├─ Prompt: Grafana OAuth Client ID                         │
│ ├─ Prompt: Grafana OAuth Client Secret (hidden input)     │
│ └─ Inject: Use sed to populate terraform.tfvars           │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Step 5: Terraform Execution                                │
│ ├─ Run: terraform init                                     │
│ ├─ Run: terraform plan -out=tfplan                         │
│ └─ Prompt: Apply changes? (yes/no)                         │
│  └─ Run: terraform apply tfplan                            │
└─────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ ✅ DEPLOYMENT COMPLETE!                                    │
│                                                             │
│ Outputs Displayed:                                          │
│ - NGINX Public IP                                           │
│ - Grafana URL  🌐 http://<IP>/grafana/                    │
│ - API URL      🔌 http://<IP>/api/                         │
│ - SSH Commands 🔐                                           │
└─────────────────────────────────────────────────────────────┘
```

---

## Features Explained

### 🔴 Feature: GCP CLI Auto-Installation Hint
```bash
# If gcloud not found:
❌ ERROR: Google Cloud SDK not found
To install gcloud CLI on macOS, run:
  brew install --cask google-cloud-sdk
```

### 🟢 Feature: Automatic Authentication
```bash
# If not authenticated:
⚠️  Not authenticated. Launching authentication flow...
[Browser opens - you authenticate]
✅ Authentication successful
```

### 🟡 Feature: Interactive SSH Key Setup
```bash
ℹ️  📝 SSH Public Key Configuration
Path to your SSH public key [~/.ssh/id_rsa.pub]: 
[If key doesn't exist]
⚠️  SSH key not found. Generate new one? (y/n) [y]: y
✅ SSH key generated at: ~/.ssh/id_rsa.pub
```

### 🔵 Feature: OAuth Credential Input (Hidden)
```bash
ℹ️  🔐 Grafana Google OAuth Configuration
Have you created the OAuth credentials? (y/n) [n]: y
Enter your Grafana Google OAuth Client ID: 
123456789-xxxx.apps.googleusercontent.com
Enter your Grafana Google OAuth Client Secret: 
[Hidden input - asterisks shown, no echo]
✅ OAuth credentials configured
```

### 🟣 Feature: Terraform Plan Review
```bash
ℹ️  Generating Terraform plan...
Terraform will perform the following actions:
  # google_compute_instance.nginx_proxy will be created
  + resource "google_compute_instance" "nginx_proxy" {
      ...
    }

Plan Summary:
  📊 Resources: ~20
  🔄 Changes: ~20 (create)

Review the plan above. Do you want to apply these changes? (yes/no): yes
```

### ✅ Feature: Final Output Summary
```bash
🎉 Terraform apply completed successfully!

Deployment Outputs:
  grafana_access_url: http://35.235.x.x/grafana/
  api_base_url: http://35.235.x.x/api/
  nginx_public_ip: 35.235.x.x
  ssh_commands: (App server via IAP, etc.)

Next Steps:
  1. Open Grafana: http://35.235.x.x/grafana/
  2. Test API: curl http://35.235.x.x/api/status
  3. SSH to proxy: ssh -i ~/.ssh/id_rsa ubuntu@35.235.x.x
```

---

## macOS Compatibility Notes

### GNU vs BSD sed
The script uses **macOS-compatible sed syntax** (BSD sed, not GNU):
```bash
# macOS (BSD sed) - always uses -i "" for in-place edit
sed -i "" 's/pattern/replacement/g' file

# Linux (GNU sed) - uses -i without quotes
sed -i 's/pattern/replacement/g' file
```

This script uses `sed -i ""` which works on macOS. ✅

### Zsh vs Bash
The script uses `#!/bin/bash` shebang. While modern macOS ships with zsh as default shell, bash still works fine for this script. The script is compatible with both.

### Color Support
The script uses ANSI escape codes for colors, which are fully supported on:
- ✅ macOS Terminal.app
- ✅ iTerm2
- ✅ VS Code integrated terminal
- ✅ Any POSIX terminal

---

## Troubleshooting

### Issue: "gcloud: command not found"
**Solution**: Install Google Cloud SDK
```bash
brew install --cask google-cloud-sdk
```

### Issue: "Authentication failed"
**Solution**: Manually authenticate
```bash
gcloud auth application-default login
./deploy.sh
```

### Issue: "SSH key not found"
**Solution**: Generate new key when prompted
```
⚠️  SSH key not found. Generate new one? (y/n) [y]: y
```

### Issue: "Could not find terraform"
**Solution**: Install Terraform
```bash
brew install terraform
```

### Issue: "Projects not found" error
**Solution**: Verify you're using correct project ID
```bash
gcloud projects list
./deploy.sh
# Enter correct project ID when prompted
```

### Issue: "terraform.tfvars values not injected"
**Solution**: Manually verify and edit file
```bash
nano terraform.tfvars
# Ensure all values are present
```

---

## Advanced Usage

### Run Without Interactive Prompts (Requires Manual Setup)
```bash
# If you already have terraform.tfvars configured:
cd terraform-preprod
terraform init
terraform plan
terraform apply
```

### Regenerate Configuration
```bash
rm terraform.tfvars
./deploy.sh
# Script will regenerate from scratch
```

### Destroy Infrastructure
```bash
terraform destroy
# Or interactively via script (using Makefile)
make destroy
```

### Debug Mode
```bash
# Enable verbose output
TF_LOG=DEBUG ./deploy.sh
```

---

## Security Best Practices

### What the Script Does Securely

✅ **Hidden Input for Secrets**
```bash
# OAuth secret uses -s flag to hide input
read -r -s GRAFANA_CLIENT_SECRET
# No echo, asterisks not shown
```

✅ **Validation Before Use**
```bash
# SSH key file existence checked
# Project access verified
# OAuth secrets not empty-checked
```

✅ **No Hardcoding**
```bash
# All secrets injected via sed from user input
# No default values in code
```

✅ **.gitignore Protection**
```bash
# terraform.tfvars is in .gitignore
# SSH keys are in .gitignore
# .terraform/ state is in .gitignore
```

### What You Must Do Securely

⚠️ **Never commit terraform.tfvars** to Git
```bash
# Verify it's in .gitignore
grep terraform.tfvars .gitignore
```

⚠️ **Keep OAuth secrets private**
```bash
# Don't copy/paste Client Secret anywhere unsafe
# Store securely if you need to reference later
```

⚠️ **Protect SSH keys**
```bash
# Ensure proper permissions
chmod 600 ~/.ssh/id_rsa
chmod 644 ~/.ssh/id_rsa.pub
```

---

## Integration with CI/CD

### GitLab CI Integration
The `deploy.sh` script is local-only. For CI/CD pipelines, use `.gitlab-ci.yml`:

```bash
# Local development
./deploy.sh

# GitLab CI/CD
git push origin main
# Pipeline runs .gitlab-ci.yml stages
```

### Using Both Together
```
Local Development:
  ./deploy.sh → terraform apply

GitLab CI/CD:
  git push → terraform plan (auto)
           → terraform apply (manual approval)
```

---

## What Makes This A One-Click Solution

### ✅ Eliminates These Friction Points

**Before (Without Script)**:
```
Manual Steps:
1. brew install google-cloud-sdk
2. gcloud auth login
3. gcloud auth application-default login
4. gcloud config set project
5. cp terraform.tfvars.example terraform.tfvars
6. nano terraform.tfvars (manually edit, prone to errors)
7. Read SSH key manually
8. Paste OAuth credentials
9. terraform init
10. terraform plan
11. Review and run terraform apply

Issues:
- Easy to skip steps
- OAuth secret lost/forgotten
- SSH key path wrong
- Project context lost
- Missing auth invalidates all steps below
```

**After (With Script)**:
```
Single Command: ./deploy.sh

Automatic Steps:
1. ✅ Detects gcloud, installs if needed
2. ✅ Auto-authenticates if needed (ADC)
3. ✅ Sets project context
4. ✅ Generates terraform.tfvars with validation
5. ✅ Reads SSH key programmatically
6. ✅ Prompts for OAuth (with instructions)
7. ✅ Injects credentials via sed
8. ✅ Validates before Terraform runs
9. ✅ Runs init → plan → apply (with approval gate)
10. ✅ Shows final outputs

Guarantees:
- Steps cannot be skipped
- Validation prevents errors
- Hidden input for secrets
- Proper sed (macOS compatible)
- Error handling at each stage
```

---

## Success Criteria

After running `./deploy.sh`, you should see:

```
✅ Terraform initialized successfully
✅ Terraform plan generated successfully
✅ Terraform apply completed successfully!
🎉 Your Pre-Prod environment is now deployed!

Deployment Outputs:
  grafana_access_url: http://35.235.x.x/grafana/
  nginx_public_ip: 35.235.x.x
  api_base_url: http://35.235.x.x/api/
```

Then immediately:
```bash
# Test health
NGINX_IP=$(terraform output -raw nginx_public_ip)
curl http://$NGINX_IP/health
# Should return: {"status": "healthy"}
```

---

## Next Steps After Deploy

1. **Access Grafana with OAuth Login**
   ```
   http://<NGINX_IP>/grafana/
   Click "Sign in with Google"
   Authenticate with your Google account
   ```

2. **View Dashboard**
   ```
   Grafana → Dashboards → PreProd Monitoring
   ```

3. **Test API**
   ```bash
   curl http://$NGINX_IP/api/status
   curl http://$NGINX_IP/api/data
   ```

4. **SSH Into Instances**
   ```bash
   # Nginx proxy (direct)
   ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP
   
   # App server (via IAP)
   gcloud compute ssh app-server-preprod --zone=europe-west4-a --tunnel-through-iap
   ```

5. **Monitor Logs**
   ```bash
   # Startup script logs
   gcloud compute instances get-serial-port-output nginx-proxy-preprod --zone=europe-west4-a
   ```

---

## Summary

The `deploy.sh` script bridges the gap between your local macOS development environment and GCP infrastructure by:

1. **Automating prerequisite checks** (gcloud, terraform, permissions)
2. **Managing authentication flows** (ADC login if needed)
3. **Validating inputs** (SSH key, OAuth credentials, project access)
4. **Programmatically generating config** (terraform.tfvars via sed)
5. **Orchestrating Terraform execution** (init → plan → apply with approval gate)
6. **Providing clear output** (color-coded, informative, next steps)

**Result**: A truly "one-click deployable" Pre-Prod infrastructure. ✅

---

**Usage**: `bash deploy.sh` or `./deploy.sh` (after chmod +x)

**Questions?** See DEPLOYMENT.md and QUICK-REFERENCE.md

Generated: April 2026 | Terraform Version: >= 1.0 | GCP Provider: >= 5.0
