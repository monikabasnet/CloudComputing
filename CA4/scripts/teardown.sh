#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/load-config.sh"

MODE="${1:---plan}"

if [ "$MODE" != "--plan" ]; then
    echo "STOP: Destructive teardown is disabled."
    echo "Usage: $0 --plan"
    exit 1
fi

echo "===== CA4 SAFE TEARDOWN PREVIEW ====="

echo "===== CA4 CLOUD RESOURCE INVENTORY ====="

terraform -chdir="$ROOT/infra" state list

echo "===== EDGE CLUSTER INVENTORY ====="

k3d cluster list

echo "===== CA4 VPN GATEWAY ====="

docker ps -a \
  --filter "name=^/${VPN_GATEWAY_CONTAINER}$" \
  --format 'table {{.Names}}\t{{.Status}}'

echo "===== INFRASTRUCTURE DESTRUCTION PROTECTION ====="

grep -Eq 'prevent_destroy[[:space:]]*=[[:space:]]*true' \
  "$ROOT/infra/main.tf"

echo "EC2 lifecycle destruction protection: ENABLED"

echo "===== PROPOSED CLEANUP SCOPE ====="

echo "01. Preserve submission evidence and source code"
echo "02. Back up required persistent application data"
echo "03. Remove CA4 VPN gateway"
echo "04. Remove CA4 edge Kubernetes cluster"
echo "05. Review CA4 Terraform-managed resources"
echo "06. Require separate approval for permanent destruction"

echo "===== SAFETY GUARANTEES ====="

echo "EC2 termination: NOT EXECUTED"
echo "Terraform destroy: NOT EXECUTED"
echo "Edge cluster deletion: NOT EXECUTED"
echo "Persistent data deletion: NOT EXECUTED"
echo "Local credentials: PRESERVED"
echo "Submission evidence: PRESERVED"

echo "===== CA4 SAFE TEARDOWN PREVIEW: PASS ====="
