# Application Contract

Infrastructure must never need to know Laravel/NestJS internals beyond runtime
commands, ports, health paths, and environment/secrets.

## NestJS

```text
API
node dist/main.js

Worker
node dist/worker.js

Migration
yarn prisma:deploy

Scheduler
disabled; BullMQ Job Schedulers own recurring work
```

Typical contract:

```yaml
api:
  port: 8080
  health_path: /api/health/readiness

worker:
  enabled: true
  command: ["node", "dist/worker.js"]

migration:
  enabled: true
  command: ["yarn", "prisma:deploy"]

scheduler:
  enabled: false

database:
  engine: postgres
```

## Laravel

Use the final runtime commands exposed by the Laravel template.

Conceptually:

```text
API
APP_RUNTIME_MODE=api

Worker
APP_RUNTIME_MODE=worker

Migration
APP_RUNTIME_MODE=migrate

Scheduler
APP_RUNTIME_MODE=scheduler
```

The scheduler is a short-lived invocation of Laravel `schedule:run`.

Typical contract:

```yaml
api:
  health_path: /api/health/ready

worker:
  enabled: true

migration:
  enabled: true

scheduler:
  enabled: true
  cadence: "* * * * *"

database:
  engine: postgres
```

## Rules

The app should not care whether its dependencies are hosted by AWS/GCP/Azure.

The infrastructure should inject generic runtime values such as database/Redis
connection information and provider-specific storage configuration.

Secrets remain runtime-injected.
