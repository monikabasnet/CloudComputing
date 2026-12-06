#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/common.sh"

KEY_DIR="$ROOT/networking/wireguard/generated"

mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR"

for site in edge cloud; do
    if [ ! -f "$KEY_DIR/$site.key" ]; then
        wg genkey > "$KEY_DIR/$site.key"
    fi

    wg pubkey < "$KEY_DIR/$site.key" \
        > "$KEY_DIR/$site.pub"

    chmod 600 "$KEY_DIR/$site.key"

    echo "$site VPN key pair: READY"
done

echo "===== VPN KEY GENERATION: PASS ====="
