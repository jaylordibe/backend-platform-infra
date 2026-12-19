terraform {
  required_version = ">= 1.9.0"

  # Remote state in the bucket from providers/gcp/bootstrap/state. The bucket
  # and prefix are passed at init: one prefix per environment.
  backend "gcs" {}
}

provider "google" {
  project = var.project_id
  region  = var.region
}
