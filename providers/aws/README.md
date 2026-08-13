# AWS Provider Adapter

Status: contract defined; production Terraform adapter intentionally not shipped in
v0.1.0.

Target mapping:

```text
API              ECS/Fargate service + ALB
Worker           ECS/Fargate service
Migration        one-off ECS task
Scheduler        EventBridge Scheduler -> one-off ECS task
Database         RDS PostgreSQL
Redis            ElastiCache-compatible managed Redis
Object storage   S3
Secrets          Secrets Manager
Registry         ECR
CI identity      GitHub OIDC -> IAM role
```

Implement this adapter against `contracts/application.yaml`.

Do not copy the GCP Terraform and rename resources. Preserve AWS-native networking,
IAM, autoscaling, health-check, and secret-delivery patterns.

The application repositories require no changes when this adapter is added.
