# Azure Provider Adapter

Status: contract defined; production Terraform adapter intentionally not shipped in
v0.1.0.

Target mapping:

```text
API              Azure Container Apps
Worker           Container Apps / worker-style app
Migration        Container Apps Job
Scheduler        scheduled Container Apps Job
Database         Azure Database for PostgreSQL
Redis            managed Redis-compatible service
Object storage   Blob Storage
Secrets          Key Vault
Registry         ACR
CI identity      GitHub OIDC / workload federation
```

Implement this adapter against `contracts/application.yaml`.

Do not copy the GCP Terraform and rename resources. Preserve Azure-native identity,
networking, scaling, secret references, and Container Apps Job semantics.

The application repositories require no changes when this adapter is added.
