#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CLUSTER="ca4-edge"
CONTEXT="k3d-ca4-edge"
IMAGE="ca4-producer:ca3-extension-v1"

for tool in docker k3d kubectl; do
    command -v "$tool" >/dev/null || {
        echo "Missing required tool: $tool"
        exit 1
    }
done

docker info >/dev/null

if ! k3d cluster list --no-headers |
    awk '{print $1}' | grep -qx "$CLUSTER"; then

    k3d cluster create "$CLUSTER" \
      --image rancher/k3s:v1.36.4-k3s1 \
      --servers 1 \
      --agents 0 \
      --k3s-arg '--disable=traefik@server:0' \
      --k3s-arg '--disable=servicelb@server:0' \
      --wait \
      --timeout 180s
fi

kubectl --context "$CONTEXT" wait \
    --for=condition=Ready nodes --all \
    --timeout=180s

for namespace in ca4 monitoring; do
    kubectl --context "$CONTEXT" \
        create namespace "$namespace" \
        --dry-run=client -o yaml |
    kubectl --context "$CONTEXT" apply -f -
done

docker build \
    -t "$IMAGE" \
    "$ROOT/CA3/producer"

k3d image import "$IMAGE" -c "$CLUSTER"

kubectl --context "$CONTEXT" apply \
    -f "$ROOT/CA4/sites/edge/kubernetes/producer-config.yaml"

echo "===== EDGE KUBERNETES FOUNDATION: PASS ====="

kubectl --context "$CONTEXT" get nodes
kubectl --context "$CONTEXT" get configmap,service -n ca4

echo "Producer deployment requires cloud connectivity and TLS secrets."
