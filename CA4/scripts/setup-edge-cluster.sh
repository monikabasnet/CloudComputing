#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

echo "===== EDGE KUBERNETES INITIALIZATION ====="

if k3d cluster list --no-headers |
   awk '{print $1}' |
   grep -Fxq "$EDGE_CLUSTER"
then
    echo "Existing edge cluster found"
    echo "Preserving existing cluster"

    k3d cluster start "$EDGE_CLUSTER"
else
    k3d cluster create "$EDGE_CLUSTER" \
      --image "rancher/k3s:$K3S_VERSION" \
      --servers 1 \
      --agents 0 \
      --k3s-arg "--cluster-cidr=$EDGE_CLUSTER_CIDR@server:0" \
      --k3s-arg "--service-cidr=$EDGE_SERVICE_CIDR@server:0" \
      --k3s-arg "--disable=traefik@server:0" \
      --k3s-arg "--disable=servicelb@server:0" \
      --wait
fi

kubectl --context "$EDGE_CONTEXT" \
  wait --for=condition=Ready nodes --all \
  --timeout=180s

kubectl --context "$EDGE_CONTEXT" get nodes

echo "===== EDGE CLUSTER INITIALIZATION: PASS ====="
