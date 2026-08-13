#!/usr/bin/env bash
set -euo pipefail

command -v terraform >/dev/null || {
  echo "terraform is required" >&2
  exit 1
}

terraform fmt -check -recursive

for dir in \
  providers/gcp/examples/nestjs \
  providers/gcp/examples/laravel
do
  echo "==> validating ${dir}"
  terraform -chdir="${dir}" init -backend=false
  terraform -chdir="${dir}" validate
done
