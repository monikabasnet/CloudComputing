#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

MODE="${1:---dry-run}"

if [ "$#" -gt 1 ]; then
  echo "ERROR: Too many arguments"
  exit 1
fi

case "$MODE" in
  --dry-run|--execute)
    ;;
  *)
    echo "Usage: $0 [--dry-run|--execute]"
    exit 1
    ;;
esac

cd "$ROOT"

STAGE=0
TOTAL=9

trap 'echo "ERROR: Deployment failed at stage $STAGE/$TOTAL" >&2' ERR

run_stage() {
  local description="$1"
  shift

  STAGE=$((STAGE + 1))

  echo
  echo "===== STAGE $STAGE/$TOTAL: $description ====="

  if [ "$MODE" = "--dry-run" ]; then
    printf 'DRY-RUN:'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
    echo "Stage $STAGE/$TOTAL: PASS"
  fi
}

verify_tunnel_health() {

  source "$ROOT/scripts/load-config.sh"

  curl --fail --silent --show-error \
    --max-time 10 \
    "http://127.0.0.1:${REST_EDGE_PORT}/health" |
  python3 -c '
import json
import sys

result = json.load(sys.stdin)

assert result["status"] == "ok"
assert result["mongodb"] == "connected"

print(json.dumps(result, indent=2))
print("Cross-site REST health: PASS")
'
}

echo "===== CA4 CENTRALIZED DEPLOYMENT ====="

echo "Execution mode: $MODE"

echo "===== DEPLOYMENT SAFETY POLICY ====="

echo "Terraform provisioning: EXCLUDED"
echo "Terraform destruction: EXCLUDED"
echo "Secret regeneration: EXCLUDED"
echo "Certificate regeneration: EXCLUDED"
echo "Cloud package installation: EXCLUDED"
echo "Recovery-only scripts: EXCLUDED"
echo "Persistent volume deletion: EXCLUDED"

run_stage \
  "Deployment preflight" \
  bash "$ROOT/scripts/preflight.sh"

run_stage \
  "Secure cloud synchronization" \
  bash "$ROOT/scripts/sync-cloud.sh"

run_stage \
  "Cloud TLS permissions" \
  bash "$ROOT/scripts/configure-cloud-permissions.sh"

run_stage \
  "Cloud data services and readiness" \
  bash "$ROOT/scripts/start-cloud-data.sh"

run_stage \
  "Cloud processor deployment" \
  bash "$ROOT/scripts/deploy-processor.sh"

run_stage \
  "Secure SSH tunnel" \
  bash "$ROOT/scripts/start-tunnel.sh"

run_stage \
  "Cross-site REST health" \
  verify_tunnel_health

run_stage \
  "Edge producer deployment" \
  bash "$ROOT/scripts/deploy-edge.sh"

run_stage \
  "End-to-end event verification" \
  bash "$ROOT/scripts/verify-end-to-end.sh"

test "$STAGE" -eq "$TOTAL"

echo
echo "===== DEPLOYMENT ORCHESTRATION SUMMARY ====="

echo "Total stages: $TOTAL"

if [ "$MODE" = "--dry-run" ]; then
  echo "Planned stages: $STAGE"
  echo "Deployment stages executed: 0"
  echo "Infrastructure changes: NONE"
  echo "===== CA4 DEPLOYMENT DRY-RUN: PASS ====="
else
  echo "Successful stages: $STAGE"
  echo "===== CA4 APPLICATION DEPLOYMENT: PASS ====="
fi
