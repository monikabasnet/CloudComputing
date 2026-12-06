#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

kubectl --context "$EDGE_CONTEXT" \
  create configmap grafana-ca4-dashboard \
  -n "$MONITORING_NAMESPACE" \
  --from-file="$ROOT/observability/grafana/dashboards/ca4-dashboard.json" \
  --dry-run=client -o yaml |
kubectl --context "$EDGE_CONTEXT" apply -f -

kubectl --context "$EDGE_CONTEXT" apply \
  -f "$ROOT/config/generated/manifests/observability/grafana/dashboard-provider.yaml"

echo "===== DASHBOARD CONFIGMAPS: PASS ====="
