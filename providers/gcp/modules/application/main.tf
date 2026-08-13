locals {
  prefix = "${var.app_name}-${var.environment}"

  labels = merge({
    application = var.app_name
    environment = var.environment
    managed_by  = "terraform"
  }, var.labels)

  required_services = toset([
    "artifactregistry.googleapis.com",
    "cloudscheduler.googleapis.com",
    "compute.googleapis.com",
    "iam.googleapis.com",
    "redis.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "servicenetworking.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
  ])
}

resource "google_project_service" "required" {
  for_each = local.required_services

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# ------------------------------------------------------------------------------
# Network
# ------------------------------------------------------------------------------

resource "google_compute_network" "app" {
  name                    = "${local.prefix}-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.required]
}

resource "google_compute_subnetwork" "app" {
  name                     = "${local.prefix}-apps"
  region                   = var.region
  network                  = google_compute_network.app.id
  ip_cidr_range            = "10.20.0.0/24"
  private_ip_google_access = true
}

resource "google_compute_global_address" "private_services" {
  name          = "${local.prefix}-private-services"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 16
  network       = google_compute_network.app.id
}

resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.app.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]

  depends_on = [google_project_service.required]
}

# ------------------------------------------------------------------------------
# Registry + workload identities
# ------------------------------------------------------------------------------

resource "google_artifact_registry_repository" "app" {
  location      = var.region
  repository_id = local.prefix
  format        = "DOCKER"
  description   = "${local.prefix} application images"

  labels = local.labels

  depends_on = [google_project_service.required]
}

resource "google_service_account" "api" {
  account_id   = substr("${local.prefix}-api", 0, 30)
  display_name = "${local.prefix} API"
}

resource "google_service_account" "worker" {
  account_id   = substr("${local.prefix}-worker", 0, 30)
  display_name = "${local.prefix} worker"
}

resource "google_service_account" "migration" {
  account_id   = substr("${local.prefix}-migrate", 0, 30)
  display_name = "${local.prefix} migration"
}

resource "google_service_account" "scheduler" {
  account_id   = substr("${local.prefix}-scheduler", 0, 30)
  display_name = "${local.prefix} scheduler"
}

resource "google_service_account" "scheduler_invoker" {
  account_id   = substr("${local.prefix}-sched-call", 0, 30)
  display_name = "${local.prefix} scheduler invoker"
}

# ------------------------------------------------------------------------------
# PostgreSQL
# ------------------------------------------------------------------------------

resource "random_password" "database" {
  length  = 40
  special = false
}

resource "google_sql_database_instance" "postgres" {
  name             = "${local.prefix}-postgres"
  region           = var.region
  database_version = var.database.version

  deletion_protection = var.database.deletion_protection

  settings {
    tier              = var.database.tier
    availability_type = var.database.high_availability ? "REGIONAL" : "ZONAL"
    disk_type         = "PD_SSD"
    disk_size         = var.database.disk_size_gb
    disk_autoresize   = true

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      start_time                     = "18:00"

      backup_retention_settings {
        retained_backups = var.database.high_availability ? 14 : 7
        retention_unit   = "COUNT"
      }
    }

    ip_configuration {
      ipv4_enabled                                  = false
      private_network                               = google_compute_network.app.id
      enable_private_path_for_google_cloud_services = true
      ssl_mode                                      = "ENCRYPTED_ONLY"
    }

    insights_config {
      query_insights_enabled  = true
      record_application_tags = true
      record_client_address   = false
      query_string_length     = 1024
    }

    database_flags {
      name  = "max_connections"
      value = tostring(var.database.max_connections)
    }

    user_labels = local.labels
  }

  depends_on = [
    google_project_service.required,
    google_service_networking_connection.private_services,
  ]
}

resource "google_sql_database" "app" {
  name     = "app"
  instance = google_sql_database_instance.postgres.name
}

resource "google_sql_user" "app" {
  name     = "app"
  instance = google_sql_database_instance.postgres.name
  password = random_password.database.result
}

# ------------------------------------------------------------------------------
# Redis
# ------------------------------------------------------------------------------

resource "google_redis_instance" "redis" {
  count = var.redis.enabled ? 1 : 0

  name               = "${local.prefix}-redis"
  region             = var.region
  tier               = var.redis.high_availability ? "STANDARD_HA" : "BASIC"
  memory_size_gb     = var.redis.memory_size_gb
  redis_version      = "REDIS_7_0"
  authorized_network = google_compute_network.app.id
  connect_mode       = "PRIVATE_SERVICE_ACCESS"

  auth_enabled            = true
  transit_encryption_mode = "SERVER_AUTHENTICATION"

  redis_configs = {
    maxmemory-policy = "noeviction"
  }

  labels = local.labels

  depends_on = [
    google_project_service.required,
    google_service_networking_connection.private_services,
  ]
}

# ------------------------------------------------------------------------------
# Private object storage
# ------------------------------------------------------------------------------

resource "google_storage_bucket" "objects" {
  name                        = "${var.project_id}-${local.prefix}-objects"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  labels = local.labels
}

resource "google_storage_bucket_iam_member" "api" {
  bucket = google_storage_bucket.objects.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.api.email}"
}

