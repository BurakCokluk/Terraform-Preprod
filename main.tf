# ==================== API ENABLEMENT ====================
# Enable required Google APIs
resource "google_project_service" "compute" {
  service                    = "compute.googleapis.com"
  disable_on_destroy         = false
  disable_dependent_services = false
}

resource "google_project_service" "iam" {
  service                    = "iam.googleapis.com"
  disable_on_destroy         = false
  disable_dependent_services = false
}

resource "google_project_service" "cloudlog" {
  service                    = "logging.googleapis.com"
  disable_on_destroy         = false
  disable_dependent_services = false
}

# ==================== CUSTOM VPC NETWORK ====================
resource "google_compute_network" "vpc" {
  name                    = var.vpc_name
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"

  depends_on = [google_project_service.compute]
}

# ==================== SUBNETS ====================
# Public Subnet (DMZ)
resource "google_compute_subnetwork" "public" {
  name          = var.public_subnet_name
  ip_cidr_range = var.public_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
}

# Private Subnet (Internal)
resource "google_compute_subnetwork" "private" {
  name          = var.private_subnet_name
  ip_cidr_range = var.private_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id

  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# ==================== CLOUD ROUTER & CLOUD NAT ====================
# Cloud Router for NAT
resource "google_compute_router" "router" {
  name    = "router-${var.environment}"
  region  = var.region
  network = google_compute_network.vpc.id

  depends_on = [google_project_service.compute]
}

# Cloud NAT - Attached ONLY to private subnet
resource "google_compute_router_nat" "nat" {
  name                               = "nat-${var.environment}"
  router                             = google_compute_router.router.name
  region                             = google_compute_router.router.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.private.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# ==================== FIREWALL RULES ====================

# Allow Web Traffic (HTTP/HTTPS) to DMZ Proxy
resource "google_compute_firewall" "allow_web" {
  name      = "allow-web-${var.environment}"
  network   = google_compute_network.vpc.id
  direction = "INGRESS"

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["dmz-proxy"]
}

# Allow Internal Communication
resource "google_compute_firewall" "allow_internal" {
  name      = "allow-internal-${var.environment}"
  network   = google_compute_network.vpc.id
  direction = "INGRESS"

  allow {
    protocol = "tcp"
  }

  allow {
    protocol = "udp"
  }

  allow {
    protocol = "icmp"
  }

  source_tags = ["dmz-proxy", "internal-server"]
  target_tags = ["internal-server"]
}

# Allow SSH from anywhere + IAP range
resource "google_compute_firewall" "allow_ssh" {
  name      = "allow-ssh-${var.environment}"
  network   = google_compute_network.vpc.id
  direction = "INGRESS"

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0", "35.235.240.0/20"]
  target_tags   = ["all"]
}

# ==================== SERVICE ACCOUNTS ====================

# Service account for VMs
resource "google_service_account" "compute_sa" {
  account_id   = "compute-${var.environment}-sa"
  display_name = "Compute instances service account for ${var.environment}"

  depends_on = [google_project_service.iam]
}

# Grant Cloud Logging write permission
resource "google_project_iam_member" "compute_logging" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.compute_sa.email}"
}

# ==================== COMPUTE INSTANCES ====================

# 1. Nginx Proxy (Public Subnet, External IP)
resource "google_compute_instance" "nginx_proxy" {
  name         = "nginx-proxy-${var.environment}"
  machine_type = var.nginx_machine_type
  zone         = "${var.region}-a"

  tags = ["dmz-proxy", "web", "http", "https"]
  labels = {
    environment = var.environment
    role        = "proxy"
    managed_by  = "terraform"
  }

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.self_link
      size  = 20
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.public.id
    access_config {
      # Ephemeral external IP
      nat_ip = google_compute_address.nginx_public_ip.address
    }
  }

  service_account {
    email  = google_service_account.compute_sa.email
    scopes = ["cloud-platform"]
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${var.ssh_public_key}"
  }

  metadata_startup_script = templatefile("${path.module}/scripts/nginx-startup.sh", {
    APP_SERVER_IP        = google_compute_instance.app_server.network_interface[0].network_ip
    MONITORING_SERVER_IP = google_compute_instance.monitoring_server.network_interface[0].network_ip
  })

  depends_on = [
    google_project_service.compute,
    google_service_account.compute_sa,
    google_compute_instance.app_server,
    google_compute_instance.monitoring_server
  ]

  allow_stopping_for_update = true
}

# Static external IP for Nginx
resource "google_compute_address" "nginx_public_ip" {
  name   = "nginx-public-ip-${var.environment}"
  region = var.region
}

# 2. FastAPI App Server (Private Subnet, No External IP)
resource "google_compute_instance" "app_server" {
  name         = "app-server-${var.environment}"
  machine_type = var.app_machine_type
  zone         = "${var.region}-a"

  tags = ["internal-server", "api"]
  labels = {
    environment = var.environment
    role        = "app"
    managed_by  = "terraform"
  }

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.self_link
      size  = 20
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private.id
    # No external IP
  }

  service_account {
    email  = google_service_account.compute_sa.email
    scopes = ["cloud-platform"]
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${var.ssh_public_key}"
  }

  metadata_startup_script = file("${path.module}/scripts/app-startup.sh")

  depends_on = [
    google_project_service.compute,
    google_service_account.compute_sa
  ]

  allow_stopping_for_update = true
}

# 3. Monitoring Server (Private Subnet, No External IP)
resource "google_compute_instance" "monitoring_server" {
  name         = "monitoring-server-${var.environment}"
  machine_type = var.monitoring_machine_type
  zone         = "${var.region}-a"

  tags = ["internal-server", "monitoring"]
  labels = {
    environment = var.environment
    role        = "monitoring"
    managed_by  = "terraform"
  }

  boot_disk {
    initialize_params {
      image = data.google_compute_image.ubuntu.self_link
      size  = 30
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private.id
    # No external IP
  }

  service_account {
    email  = google_service_account.compute_sa.email
    scopes = ["cloud-platform"]
  }

  metadata = {
    ssh-keys = "${var.ssh_user}:${var.ssh_public_key}"
  }

  metadata_startup_script = templatefile("${path.module}/scripts/monitoring-startup.sh", {
    GRAFANA_CLIENT_ID     = var.grafana_google_client_id
    GRAFANA_CLIENT_SECRET = var.grafana_google_client_secret
    NGINX_PUBLIC_IP       = google_compute_address.nginx_public_ip.address
    APP_SERVER_IP         = google_compute_instance.app_server.network_interface[0].network_ip
  })

  depends_on = [
    google_project_service.compute,
    google_service_account.compute_sa
  ]

  allow_stopping_for_update = true
}

# ==================== DATA SOURCES ====================
# Get latest Ubuntu LTS image
data "google_compute_image" "ubuntu" {
  family  = var.image_family
  project = "ubuntu-os-cloud"
}
