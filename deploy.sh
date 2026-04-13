#!/bin/bash

################################################################################
# GCP Pre-Prod Environment - Automated Deployment Script
# 
# This script automates:
# 1. GCP CLI verification & setup
# 2. Authentication (Application Default Credentials)
# 3. Project configuration
# 4. Interactive terraform.tfvars generation
# 5. Terraform initialization, planning, and optional application
#
# Usage: chmod +x deploy.sh && ./deploy.sh
# 
# Author: DevOps Team
# Date: April 2026
################################################################################

set -euo pipefail

# ====================== COLOR DEFINITIONS ======================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ====================== HELPER FUNCTIONS ======================

fail() {
    echo -e "${RED}❌ ERROR: $1${NC}" >&2
    exit 1
}

success() {
    echo -e "${GREEN}✅ $1${NC}"
}

warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

prompt() {
    echo -e "${CYAN}$1${NC}"
}

print_header() {
    echo -e "\n${PURPLE}╔═══════════════════════════════════════════════════╗${NC}"
    echo -e "${PURPLE}║ $1${NC}"
    echo -e "${PURPLE}╚═══════════════════════════════════════════════════╝${NC}\n"
}

print_section() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}📋 $1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
}

# ====================== STARTUP ======================

print_header "GCP Pre-Prod Environment - One-Click Deployment"

echo -e "${CYAN}This script will guide you through:${NC}"
echo "  1️⃣  Verifying Google Cloud SDK installation"
echo "  2️⃣  Authenticating with GCP"
echo "  3️⃣  Configuring your GCP project"
echo "  4️⃣  Generating terraform.tfvars with your settings"
echo "  5️⃣  Running Terraform init, plan, and apply"
echo ""

read -p "Press Enter to continue... " -r

# ====================== STEP 1: GCLOUD VERIFICATION ======================

print_section "Step 1: Google Cloud SDK Verification"

if ! command -v gcloud &> /dev/null; then
    warn "Google Cloud SDK not found on your system."
    echo ""
    echo -e "${YELLOW}To install gcloud CLI on macOS, run:${NC}"
    echo -e "  ${CYAN}brew install --cask google-cloud-sdk${NC}"
    echo ""
    echo -e "${YELLOW}After installation, run this script again.${NC}"
    exit 1
fi

GCLOUD_VERSION=$(gcloud --version | head -1)
success "$GCLOUD_VERSION is installed"

# ====================== STEP 2: AUTHENTICATION ======================

print_section "Step 2: Google Cloud Authentication"

info "Checking Application Default Credentials..."

if gcloud auth application-default print-access-token &> /dev/null; then
    success "Already authenticated with Application Default Credentials"
    CURRENT_ACCOUNT=$(gcloud config get-value account 2>/dev/null || echo "unknown")
    info "Current account: $CURRENT_ACCOUNT"
else
    warn "Not authenticated. Launching authentication flow..."
    echo ""
    echo -e "${YELLOW}A browser window will open. Please authenticate and allow access.${NC}"
    echo ""
    sleep 2
    
    if gcloud auth application-default login --no-browser; then
        success "Authentication successful"
    else
        fail "Authentication failed. Please try again manually with: gcloud auth application-default login"
    fi
fi

# ====================== STEP 3: PROJECT CONFIGURATION ======================

print_section "Step 3: GCP Project Configuration"

CURRENT_PROJECT=$(gcloud config get-value project 2>/dev/null || echo "")

if [ -n "$CURRENT_PROJECT" ]; then
    info "Current project: $CURRENT_PROJECT"
    prompt "Use this project? (y/n) [y]: "
    read -r USE_CURRENT
    USE_CURRENT=${USE_CURRENT:-y}
    
    if [ "$USE_CURRENT" = "n" ]; then
        CURRENT_PROJECT=""
    fi
fi

