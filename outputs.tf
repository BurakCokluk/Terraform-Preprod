# ==================== OUTPUTS ====================

output "nginx_public_ip" {
  value       = google_compute_address.nginx_public_ip.address
  description = "External IP of the Nginx proxy"
}

output "nginx_instance_name" {
  value       = google_compute_instance.nginx_proxy.name
  description = "Name of the Nginx proxy instance"
}

output "app_server_private_ip" {
  value       = google_compute_instance.app_server.network_interface[0].network_ip
  description = "Private IP of the FastAPI app server"
}

output "app_server_instance_name" {
  value       = google_compute_instance.app_server.name
  description = "Name of the FastAPI app server instance"
}

output "monitoring_server_private_ip" {
  value       = google_compute_instance.monitoring_server.network_interface[0].network_ip
  description = "Private IP of the monitoring server"
}

output "monitoring_server_instance_name" {
  value       = google_compute_instance.monitoring_server.name
  description = "Name of the monitoring server instance"
}

output "vpc_network_name" {
  value       = google_compute_network.vpc.name
  description = "Name of the custom VPC network"
}

output "vpc_network_id" {
  value       = google_compute_network.vpc.id
  description = "ID of the custom VPC network"
}

output "public_subnet_name" {
  value       = google_compute_subnetwork.public.name
  description = "Name of the public subnet"
}

output "public_subnet_cidr" {
  value       = google_compute_subnetwork.public.ip_cidr_range
  description = "CIDR block of the public subnet"
}

output "private_subnet_name" {
  value       = google_compute_subnetwork.private.name
  description = "Name of the private subnet"
}

output "private_subnet_cidr" {
  value       = google_compute_subnetwork.private.ip_cidr_range
  description = "CIDR block of the private subnet"
}

# ==================== ACCESS INFORMATION ====================

output "grafana_access_url" {
  value       = "http://${google_compute_address.nginx_public_ip.address}/grafana/"
  description = "Grafana access URL via Nginx reverse proxy"
}

output "api_base_url" {
  value       = "http://${google_compute_address.nginx_public_ip.address}/api"
  description = "FastAPI app base URL via Nginx reverse proxy"
}

output "health_check_url" {
  value       = "http://${google_compute_address.nginx_public_ip.address}/health"
  description = "Nginx health check endpoint"
}

output "deployment_info" {
  value = {
    project_id           = var.project_id
    region               = var.region
    environment          = var.environment
    ssh_user             = var.ssh_user
    nginx_public_ip      = google_compute_address.nginx_public_ip.address
    app_private_ip       = google_compute_instance.app_server.network_interface[0].network_ip
    monitoring_private_ip = google_compute_instance.monitoring_server.network_interface[0].network_ip
    vpc_name             = google_compute_network.vpc.name
  }
  description = "Summary of deployed infrastructure"
}

# ==================== VPC & NETWORKING ====================

output "router_name" {
  value       = google_compute_router.router.name
  description = "Name of the Cloud Router"
}

output "nat_gateway_name" {
  value       = google_compute_router_nat.nat.name
  description = "Name of the Cloud NAT gateway"
}

# ==================== SERVICE ACCOUNT ====================

output "compute_service_account_email" {
  value       = google_service_account.compute_sa.email
  description = "Email of the service account for compute instances"
}

output "compute_service_account_id" {
  value       = google_service_account.compute_sa.unique_id
  description = "Unique ID of the compute service account"
}

# ==================== SSH CONNECTION COMMANDS ====================

output "ssh_commands" {
  value = {
    nginx_proxy = "gcloud compute ssh ${google_compute_instance.nginx_proxy.name} --zone=${google_compute_instance.nginx_proxy.zone} --project=${var.project_id}"
    app_server  = "gcloud compute ssh ${google_compute_instance.app_server.name} --zone=${google_compute_instance.app_server.zone} --project=${var.project_id} --tunnel-through-iap"
    monitoring  = "gcloud compute ssh ${google_compute_instance.monitoring_server.name} --zone=${google_compute_instance.monitoring_server.zone} --project=${var.project_id} --tunnel-through-iap"
  }
  description = "SSH connection commands for each instance"
}

output "grafana_initial_credentials" {
  value = {
    username = "admin"
    password = "admin123"
    note     = "CHANGE THIS PASSWORD IMMEDIATELY after first login!"
  }
  description = "Initial Grafana admin credentials (change immediately)"
  sensitive   = true
}

output "monitoring_stack_info" {
  value = {
    prometheus_url = "http://${google_compute_instance.monitoring_server.network_interface[0].network_ip}:9090"
    grafana_url    = "http://${google_compute_instance.monitoring_server.network_interface[0].network_ip}:3000"
    loki_url       = "http://${google_compute_instance.monitoring_server.network_interface[0].network_ip}:3100"
    note           = "These are internal IPs. Access via Nginx proxy: /grafana/"
  }
  description = "Internal monitoring stack URLs (not directly accessible)"
}
