#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

MANIFESTS="$ROOT/config/generated/manifests/observability"

edge_apply() {
    kubectl --context "$EDGE_CONTEXT" apply -f "$1"
}

edge_wait() {
    kubectl --context "$EDGE_CONTEXT" \
      rollout status "deployment/$1" \
      -n "$MONITORING_NAMESPACE" \
      --timeout=300s
}

echo "===== GRAFANA SECRET ====="

bash "$ROOT/scripts/bootstrap-grafana-secret.sh"

echo "===== LOKI DEPLOYMENT ====="

edge_apply "$MANIFESTS/loki/loki.yaml"
edge_wait loki

echo "===== ALERTMANAGER DEPLOYMENT ====="

edge_apply "$MANIFESTS/alertmanager/alertmanager.yaml"
edge_wait alertmanager

echo "===== CLOUD KAFKA EXPORTER ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/kafka-exporter/exporter.yaml"

cloud_ssh "sudo k3s kubectl rollout status \
  deployment/kafka-exporter \
  -n '$MONITORING_NAMESPACE' \
  --timeout=300s" </dev/null

echo "===== PROMETHEUS DEPLOYMENT ====="

edge_apply "$MANIFESTS/prometheus/alert-rules.yaml"
edge_apply "$MANIFESTS/prometheus/prometheus.yaml"
edge_wait prometheus

echo "===== GRAFANA DEPLOYMENT ====="

bash "$ROOT/scripts/provision-grafana-datasources.sh"

bash "$ROOT/scripts/provision-grafana-dashboard.sh"

edge_apply "$MANIFESTS/grafana/grafana.yaml"

edge_wait grafana

echo "===== CROSS-SITE ALLOY DEPLOYMENT ====="

bash "$ROOT/scripts/deploy-alloy.sh"

echo "===== EDGE MONITORING STATUS ====="

kubectl --context "$EDGE_CONTEXT" \
  get pods -n "$MONITORING_NAMESPACE"

echo "===== CLOUD MONITORING STATUS ====="

cloud_ssh "sudo k3s kubectl get pods \
  -n '$MONITORING_NAMESPACE'" </dev/null

echo "===== OBSERVABILITY DEPLOYMENT: PASS ====="
