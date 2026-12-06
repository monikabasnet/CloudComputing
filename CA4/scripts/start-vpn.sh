#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/common.sh"

GATEWAY="$VPN_GATEWAY_CONTAINER"
KEY_DIR="$ROOT/networking/wireguard/generated"

for file in edge.key edge.pub cloud.key cloud.pub; do
    test -s "$KEY_DIR/$file"
done

docker exec "$GATEWAY" wg --version >/dev/null
cloud_ssh "sudo -n true"

echo "===== CONFIGURING CLOUD VPN ====="

{
    printf '[Interface]\n'
    printf 'PrivateKey = %s\n' "$(cat "$KEY_DIR/cloud.key")"
    printf 'ListenPort = %s\n' "$VPN_PORT"
    printf '[Peer]\n'
    printf 'PublicKey = %s\n' "$(cat "$KEY_DIR/edge.pub")"
    printf 'AllowedIPs = %s/32, %s\n' \
        "$VPN_EDGE_IP" "$EDGE_POD_CIDR"
} | cloud_ssh "
    sudo sh -c '
        umask 077
        cat > /etc/wireguard/${VPN_INTERFACE}.conf
    '
"

cloud_ssh "
    set -e

    sudo sysctl -w net.ipv4.ip_forward=1

    if ! sudo ip link show '$VPN_INTERFACE' >/dev/null 2>&1; then
        sudo ip link add '$VPN_INTERFACE' type wireguard
    fi

    sudo wg setconf '$VPN_INTERFACE' \
        '/etc/wireguard/${VPN_INTERFACE}.conf'

    sudo ip address replace \
        '$VPN_CLOUD_IP/$VPN_PREFIX' dev '$VPN_INTERFACE'

    sudo ip link set '$VPN_INTERFACE' mtu '$VPN_MTU' up

    sudo ip route replace '$EDGE_POD_CIDR' \
        dev '$VPN_INTERFACE'
"

echo "===== CONFIGURING EDGE VPN ====="

{
    printf '[Interface]\n'
    printf 'PrivateKey = %s\n' "$(cat "$KEY_DIR/edge.key")"
    printf '[Peer]\n'
    printf 'PublicKey = %s\n' "$(cat "$KEY_DIR/cloud.pub")"
    printf 'Endpoint = %s:%s\n' "$CLOUD_IP" "$VPN_PORT"
    printf 'AllowedIPs = %s/32, %s\n' \
        "$VPN_CLOUD_IP" "$CLOUD_POD_CIDR"
    printf 'PersistentKeepalive = %s\n' "$VPN_KEEPALIVE"
} | docker exec -i "$GATEWAY" sh -c "
    umask 077
    cat > /tmp/${VPN_INTERFACE}.conf
"

docker exec "$GATEWAY" sh -ec "
    if ! ip link show '$VPN_INTERFACE' >/dev/null 2>&1; then
        ip link add '$VPN_INTERFACE' type wireguard
    fi

    wg setconf '$VPN_INTERFACE' /tmp/${VPN_INTERFACE}.conf
    rm -f /tmp/${VPN_INTERFACE}.conf

    ip address replace '$VPN_EDGE_IP/$VPN_PREFIX' \
        dev '$VPN_INTERFACE'

    ip link set '$VPN_INTERFACE' mtu '$VPN_MTU' up

    ip route replace '$CLOUD_POD_CIDR' \
        dev '$VPN_INTERFACE'
"

docker exec "$EDGE_NODE" \
    sysctl -w net.ipv4.ip_forward=1

echo "===== VPN CONNECTIVITY TEST ====="

docker exec "$GATEWAY" \
    ping -c 3 -W 3 "$VPN_CLOUD_IP"

echo "===== VPN GATEWAY CONNECTIVITY: PASS ====="
