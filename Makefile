.PHONY: help init validate plan apply destroy output clean fmt logs ssh-nginx ssh-app ssh-monitoring

# Colors for output
GREEN := \033[0;32m
YELLOW := \033[0;33m
RED := \033[0;31m
NC := \033[0m # No Color

help: ## Show this help message
	@echo "$(GREEN)GCP Pre-Prod Terraform - Available Commands$(NC)"
	@echo ""
	@echo "$(YELLOW)Setup:$(NC)"
	@echo "  make init              Initialize Terraform workspace"
	@echo "  make config            Copy and edit terraform.tfvars"
	@echo ""
	@echo "$(YELLOW)Planning & Validation:$(NC)"
	@echo "  make validate          Validate Terraform configuration"
	@echo "  make fmt               Format Terraform code"
	@echo "  make plan              Show execution plan (does not apply)"
	@echo ""
	@echo "$(YELLOW)Deployment:$(NC)"
	@echo "  make apply             Apply Terraform configuration"
	@echo "  make destroy           Destroy all resources (DESTRUCTIVE)"
	@echo ""
	@echo "$(YELLOW)Information:$(NC)"
	@echo "  make output            Display Terraform outputs"
	@echo "  make output-json       Export outputs as JSON"
	@echo "  make info              Display deployment info"
	@echo ""
	@echo "$(YELLOW)SSH Access:$(NC)"
	@echo "  make ssh-nginx         SSH to Nginx proxy (direct)"
	@echo "  make ssh-app           SSH to App server (via IAP)"
	@echo "  make ssh-monitoring    SSH to Monitoring server (via IAP)"
	@echo ""
	@echo "$(YELLOW)Testing:$(NC)"
	@echo "  make test-health       Test health endpoint"
	@echo "  make test-api          Test API endpoints"
	@echo "  make test-grafana      Display Grafana access info"
	@echo ""
	@echo "$(YELLOW)Logs & Debugging:$(NC)"
	@echo "  make logs-nginx        View Nginx startup logs"
	@echo "  make logs-app          View FastAPI logs"
	@echo "  make logs-monitoring   View monitoring stack logs"
	@echo "  make debug             Enable debug logging (TF_LOG=DEBUG)"
	@echo ""
	@echo "$(YELLOW)Cleanup:$(NC)"
	@echo "  make clean             Remove local Terraform files"
	@echo "  make clean-lock        Remove Terraform lock file"

init: ## Initialize Terraform
	@echo "$(GREEN)Initializing Terraform...$(NC)"
	terraform init
	@echo "$(GREEN)✓ Terraform initialized$(NC)"

validate: ## Validate configuration
	@echo "$(GREEN)Validating Terraform configuration...$(NC)"
	terraform validate
	@echo "$(GREEN)✓ Configuration valid$(NC)"

fmt: ## Format Terraform code
	@echo "$(GREEN)Formatting Terraform code...$(NC)"
	terraform fmt -recursive .
	@echo "$(GREEN)✓ Code formatted$(NC)"

plan: ## Show execution plan
	@echo "$(GREEN)Generating Terraform plan...$(NC)"
	terraform plan -out=tfplan
	@echo "$(GREEN)✓ Plan generated (tfplan)$(NC)"

apply: ## Apply configuration
	@echo "$(YELLOW)Applying Terraform configuration...$(NC)"
	terraform apply tfplan || terraform apply
	@echo "$(GREEN)✓ Infrastructure deployed$(NC)"
	@$(MAKE) output

destroy: ## Destroy all resources
	@echo "$(RED)WARNING: This will destroy all resources!$(NC)"
	@echo "Press Ctrl+C to cancel, or wait 5 seconds to continue..."
	@sleep 5
	terraform destroy

output: ## Show outputs
	@echo "$(GREEN)Terraform Outputs:$(NC)"
	@terraform output

output-json: ## Export outputs as JSON
	@echo "$(GREEN)Exporting outputs to outputs.json...$(NC)"
	@terraform output -json > outputs.json
	@echo "$(GREEN)✓ Outputs saved to outputs.json$(NC)"

info: ## Display deployment info
	@echo ""
	@echo "$(GREEN)=== Deployment Information ===$(NC)"
	@echo ""
	@echo "$(YELLOW)Access URLs:$(NC)"
	@echo "  Grafana:  $$(terraform output -raw grafana_access_url 2>/dev/null || echo 'N/A - deploy first')"
	@echo "  API:      $$(terraform output -raw api_base_url 2>/dev/null || echo 'N/A - deploy first')"
	@echo "  Health:   $$(terraform output -raw health_check_url 2>/dev/null || echo 'N/A - deploy first')"
	@echo ""
	@echo "$(YELLOW)Infrastructure:$(NC)"
	@echo "  Nginx IP: $$(terraform output -raw nginx_public_ip 2>/dev/null || echo 'N/A - deploy first')"
	@echo "  Region:   $$(terraform output -json 2>/dev/null | jq -r '.deployment_info.value.region // "N/A"')"
	@echo "  Project:  $$(terraform output -json 2>/dev/null | jq -r '.deployment_info.value.project_id // "N/A"')"
	@echo ""

config: ## Create terraform.tfvars
	@if [ ! -f terraform.tfvars ]; then \
		echo "$(GREEN)Creating terraform.tfvars from template...$(NC)"; \
		cp terraform.tfvars.example terraform.tfvars; \
		echo "$(YELLOW)⚠️  Edit terraform.tfvars with your values:$(NC)"; \
		echo "   nano terraform.tfvars"; \
	else \
		echo "$(YELLOW)terraform.tfvars already exists$(NC)"; \
		echo "Edit with: nano terraform.tfvars"; \
	fi

ssh-nginx: ## SSH to Nginx proxy
	@echo "$(GREEN)Connecting to Nginx proxy...$(NC)"
	@NGINX_IP=$$(terraform output -raw nginx_public_ip 2>/dev/null); \
	if [ -z "$$NGINX_IP" ]; then \
		echo "$(RED)Error: Deploy infrastructure first (make apply)$(NC)"; \
		exit 1; \
	fi; \
	echo "Using public IP: $$NGINX_IP"; \
	ssh -i ~/.ssh/id_rsa ubuntu@$$NGINX_IP

ssh-app: ## SSH to App server via IAP
	@echo "$(GREEN)Connecting to App server via IAP...$(NC)"
	@PROJECT=$$(gcloud config get-value project); \
	if [ -z "$$PROJECT" ]; then \
		echo "$(RED)Error: Set GCP project (gcloud config set project PROJECT_ID)$(NC)"; \
		exit 1; \
	fi; \
	gcloud compute ssh app-server-preprod \
		--zone=europe-west4-a \
		--project=$$PROJECT \
		--tunnel-through-iap

ssh-monitoring: ## SSH to Monitoring server via IAP
	@echo "$(GREEN)Connecting to Monitoring server via IAP...$(NC)"
	@PROJECT=$$(gcloud config get-value project); \
	if [ -z "$$PROJECT" ]; then \
		echo "$(RED)Error: Set GCP project (gcloud config set project PROJECT_ID)$(NC)"; \
		exit 1; \
	fi; \
	gcloud compute ssh monitoring-server-preprod \
		--zone=europe-west4-a \
		--project=$$PROJECT \
		--tunnel-through-iap

test-health: ## Test health endpoint
	@echo "$(GREEN)Testing health endpoint...$(NC)"
	@NGINX_IP=$$(terraform output -raw nginx_public_ip 2>/dev/null); \
	if [ -z "$$NGINX_IP" ]; then \
		echo "$(RED)Error: Deploy infrastructure first$(NC)"; \
		exit 1; \
	fi; \
	echo "$(YELLOW)Health Check: http://$$NGINX_IP/health$(NC)"; \
	curl -s http://$$NGINX_IP/health | jq . || curl -s http://$$NGINX_IP/health; \
	echo ""

test-api: ## Test API endpoints
	@echo "$(GREEN)Testing API endpoints...$(NC)"
	@NGINX_IP=$$(terraform output -raw nginx_public_ip 2>/dev/null); \
	if [ -z "$$NGINX_IP" ]; then \
		echo "$(RED)Error: Deploy infrastructure first$(NC)"; \
		exit 1; \
	fi; \
	echo ""; \
	echo "$(YELLOW)1. Root endpoint: /api$(NC)"; \
	curl -s http://$$NGINX_IP/api | jq . 2>/dev/null || echo "Request failed"; \
	echo ""; \
	echo "$(YELLOW)2. Status endpoint: /api/status$(NC)"; \
	curl -s http://$$NGINX_IP/api/status | jq . 2>/dev/null || echo "Request failed"; \
	echo ""; \
	echo "$(YELLOW)3. Data endpoint: /api/data$(NC)"; \
	curl -s http://$$NGINX_IP/api/data | jq . 2>/dev/null || echo "Request failed"; \
	echo ""

test-grafana: ## Display Grafana access info
	@echo ""
	@echo "$(GREEN)=== Grafana Access ===$(NC)"
	@echo ""
	@NGINX_IP=$$(terraform output -raw nginx_public_ip 2>/dev/null); \
	if [ -z "$$NGINX_IP" ]; then \
		echo "$(RED)Error: Deploy infrastructure first$(NC)"; \
		exit 1; \
	fi; \
	echo "$(YELLOW)URL:$(NC) http://$$NGINX_IP/grafana/"; \
	echo "$(YELLOW)Username:$(NC) admin"; \
	echo "$(YELLOW)Password:$(NC) admin123"; \
	echo ""; \
	echo "$(RED)⚠️  Change password immediately after login!$(NC)"; \
	echo ""

logs-nginx: ## View Nginx logs
	@echo "$(GREEN)Connecting to Nginx and viewing logs...$(NC)"
	@NGINX_IP=$$(terraform output -raw nginx_public_ip 2>/dev/null); \
	if [ -z "$$NGINX_IP" ]; then \
		echo "$(RED)Error: Deploy infrastructure first$(NC)"; \
		exit 1; \
	fi; \
	ssh -i ~/.ssh/id_rsa ubuntu@$$NGINX_IP "tail -f /var/log/nginx-startup.log"

logs-app: ## View FastAPI logs
	@echo "$(GREEN)Connecting to App server and viewing logs...$(NC)"
	@PROJECT=$$(gcloud config get-value project); \
	gcloud compute ssh app-server-preprod \
		--zone=europe-west4-a \
		--project=$$PROJECT \
		--tunnel-through-iap \
		--command="journalctl -u fastapi-app -f --all"

logs-monitoring: ## View monitoring stack logs
	@echo "$(GREEN)Connecting to Monitoring server and viewing logs...$(NC)"
	@PROJECT=$$(gcloud config get-value project); \
	gcloud compute ssh monitoring-server-preprod \
		--zone=europe-west4-a \
		--project=$$PROJECT \
		--tunnel-through-iap \
		--command="cd /opt/monitoring && docker-compose logs -f"

debug: ## Enable Terraform debug logging
	@export TF_LOG=DEBUG; \
	echo "$(YELLOW)Debug logging enabled (TF_LOG=DEBUG)$(NC)"; \
	terraform apply

clean: ## Remove Terraform files
	@echo "$(YELLOW)Removing Terraform files...$(NC)"
	rm -rf .terraform/
	rm -f terraform.tfstate*
	rm -f tfplan
	rm -f terraform.tfstate.backup
	@echo "$(GREEN)✓ Cleaned$(NC)"

clean-lock: ## Remove Terraform lock file
	@echo "$(YELLOW)Removing Terraform lock...$(NC)"
	rm -f .terraform.lock.hcl
	@echo "$(GREEN)✓ Lock file removed$(NC)"

.DEFAULT_GOAL := help
