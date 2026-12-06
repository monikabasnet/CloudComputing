#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CA4 FINAL SECURITY VALIDATION ====="

echo "===== CLOUD NETWORK POLICIES ====="

cloud_ssh "sudo k3s kubectl get networkpolicy -A" </dev/null

echo "===== EDGE NETWORK POLICIES ====="

kubectl --context "$EDGE_CONTEXT" \
  get networkpolicy -A

echo "===== CLOUD SECRETS ENCRYPTION ====="

cloud_ssh "sudo k3s secrets-encrypt status" </dev/null

echo "===== APPLICATION NETWORK ISOLATION ====="

bash "$ROOT/scripts/verify-networkpolicies.sh" </dev/null

echo "===== KAFKA TLS VALIDATION ====="

bash "$ROOT/scripts/verify-kafka-tls.sh" </dev/null

echo "===== MONGODB TLS VALIDATION ====="

bash "$ROOT/scripts/verify-mongodb-tls.sh" </dev/null

echo "===== APPLICATION HEALTH VALIDATION ====="

bash "$ROOT/scripts/verify-pipeline.sh" </dev/null

echo "===== CENTRALIZED LOGGING VALIDATION ====="

bash "$ROOT/scripts/verify-centralized-logs.sh" </dev/null

echo "===== CA4 SECURITY VALIDATION SUITE: PASS ====="
