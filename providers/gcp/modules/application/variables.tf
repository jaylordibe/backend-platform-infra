variable "project_id" { type = string }
variable "region" { type = string }
variable "app_name" { type = string }
variable "environment" { type = string }

variable "api" {
  type = object({
    image          = string
    command        = optional(list(string))
    port           = number
    liveness_path  = string
    readiness_path = string
    min_instances  = number
    max_instances  = number
    concurrency    = number
    cpu            = string
    memory         = string
    env            = map(string)
  })
}

variable "worker" {
  type = object({
    enabled   = bool
    command   = optional(list(string))
    instances = number
    cpu       = string
    memory    = string
    env       = map(string)
  })
}

variable "migration" {
  type = object({
    enabled         = bool
    command         = optional(list(string))
    env             = map(string)
    timeout_seconds = number
  })
}

variable "scheduler" {
  type = object({
    enabled         = bool
    command         = optional(list(string))
    env             = map(string)
    schedule        = optional(string)
    time_zone       = optional(string, "UTC")
    timeout_seconds = number
  })
}

variable "database" {
  type = object({
    version             = string
    tier                = string
    disk_size_gb        = number
    high_availability   = bool
    deletion_protection = bool
    max_connections     = number
  })
}

variable "redis" {
  type = object({
    enabled           = bool
    high_availability = bool
    memory_size_gb    = number
  })
}

variable "extra_secret_env" {
  description = "Map of ENV_NAME => existing Secret Manager secret ID."
  type        = map(string)
  default     = {}
}

variable "labels" {
  type    = map(string)
  default = {}
}