resource "google_storage_bucket_iam_member" "worker" {
  count = var.worker.enabled ? 1 : 0

  bucket = google_storage_bucket.objects.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.worker.email}"
}

# ------------------------------------------------------------------------------
# Secrets generated by infrastructure
# ------------------------------------------------------------------------------

locals {
  database_url = "postgresql://app:${random_password.database.result}@${google_sql_database_instance.postgres.private_ip_address}:5432/app?sslmode=require"

  redis_host     = var.redis.enabled ? google_redis_instance.redis[0].host : ""
  redis_port     = var.redis.enabled ? tostring(google_redis_instance.redis[0].port) : ""
  redis_password = var.redis.enabled ? google_redis_instance.redis[0].auth_string : ""
  redis_url      = var.redis.enabled ? "rediss://:${google_redis_instance.redis[0].auth_string}@${google_redis_instance.redis[0].host}:${google_redis_instance.redis[0].port}" : ""
  redis_ca       = var.redis.enabled ? join("\n", [for ca in google_redis_instance.redis[0].server_ca_certs : ca.cert]) : ""

  generated_secrets = merge({
    DATABASE_URL = local.database_url
    DB_PASSWORD  = random_password.database.result
  }, var.redis.enabled ? {
    REDIS_URL      = local.redis_url
    REDIS_PASSWORD = local.redis_password
    REDIS_TLS_CA   = local.redis_ca
  } : {})
}

resource "google_secret_manager_secret" "generated" {
  for_each = local.generated_secrets

  secret_id = "${local.prefix}-${lower(replace(each.key, "_", "-"))}"

  replication {
    auto {}
  }

  labels = local.labels
}

resource "google_secret_manager_secret_version" "generated" {
  for_each = local.generated_secrets

  secret      = google_secret_manager_secret.generated[each.key].id
  secret_data = each.value
}

locals {
  all_secret_ids = merge(
    { for k, v in google_secret_manager_secret.generated : k => v.secret_id },
    var.extra_secret_env,
  )

  shared_env = {
    # Generic DB settings consumed by Laravel; NestJS primarily consumes DATABASE_URL.
    DB_CONNECTION = "pgsql"
    DB_HOST       = google_sql_database_instance.postgres.private_ip_address
    DB_PORT       = "5432"
    DB_DATABASE   = "app"
    DB_USERNAME   = "app"
    DB_SSLMODE    = "require"

    # Generic managed Redis fields.
    REDIS_HOST        = local.redis_host
    REDIS_PORT        = local.redis_port
    REDIS_TLS_ENABLED = var.redis.enabled ? "true" : "false"

    # NestJS GCS adapter.
    STORAGE_PROVIDER       = "gcs"
    STORAGE_GCS_PROJECT_ID = var.project_id
    STORAGE_GCS_BUCKET     = google_storage_bucket.objects.name

    # Laravel GCS adapter.
    FILESYSTEM_DISK                  = "gcs"
    GOOGLE_CLOUD_PROJECT_ID          = var.project_id
    GOOGLE_CLOUD_STORAGE_BUCKET      = google_storage_bucket.objects.name
  }
}

resource "google_secret_manager_secret_iam_member" "api" {
  for_each = local.all_secret_ids

  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.api.email}"
}

resource "google_secret_manager_secret_iam_member" "worker" {
  for_each = var.worker.enabled ? local.all_secret_ids : {}

  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.worker.email}"
}

resource "google_secret_manager_secret_iam_member" "migration" {
  for_each = var.migration.enabled ? local.all_secret_ids : {}

  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.migration.email}"
}

resource "google_secret_manager_secret_iam_member" "scheduler" {
  for_each = var.scheduler.enabled ? local.all_secret_ids : {}

  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.scheduler.email}"
}

# ------------------------------------------------------------------------------
# Common helper pattern for secret env injection
# ------------------------------------------------------------------------------

