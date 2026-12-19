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
    liveness_path  = "/api/health/liveness"
    readiness_path = "/api/health/readiness"
    min_instances  = 0
    max_instances  = 3
    concurrency    = 40
    cpu            = "1"
    memory         = "1Gi"

    env = {
      NODE_ENV             = "production"
      PORT                 = "8080"
      QUEUE_WORKER_ENABLED = "false"
    }
  }

  worker = {
    enabled   = true
    command   = ["node", "dist/worker.js"]
    instances = 1
    cpu       = "1"
    memory    = "1Gi"

    env = {
      NODE_ENV             = "production"
      QUEUE_WORKER_ENABLED = "true"
    }
  }

  migration = {
    enabled         = true
    command         = ["yarn", "prisma:deploy"]
    env             = { NODE_ENV = "production" }
    timeout_seconds = 900
  }

  scheduler = {
    enabled         = false
    command         = null
    env             = {}
    schedule        = null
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
    JWT_SECRET = var.jwt_secret_id
  }
}
