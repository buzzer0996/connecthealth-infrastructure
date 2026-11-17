#!/usr/bin/env bash
# Run the same checks as CI locally. Read-only: no AWS credentials are needed
# and nothing is deployed. Tools that are not installed are skipped with a
# warning (install instructions: docs/deployment.md).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
status=0

have() { command -v "$1" >/dev/null 2>&1; }
step() { printf '\n==> %s\n' "$1"; }

if have terraform; then
  step "terraform fmt"
  terraform fmt -check -recursive -diff || status=1

  for dir in terraform bootstrap; do
    step "terraform validate ($dir)"
    (cd "$dir" && terraform init -backend=false -input=false >/dev/null && terraform validate) || status=1
  done
else
  echo "WARNING: terraform not found, skipping fmt/validate"
fi

if have tflint; then
  for dir in terraform bootstrap; do
    step "tflint ($dir)"
    (cd "$dir" && tflint --init --config "$ROOT/.tflint.hcl" >/dev/null && tflint --config "$ROOT/.tflint.hcl" --format compact) || status=1
  done
else
  echo "WARNING: tflint not found, skipping"
fi

if have checkov; then
  step "checkov"
  checkov --config-file .checkov.yaml -d . || status=1
else
  echo "WARNING: checkov not found, skipping"
fi

if have trivy; then
  step "trivy config"
  trivy config --skip-dirs original --severity HIGH,CRITICAL --exit-code 1 . || status=1
else
  echo "WARNING: trivy not found, skipping"
fi

step "result"
if [ "$status" -eq 0 ]; then echo "All available checks passed."; else echo "Some checks failed."; fi
exit "$status"
