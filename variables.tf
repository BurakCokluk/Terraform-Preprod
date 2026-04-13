terraform {
  required_version = ">= 1.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# ==================== PROJECT & REGION ====================
variable "project_id" {
  type        = string
  description = "GCP Project ID"
}

variable "region" {
  type        = string
  default     = "europe-west4"
  description = "GCP Region"
}

variable "environment" {
  type        = string
  default     = "preprod"
  description = "Environment name"
}

# ==================== SSH KEY MANAGEMENT ====================
variable "ssh_user" {
  type        = string
  default     = "ubuntu"
  description = "SSH user for VM instances"
}

variable "ssh_public_key" {
  type        = string
  sensitive   = true
  description = "SSH public key for VM instances (e.g., output from `cat ~/.ssh/id_rsa.pub`)"
}

# ==================== GRAFANA GOOGLE OAUTH ====================
variable "grafana_google_client_id" {
  type        = string
  sensitive   = true
  description = "Google OAuth 2.0 Client ID for Grafana SSO"
}

variable "grafana_google_client_secret" {
  type        = string
  sensitive   = true
  description = "Google OAuth 2.0 Client Secret for Grafana SSO"
}

# ==================== INSTANCE TYPES ====================
variable "nginx_machine_type" {
  type        = string
  default     = "e2-micro"
  description = "Machine type for Nginx proxy"
}

variable "app_machine_type" {
  type        = string
  default     = "e2-medium"
  description = "Machine type for FastAPI app server"
}

variable "monitoring_machine_type" {
  type        = string
  default     = "e2-medium"
  description = "Machine type for monitoring stack (Prometheus, Grafana, Loki)"
}

# ==================== IMAGE ====================
variable "image_family" {
  type        = string
  default     = "ubuntu-2204-lts"
  description = "Image family for VM instances"
}

# ==================== NETWORK ====================
variable "vpc_name" {
  type        = string
  default     = "vpc-preprod"
  description = "VPC network name"
}

variable "public_subnet_name" {
  type        = string
  default     = "subnet-public"
  description = "Public subnet name (DMZ)"
}

variable "public_subnet_cidr" {
  type        = string
  default     = "10.0.1.0/24"
  description = "Public subnet CIDR block"
}

variable "private_subnet_name" {
  type        = string
  default     = "subnet-private"
  description = "Private subnet name (internal)"
}

variable "private_subnet_cidr" {
  type        = string
  default     = "10.0.2.0/24"
  description = "Private subnet CIDR block"
}

# ==================== TAGS ====================
variable "common_tags" {
  type = map(string)
  default = {
    Environment = "preprod"
    ManagedBy   = "Terraform"
    Project     = "GCP-PreProd"
  }
  description = "Common tags for all resources"
}
