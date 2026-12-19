module "app" {
  source = "../../modules/application"

  project_id  = var.project_id
  region      = var.region
  app_name    = var.app_name
  environment = var.environment

  api = {
    image          = var.api_image
    command        = null
    port           = 8080
    liveness_path  = "/up"
    readiness_path = "/api/health/ready"
    min_instances  = 0
    max_instances  = 3
    concurrency    = 40
    cpu            = "1"
    memory         = "1Gi"

    env = {
      APP_ENV          = "production"
      APP_DEBUG        = "false"
      APP_RUNTIME_MODE = "api"
      PORT             = "8080"
      LOG_CHANNEL      = "stderr"
      QUEUE_CONNECTION = "redis"
    }
  }

  worker = {
    enabled   = true
    command   = null
    instances = 1
    cpu       = "1"
    memory    = "1Gi"

    env = {
      APP_ENV          = "production"
      APP_DEBUG        = "false"
      APP_RUNTIME_MODE = "worker"
      LOG_CHANNEL      = "stderr"
      QUEUE_CONNECTION = "redis"
    }
  }

  migration = {
    enabled = true
    command = null
    env = {
      APP_ENV          = "production"
      APP_DEBUG        = "false"
      APP_RUNTIME_MODE = "migrate"
    }
    timeout_seconds = 900
  }

  scheduler = {
    enabled = true
    command = null
    env = {
      APP_ENV          = "production"
      APP_DEBUG        = "false"
      APP_RUNTIME_MODE = "scheduler"
    }
    schedule        = "* * * * *"
    time_zone       = "UTC"
    timeout_seconds = 300
  }

  database = {
    version             = "POSTGRES_18"
    tier                = "db-custom-1-3840"
    disk_size_gb        = 20
    high_availability   = false
    deletion_protection = true
    max_connections     = 100
  }

  redis = {
    enabled           = true
    high_availability = false
    memory_size_gb    = 1
  }

  extra_secret_env = {
    APP_KEY              = var.app_key_secret_id
    PASSPORT_PRIVATE_KEY = var.passport_private_key_secret_id
    PASSPORT_PUBLIC_KEY  = var.passport_public_key_secret_id
  }
}
