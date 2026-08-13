# Provider Roadmap

## GCP

Implemented in v0.1.

## AWS

Implement against the same contract:

- ECS/Fargate API
- Fargate worker
- one-off migration task
- EventBridge scheduled task
- RDS PostgreSQL
- managed Redis
- S3
- Secrets Manager
- ECR
- GitHub OIDC

## Azure

Implement against the same contract:

- Container Apps API
- worker runtime
- Container Apps Jobs
- scheduled job
- Azure Database for PostgreSQL
- managed Redis
- Blob Storage
- Key Vault
- ACR
- GitHub workload federation

Provider parity does not mean identical implementation. Preserve each platform's
native security and operations model.
