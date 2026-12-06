#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

echo "===== GRAFANA DATASOURCE PROVISIONING ====="

cat <<YAML | kubectl --context "$EDGE_CONTEXT" apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-datasources
  namespace: $MONITORING_NAMESPACE
data:
  prometheus.yaml: |
    apiVersion: 1
    datasources:
      - name: Prometheus
        uid: prometheus
        type: prometheus
        access: proxy
        url: http://prometheus.$MONITORING_NAMESPACE.svc.cluster.local:$PROMETHEUS_PORT
        isDefault: true
        editable: false
      - name: Loki
        uid: loki
        type: loki
        access: proxy
        url: http://loki.$MONITORING_NAMESPACE.svc.cluster.local:$LOKI_PORT
        isDefault: false
        editable: false
YAML

echo "Prometheus datasource UID: prometheus"
echo "Loki datasource UID: loki"

echo "===== GRAFANA DATASOURCE PROVISIONING: PASS ====="