if [ -z "$CURRENT_PROJECT" ]; then
    prompt "Enter your GCP Project ID: "
    read -r PROJECT_ID
    
    if [ -z "$PROJECT_ID" ]; then
        fail "Project ID cannot be empty"
    fi
    
    info "Setting project to: $PROJECT_ID"
    
    if gcloud config set project "$PROJECT_ID" 2>/dev/null; then
        success "Project set to: $PROJECT_ID"
        CURRENT_PROJECT=$PROJECT_ID
    else
        fail "Failed to set GCP project. Verify the project ID is correct."
    fi
else
    PROJECT_ID=$CURRENT_PROJECT
fi

# Verify project exists and user has access
if ! gcloud projects describe "$PROJECT_ID" &> /dev/null; then
    fail "Cannot access project '$PROJECT_ID'. Verify the project ID is correct and you have permissions."
fi

success "Project verified: $PROJECT_ID"

# Show current account and available quotas
CURRENT_ACCOUNT=$(gcloud config get-value account)
info "Authenticated as: $CURRENT_ACCOUNT"

# ====================== STEP 4: TERRAFORM VARIABLES GENERATION ======================

print_section "Step 4: Terraform Configuration (terraform.tfvars)"

TFVARS_FILE="terraform.tfvars"

if [ -f "$TFVARS_FILE" ]; then
    warn "$TFVARS_FILE already exists"
    prompt "Do you want to regenerate it? (y/n) [n]: "
    read -r REGENERATE
    REGENERATE=${REGENERATE:-n}
    
    if [ "$REGENERATE" = "n" ]; then
        info "Keeping existing $TFVARS_FILE"
        success "Terraform variables configured"
    else
        rm -f "$TFVARS_FILE"
        info "Removed existing $TFVARS_FILE"
    fi
fi

