#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

MANIFESTS="$ROOT/config/generated/manifests"

echo "===== CLOUD PROCESSOR DEPLOYMENT ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/sites/cloud/kubernetes/processor-rbac.yaml"

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/sites/cloud/kubernetes/processor-deployment.yaml"

cloud_ssh "sudo k3s kubectl rollout status \
  deployment/processor -n '$APP_NAMESPACE' \
  --timeout=300s" </dev/null

echo "===== EDGE PRODUCER DEPLOYMENT ====="

kubectl --context "$EDGE_CONTEXT" apply \
  -f "$MANIFESTS/sites/edge/kubernetes/producer-deployment.yaml"

kubectl --context "$EDGE_CONTEXT" apply \
  -f "$MANIFESTS/sites/edge/kubernetes/producer-metrics-service.yaml"

kubectl --context "$EDGE_CONTEXT" \
  rollout status deployment/producer \
  -n "$APP_NAMESPACE" --timeout=300s

echo "===== APPLICATION DEPLOYMENT: PASS ====="
