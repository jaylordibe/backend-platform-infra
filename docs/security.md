# Security Baseline

Provider modules should preserve these invariants.

## Identity

- Use workload identity / task role / managed identity.
- Do not require long-lived cloud JSON/access-key credentials by default.
- Separate runtime identities for API, worker, migration, and scheduler when useful.
- Apply least privilege.

## Networking

- Database should not be publicly reachable.
- Redis should not be publicly reachable.
- API is the public workload.
- Object storage is private by default.

## Secrets

- Inject at runtime.
- Do not bake into images.
- Do not commit `.tfvars` containing secrets.
- Protect Terraform state as sensitive material.

## Database

- backups enabled
- PITR enabled where supported
- deletion protection in production
- encrypted connections
- restore procedure tested

## Redis

- private networking
- authentication where supported
- TLS where supported
- no insecure TLS verification bypass

## Storage

- private objects
- block/prevent public access
- versioning where appropriate
- application authorization before signed URL issuance

## Containers

- immutable SHA-tagged images
- no `latest` in production
- non-root where practical
- graceful SIGTERM
- stdout/stderr logs
- no persistent local disk assumptions

## CI/CD

Use OIDC/workload federation from CI instead of static cloud credentials whenever
the provider supports it.
