#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

for namespace in "$APP_NAMESPACE" "$MONITORING_NAMESPACE"; do

    echo "===== EDGE NAMESPACE: $namespace ====="

    kubectl --context "$EDGE_CONTEXT" \
      create namespace "$namespace" \
      --dry-run=client -o yaml |
    kubectl --context "$EDGE_CONTEXT" apply -f -

    echo "===== CLOUD NAMESPACE: $namespace ====="

    kubectl --context "$EDGE_CONTEXT" \
      create namespace "$namespace" \
      --dry-run=client -o yaml |
    cloud_ssh "sudo k3s kubectl apply -f -"

done

echo "===== NAMESPACE PROVISIONING: PASS ====="
