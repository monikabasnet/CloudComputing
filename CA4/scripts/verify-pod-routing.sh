#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

EDGE_POD_IP=$(kubectl --context "$EDGE_CONTEXT" \
    get pod vpn-probe -n "$APP_NAMESPACE" \
    -o jsonpath='{.status.podIP}')

CLOUD_POD_IP=$(cloud_ssh \
    "sudo k3s kubectl get pod vpn-probe \
    -n '$APP_NAMESPACE' \
    -o jsonpath='{.status.podIP}'")

echo "===== CROSS-SITE POD NETWORK ====="

echo "Edge pod: $EDGE_POD_IP"
echo "Cloud pod: $CLOUD_POD_IP"

echo "===== EDGE POD TO CLOUD POD ====="

kubectl --context "$EDGE_CONTEXT" \
    exec -n "$APP_NAMESPACE" vpn-probe -- \
    ping -c 3 -W 3 "$CLOUD_POD_IP"

echo "===== EDGE TO CLOUD HTTP ====="

kubectl --context "$EDGE_CONTEXT" \
    exec -n "$APP_NAMESPACE" vpn-probe -- \
    wget -T 5 -qO- "http://$CLOUD_POD_IP:8080/"

echo "===== CLOUD POD TO EDGE POD ====="

cloud_ssh "sudo k3s kubectl exec \
    -n '$APP_NAMESPACE' vpn-probe -- \
    ping -c 3 -W 3 '$EDGE_POD_IP'"

echo "===== CLOUD TO EDGE HTTP ====="

cloud_ssh "sudo k3s kubectl exec \
    -n '$APP_NAMESPACE' vpn-probe -- \
    wget -T 5 -qO- 'http://$EDGE_POD_IP:8080/'"

echo "===== BIDIRECTIONAL POD CONNECTIVITY: PASS ====="
