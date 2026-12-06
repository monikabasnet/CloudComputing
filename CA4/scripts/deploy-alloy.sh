#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

echo "===== EDGE ALLOY DEPLOYMENT ====="

kubectl --context "$EDGE_CONTEXT" apply \
  -f "$ROOT/config/generated/manifests/observability/alloy/edge.yaml"

kubectl --context "$EDGE_CONTEXT" \
  rollout status deployment/alloy \
  -n monitoring --timeout=180s

echo "===== CLOUD ALLOY DEPLOYMENT ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$ROOT/config/generated/manifests/observability/alloy/cloud.yaml"

cloud_ssh "sudo k3s kubectl rollout status \
  deployment/alloy -n monitoring \
  --timeout=180s" </dev/null

echo "===== EDGE MONITORING STATUS ====="

kubectl --context "$EDGE_CONTEXT" \
  get pods -n monitoring

echo "===== CLOUD MONITORING STATUS ====="

cloud_ssh "sudo k3s kubectl get pods \
  -n monitoring" </dev/null

echo "===== ALLOY DEPLOYMENT: PASS ====="