# Cloud Run API
resource "google_cloud_run_v2_service" "api" {
  name     = "${local.prefix}-api"
  location = var.region
  ingress  = "INGRESS_TRAFFIC_ALL"

  deletion_protection = var.environment == "production"

  template {
    service_account                  = google_service_account.api.email
    max_instance_request_concurrency = var.api.concurrency
    timeout                          = "60s"

    scaling {
      min_instance_count = var.api.min_instances
      max_instance_count = var.api.max_instances
    }

    vpc_access {
      network_interfaces {
        network    = google_compute_network.app.id
        subnetwork = google_compute_subnetwork.app.id
      }
      egress = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image   = var.api.image
      command = var.api.command

      ports {
        container_port = var.api.port
      }

      resources {
        limits = {
          cpu    = var.api.cpu
          memory = var.api.memory
        }
        cpu_idle = true
      }

      startup_probe {
        timeout_seconds   = 3
        period_seconds    = 5
        failure_threshold = 24

        http_get {
          path = var.api.liveness_path
          port = var.api.port
        }
      }

      liveness_probe {
        timeout_seconds   = 3
        period_seconds    = 30
        failure_threshold = 3

        http_get {
          path = var.api.liveness_path
          port = var.api.port
        }
      }

      dynamic "env" {
        for_each = merge(local.shared_env, var.api.env)

        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = local.all_secret_ids

        content {
          name = env.key

          value_source {
            secret_key_ref {
              secret  = env.value
              version = "latest"
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_iam_member.api,
  ]
}

resource "google_cloud_run_v2_service_iam_member" "api_public" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.api.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# Continuous worker
resource "google_cloud_run_v2_worker_pool" "worker" {
  count = var.worker.enabled ? 1 : 0

  name            = "${local.prefix}-worker"
  location        = var.region
  service_account = google_service_account.worker.email

  deletion_protection = var.environment == "production"

  scaling {
    scaling_mode          = "MANUAL"
    manual_instance_count = var.worker.instances
  }

  template {
    vpc_access {
      network_interfaces {
        network    = google_compute_network.app.id
        subnetwork = google_compute_subnetwork.app.id
      }
      egress = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image   = var.api.image
      command = var.worker.command

      resources {
        limits = {
          cpu    = var.worker.cpu
          memory = var.worker.memory
        }
      }

      dynamic "env" {
        for_each = merge(local.shared_env, var.worker.env)

        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = local.all_secret_ids

        content {
          name = env.key

          value_source {
            secret_key_ref {
              secret  = env.value
              version = "latest"
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_iam_member.worker,
  ]
}

# One-off migration
resource "google_cloud_run_v2_job" "migration" {
  count = var.migration.enabled ? 1 : 0

  name     = "${local.prefix}-migration"
  location = var.region

  deletion_protection = var.environment == "production"

  template {
    template {
      service_account = google_service_account.migration.email
      timeout         = "${var.migration.timeout_seconds}s"
      max_retries     = 1

      vpc_access {
        network_interfaces {
          network    = google_compute_network.app.id
          subnetwork = google_compute_subnetwork.app.id
        }
        egress = "PRIVATE_RANGES_ONLY"
      }

      containers {
        image   = var.api.image
        command = var.migration.command

        dynamic "env" {
          for_each = merge(local.shared_env, var.migration.env)

          content {
            name  = env.key
            value = env.value
          }
        }

        dynamic "env" {
          for_each = local.all_secret_ids

          content {
            name = env.key

            value_source {
              secret_key_ref {
                secret  = env.value
                version = "latest"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_iam_member.migration,
  ]
}

# Laravel-style short-lived scheduler job.
resource "google_cloud_run_v2_job" "scheduler" {
  count = var.scheduler.enabled ? 1 : 0

  name     = "${local.prefix}-scheduler"
  location = var.region

  deletion_protection = var.environment == "production"

  template {
    template {
      service_account = google_service_account.scheduler.email
      timeout         = "${var.scheduler.timeout_seconds}s"
      max_retries     = 1

      vpc_access {
        network_interfaces {
          network    = google_compute_network.app.id
          subnetwork = google_compute_subnetwork.app.id
        }
        egress = "PRIVATE_RANGES_ONLY"
      }

      containers {
        image   = var.api.image
        command = var.scheduler.command

        dynamic "env" {
          for_each = merge(local.shared_env, var.scheduler.env)

          content {
            name  = env.key
            value = env.value
          }
        }

        dynamic "env" {
          for_each = local.all_secret_ids

          content {
            name = env.key

            value_source {
              secret_key_ref {
                secret  = env.value
                version = "latest"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_iam_member.scheduler,
  ]
}

resource "google_cloud_run_v2_job_iam_member" "scheduler_invoker" {
  count = var.scheduler.enabled ? 1 : 0

  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_job.scheduler[0].name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_service_account.scheduler_invoker.email}"
}

resource "google_cloud_scheduler_job" "scheduler" {
  count = var.scheduler.enabled ? 1 : 0

  name      = "${local.prefix}-scheduler"
  region    = var.region
  schedule  = var.scheduler.schedule
  time_zone = var.scheduler.time_zone

  http_target {
    http_method = "POST"
    uri         = "https://${var.region}-run.googleapis.com/apis/run.googleapis.com/v1/namespaces/${var.project_id}/jobs/${google_cloud_run_v2_job.scheduler[0].name}:run"

    oauth_token {
      service_account_email = google_service_account.scheduler_invoker.email
    }
  }

  depends_on = [google_cloud_run_v2_job_iam_member.scheduler_invoker]
}

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

output "api_url" {
  value = google_cloud_run_v2_service.api.uri
}

output "artifact_registry_repository" {
  value = google_artifact_registry_repository.app.name
}

output "object_bucket" {
  value = google_storage_bucket.objects.name
}

output "database_instance" {
  value = google_sql_database_instance.postgres.name
}

output "redis_instance" {
  value = var.redis.enabled ? google_redis_instance.redis[0].name : null
}

output "generated_secret_ids" {
  value = { for k, v in google_secret_manager_secret.generated : k => v.secret_id }
}

output "runtime_service_accounts" {
  value = {
    api       = google_service_account.api.email
    worker    = google_service_account.worker.email
    migration = google_service_account.migration.email
    scheduler = google_service_account.scheduler.email
  }
}
