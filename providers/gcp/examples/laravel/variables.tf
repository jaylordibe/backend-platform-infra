variable "project_id" { type = string }
variable "region" { type = string }

variable "app_name" {
  type    = string
  default = "laravel-api"
}

# Names every resource <app_name>-<environment>-…; one GCP project per environment.
variable "environment" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.environment))
    error_message = "environment must be lowercase letters, digits and hyphens, e.g. staging or production."
  }
}
variable "api_image" { type = string }
variable "app_key_secret_id" { type = string }
variable "passport_private_key_secret_id" { type = string }
variable "passport_public_key_secret_id" { type = string }
