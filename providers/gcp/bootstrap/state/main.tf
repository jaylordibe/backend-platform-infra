resource "google_storage_bucket" "state" {
  name                        = var.bucket_name
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false

  versioning {
    enabled = true
  }

  retention_policy {
    retention_period = 2592000
    is_locked        = false
  }

  labels = {
    purpose     = "terraform-state"
    sensitivity = "high"
  }
}

output "bucket_name" {
  value = google_storage_bucket.state.name
}
