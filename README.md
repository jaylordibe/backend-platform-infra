# Provider-Neutral Application Infrastructure

A reusable infrastructure platform for containerized backend applications.

This repository is intentionally **separate** from application templates such as
`nestjs-api` and `laravel-api`.

The application repositories are cloud-neutral. This repository contains
provider-specific infrastructure adapters behind a shared application contract.

## v0.1.0 scope

- Shared provider-neutral application contract
- Startup / standard / HA sizing profiles
- **GCP Terraform adapter implemented first**
- NestJS example on GCP
- Laravel example on GCP
- AWS adapter contract documented for future implementation
- Azure adapter contract documented for future implementation

This is intentional. A single fake "multi-cloud Terraform module" tends to hide
important provider differences. Provider implementations should remain separate.

## Architecture

```text
nestjs-api / laravel-api
        |
        | runtime contract
        v
contracts/application.yaml
        |
        +--------------------+--------------------+
        |                    |                    |
        v                    v                    v
 providers/gcp          providers/aws        providers/azure
 Terraform v0.1         contract             contract
 implemented            defined              defined
```

## GCP mapping

```text
API                Cloud Run
Worker             Cloud Run Worker Pool
Migration          Cloud Run Job
Laravel scheduler  Cloud Run Job + Cloud Scheduler
Database           Cloud SQL PostgreSQL
Redis              Memorystore
Object storage     Cloud Storage
Secrets            Secret Manager
Registry           Artifact Registry
Private network    VPC + private service access
```

## Why a separate repo?

It lets you:

- improve infrastructure without modifying application templates;
- version infrastructure independently;
- reuse one provider module across many projects;
- pin each production app to a stable infrastructure tag;
- later add AWS/Azure without adding provider logic to NestJS/Laravel.

Recommended repository name:

```text
app-infra
```

or:

```text
backend-platform-infra
```

## Start

Read `docs/getting-started.md`.

## Validation warning

The Terraform CLI was not available in the artifact-generation environment.
Before any real deployment, run:

```bash
terraform fmt -check -recursive
terraform init
terraform validate
terraform plan
```

Staging is the compatibility gate before production.
