#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

GATEWAY="$VPN_GATEWAY_CONTAINER"

if docker container inspect "$GATEWAY" >/dev/null 2>&1; then
    echo "Existing VPN gateway preserved"

    if [ "$(docker inspect -f '{{.State.Running}}' "$GATEWAY")" != "true" ]; then
        docker start "$GATEWAY"
    fi
else
    docker build \
        -t "$VPN_GATEWAY_IMAGE" \
        "$ROOT/networking/wireguard"

    docker run -d \
        --name "$GATEWAY" \
        --network "container:$EDGE_NODE" \
        --cap-add NET_ADMIN \
        --cap-add NET_RAW \
        "$VPN_GATEWAY_IMAGE"
fi

echo "===== EDGE VPN GATEWAY VALIDATION ====="

docker exec "$GATEWAY" wg --version
docker exec "$GATEWAY" ip route

docker exec "$GATEWAY" sh -ec '
    ip link add ca4-wg-test type wireguard
    ip link delete ca4-wg-test
    echo "WireGuard interface support: PASS"
'

echo "===== EDGE VPN GATEWAY READY ====="
