#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

GATEWAY=ca4-edge-vpn-gateway

echo "===== EDGE VPN ROUTING ====="

docker exec "$GATEWAY" \
    ip route show dev "$VPN_INTERFACE"

echo "===== CLOUD VPN ROUTING ====="

cloud_ssh "ip route show dev '$VPN_INTERFACE'"

echo "===== EDGE TO CLOUD CONNECTIVITY ====="

docker exec "$GATEWAY" \
    ping -c 3 -W 3 "$VPN_CLOUD_IP"

echo "===== CLOUD TO EDGE CONNECTIVITY ====="

cloud_ssh "ping -c 3 -W 3 '$VPN_EDGE_IP'"

echo "===== WIREGUARD HANDSHAKE VALIDATION ====="

EDGE_HANDSHAKE=$(docker exec "$GATEWAY" \
    wg show "$VPN_INTERFACE" latest-handshakes |
    awk 'NR==1 {print $2}')

CLOUD_HANDSHAKE=$(cloud_ssh \
    "sudo wg show '$VPN_INTERFACE' latest-handshakes" |
    awk 'NR==1 {print $2}')

NOW=$(date +%s)

test "${EDGE_HANDSHAKE:-0}" -gt 0
test "${CLOUD_HANDSHAKE:-0}" -gt 0
test "$((NOW - EDGE_HANDSHAKE))" -lt 180
test "$((NOW - CLOUD_HANDSHAKE))" -lt 180

echo "Edge handshake: PASS"
echo "Cloud handshake: PASS"

echo "===== VPN GATEWAY VERIFICATION: PASS ====="
