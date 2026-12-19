# Re-exports the module outputs, so `terraform output` works from the example.

output "api_url" {
  value = module.app.api_url
}

output "artifact_registry_repository" {
  value = module.app.artifact_registry_repository
}

output "object_bucket" {
  value = module.app.object_bucket
}

output "database_instance" {
  value = module.app.database_instance
}

output "redis_instance" {
  value = module.app.redis_instance
}

output "generated_secret_ids" {
  value = module.app.generated_secret_ids
}

output "runtime_service_accounts" {
  value = module.app.runtime_service_accounts
}