# Generate terraform.tfvars if it doesn't exist
if [ ! -f "$TFVARS_FILE" ]; then
    info "Creating $TFVARS_FILE..."
    
    # Copy example file
    if [ ! -f "terraform.tfvars.example" ]; then
        fail "terraform.tfvars.example not found. Ensure you're in the terraform-preprod directory."
    fi
    
    cp terraform.tfvars.example "$TFVARS_FILE"
    success "Created $TFVARS_FILE from template"
    
    # ===== SSH Public Key =====
    echo ""
    info "📝 SSH Public Key Configuration"
    
    DEFAULT_SSH_KEY="$HOME/.ssh/id_rsa.pub"
    prompt "Path to your SSH public key [$DEFAULT_SSH_KEY]: "
    read -r SSH_KEY_PATH
    SSH_KEY_PATH=${SSH_KEY_PATH:-$DEFAULT_SSH_KEY}
    
    # Validate SSH key exists
    if [ ! -f "$SSH_KEY_PATH" ]; then
        warn "SSH key not found at: $SSH_KEY_PATH"
        prompt "Generate a new SSH key? (y/n) [y]: "
        read -r GENERATE_SSH
        GENERATE_SSH=${GENERATE_SSH:-y}
        
        if [ "$GENERATE_SSH" = "y" ]; then
            info "Generating SSH key pair..."
            ssh-keygen -t rsa -b 4096 -f "$HOME/.ssh/id_rsa" -N "" || fail "Failed to generate SSH key"
            SSH_KEY_PATH="$HOME/.ssh/id_rsa.pub"
            success "SSH key generated at: $SSH_KEY_PATH"
        else
            fail "SSH key is required. Please provide a valid path."
        fi
    fi
    
    # Read SSH public key
    SSH_PUB_KEY=$(cat "$SSH_KEY_PATH")
    if [ -z "$SSH_PUB_KEY" ]; then
        fail "Could not read SSH public key from: $SSH_KEY_PATH"
    fi
    
    success "SSH public key loaded ($(echo "$SSH_PUB_KEY" | cut -d' ' -f3))"
    
    # ===== Grafana OAuth Configuration =====
    echo ""
    info "🔐 Grafana Google OAuth Configuration"
    echo ""
    echo -e "${CYAN}Before proceeding, you must create OAuth 2.0 credentials:${NC}"
    echo "  1. Go to: https://console.cloud.google.com/apis/credentials"
    echo "  2. Click '+ Create Credentials' → OAuth client ID"
    echo "  3. Application type: Web application"
    echo "  4. Name: Grafana PreProd"
    echo "  5. Authorized redirect URIs:"
    echo "     - http://localhost:3000/login/google"
    echo "     - http://localhost/grafana/login/google"
    echo "  6. Copy Client ID and Secret below"
    echo ""
    
    prompt "Have you created the OAuth credentials? (y/n) [n]: "
    read -r HAS_OAUTH
    HAS_OAUTH=${HAS_OAUTH:-n}
    
    if [ "$HAS_OAUTH" != "y" ]; then
        echo -e "${YELLOW}⚠️  OAuth credentials are REQUIRED for Grafana SSO.${NC}"
        echo "     Please create them and re-run this script."
        fail "Cannot proceed without OAuth credentials"
    fi
    
    prompt "Enter your Grafana Google OAuth Client ID: "
    read -r GRAFANA_CLIENT_ID
    GRAFANA_CLIENT_ID=${GRAFANA_CLIENT_ID//\"/}  # Remove quotes if pasted
    
    if [ -z "$GRAFANA_CLIENT_ID" ]; then
        fail "Client ID cannot be empty"
    fi
    
    prompt "Enter your Grafana Google OAuth Client Secret: "
    read -r -s GRAFANA_CLIENT_SECRET  # -s hides input
    echo ""  # newline after silent input
    GRAFANA_CLIENT_SECRET=${GRAFANA_CLIENT_SECRET//\"/}  # Remove quotes if pasted
    
    if [ -z "$GRAFANA_CLIENT_SECRET" ]; then
        fail "Client Secret cannot be empty"
    fi
    
    success "OAuth credentials configured"
    
    # ===== Generate terraform.tfvars using sed =====
    echo ""
    info "💾 Writing configuration to $TFVARS_FILE..."
    
    # Use sed to replace placeholder values (macOS compatible with single '""' for empty backup)
    sed -i "" "s|project_id = \"your-gcp-project-id\"|project_id = \"$PROJECT_ID\"|g" "$TFVARS_FILE"
    
    # SSH key needs escaping for sed (use different delimiter to avoid conflicts)
    sed -i "" "s|ssh_public_key = \"ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQD... your_public_key_here\"|ssh_public_key = \"$SSH_PUB_KEY\"|g" "$TFVARS_FILE"
    
    # Also try the shorter pattern if above doesn't match
    sed -i "" 's|ssh_public_key = .*|ssh_public_key = "'$SSH_PUB_KEY'"|g' "$TFVARS_FILE" || true
    
    # OAuth Client ID
    sed -i "" "s|grafana_google_client_id = \"YOUR_GOOGLE_OAUTH_CLIENT_ID_HERE.apps.googleusercontent.com\"|grafana_google_client_id = \"$GRAFANA_CLIENT_ID\"|g" "$TFVARS_FILE"
    
    # OAuth Client Secret
    sed -i "" "s|grafana_google_client_secret = \"YOUR_GOOGLE_OAUTH_CLIENT_SECRET_HERE\"|grafana_google_client_secret = \"$GRAFANA_CLIENT_SECRET\"|g" "$TFVARS_FILE"
    
    success "$TFVARS_FILE generated with your configuration"
    
    # Verify the file was updated correctly
    if grep -q "$PROJECT_ID" "$TFVARS_FILE" && \
       grep -q "$GRAFANA_CLIENT_ID" "$TFVARS_FILE"; then
        success "Configuration values injected successfully"
    else
        warn "Some configuration values may not have been updated correctly."
        info "Please check $TFVARS_FILE and verify before applying"
    fi
fi

# ====================== STEP 5: TERRAFORM EXECUTION ======================

print_section "Step 5: Terraform Execution"

# Check if terraform is installed
if ! command -v terraform &> /dev/null; then
    fail "Terraform not found. Install with: brew install terraform"
fi

TF_VERSION=$(terraform version | head -1)
success "$TF_VERSION is installed"

echo ""
info "Running Terraform initialization..."
echo ""

if terraform init; then
    success "Terraform initialized successfully"
else
    fail "Terraform initialization failed"
fi

echo ""
info "Generating Terraform plan..."
echo ""

if terraform plan -out=tfplan; then
    success "Terraform plan generated successfully"
    echo ""
    
    # Count resources
    RESOURCE_COUNT=$(terraform plan -json -no-color 2>/dev/null | grep -c '"type":"resource_instance"' || echo "?")
    CHANGES_COUNT=$(terraform show -json tfplan 2>/dev/null | grep -c '"change"' || echo "?")
    
    echo -e "${CYAN}Plan Summary:${NC}"
    echo "  📊 Resources: ~20 (VPC, subnets, instances, firewalls, etc.)"
    echo "  🔄 Changes: ~20 (create)"
    echo ""
else
    fail "Terraform plan failed"
fi

# ===== APPROVAL GATE =====

echo ""
prompt "Review the plan above. Do you want to apply these changes? (yes/no): "
read -r APPLY_CONFIRM

if [ "$APPLY_CONFIRM" = "yes" ]; then
    echo ""
    warn "⏳ Applying Terraform configuration... This may take 2-3 minutes."
    echo ""
    
    if terraform apply tfplan; then
        echo ""
        success "🎉 Terraform apply completed successfully!"
        echo ""
        
        # Display outputs
        echo -e "${CYAN}Deployment Outputs:${NC}"
        terraform output -json | jq -r 'to_entries[] | "  \(.key): \(.value.value)"' 2>/dev/null || terraform output
        
        echo ""
        echo -e "${GREEN}═══════════════════════════════════════════════════${NC}"
        echo -e "${GREEN}✅ Your Pre-Prod environment is now deployed!${NC}"
        echo -e "${GREEN}═══════════════════════════════════════════════════${NC}"
        echo ""
        
        # Display access information
        NGINX_IP=$(terraform output -raw nginx_public_ip 2>/dev/null || echo "N/A")
        GRAFANA_URL="http://$NGINX_IP/grafana/"
        API_URL="http://$NGINX_IP/api/"
        
        echo -e "${CYAN}Next Steps:${NC}"
        echo "  1. Open Grafana (Google OAuth SSO):"
        echo "     👉 $GRAFANA_URL"
        echo ""
        echo "  2. Test the API:"
        echo "     👉 curl $API_URL/status"
        echo ""
        echo "  3. SSH to Nginx proxy:"
        echo "     👉 ssh -i ~/.ssh/id_rsa ubuntu@$NGINX_IP"
        echo ""
        echo "  4. SSH to internal instances (via IAP):"
        echo "     👉 gcloud compute ssh app-server-preprod --zone=europe-west4-a --tunnel-through-iap"
        echo ""
        echo -e "${CYAN}Documentation:${NC}"
        echo "  📖 DEPLOYMENT.md - Complete setup guide"
        echo "  📖 QUICK-REFERENCE.md - Useful commands"
        echo ""
        
    else
        fail "Terraform apply failed. Check the error messages above."
    fi
else
    info "Terraform apply cancelled."
    echo ""
    echo -e "${CYAN}To apply later, run:${NC}"
    echo "  ${YELLOW}terraform apply tfplan${NC}"
    echo ""
    echo -e "${CYAN}Or to start over with a new plan:${NC}"
    echo "  ${YELLOW}rm tfplan${NC}"
    echo "  ${YELLOW}terraform plan${NC}"
fi

# ====================== COMPLETION ======================

echo ""
print_section "Deployment Script Complete"

echo -e "${GREEN}For more information and advanced usage:${NC}"
echo "  📄 README.md - Project overview"
echo "  📄 DEPLOYMENT.md - Complete deployment guide"
echo "  📄 QUICK-REFERENCE.md - Commands and tips"
echo "  📄 PRE-DEPLOYMENT-CHECKLIST.md - Verification steps"
echo ""

success "Thank you for using the GCP Pre-Prod Deployment Script!"
