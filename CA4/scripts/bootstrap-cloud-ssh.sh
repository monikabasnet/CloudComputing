#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

PROVISIONING_KEY="${CA4_PROVISIONING_KEY:-$HOME/.ssh/ca4_ed25519}"

echo "===== CLOUD SSH BOOTSTRAP ====="

if cloud_ssh "true" </dev/null 2>/dev/null; then
    echo "Existing operational SSH access preserved"
    echo "===== CLOUD SSH BOOTSTRAP: PASS ====="
    exit 0
fi

test -s "$PROVISIONING_KEY"
test -s "$SSH_KEY.pub"

echo "Operational SSH access unavailable"
echo "Checking original provisioning access"

ssh -i "$PROVISIONING_KEY" \
    -o IdentitiesOnly=yes \
    -o StrictHostKeyChecking=yes \
    -o BatchMode=yes \
    -o ConnectTimeout=15 \
    "$CLOUD_SSH_USER@$CLOUD_IP" \
    "true" </dev/null

ssh -i "$PROVISIONING_KEY" \
    -o IdentitiesOnly=yes \
    -o StrictHostKeyChecking=yes \
    -o BatchMode=yes \
    -o ConnectTimeout=15 \
    "$CLOUD_SSH_USER@$CLOUD_IP" '
        set -eu
        umask 077

        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"

        touch "$HOME/.ssh/authorized_keys"
        chmod 600 "$HOME/.ssh/authorized_keys"

        IFS= read -r key

        if ! grep -Fxq -- "$key" "$HOME/.ssh/authorized_keys"; then
            printf "%s\n" "$key" >> "$HOME/.ssh/authorized_keys"
        fi
    ' < "$SSH_KEY.pub"

cloud_ssh "true" </dev/null

echo "Operational SSH access verified"
echo "===== CLOUD SSH BOOTSTRAP: PASS ====="
