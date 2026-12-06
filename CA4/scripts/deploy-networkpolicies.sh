#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

echo "===== CLOUD NETWORK POLICIES ====="

for file in cloud.yaml kafka-ingress.yaml; do
    cloud_ssh "sudo k3s kubectl apply -f -" \
      < "$ROOT/config/generated/manifests/security/networkpolicies/$file"
done

echo "===== EDGE NETWORK POLICIES ====="

for file in edge.yaml producer-egress.yaml loki-ingress.yaml; do
    kubectl --context "$EDGE_CONTEXT" apply \
      -f "$ROOT/config/generated/manifests/security/networkpolicies/$file"
done

echo "===== CLOUD POLICY STATUS ====="

cloud_ssh "sudo k3s kubectl get networkpolicy -A" \
  </dev/null

echo "===== EDGE POLICY STATUS ====="

kubectl --context "$EDGE_CONTEXT" \
  get networkpolicy -A

echo "===== NETWORK POLICY DEPLOYMENT: PASS ====="
