#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/common.sh"

TRUSTED="$ROOT/config/generated/ssh/cloud-host-ed25519.pub"

test -s "$TRUSTED"

SCAN=$(mktemp)
trap 'rm -f "$SCAN"' EXIT

echo "===== CLOUD HOST IDENTITY VERIFICATION ====="

ssh-keyscan -T 10 -t ed25519 "$CLOUD_IP" \
  2>/dev/null > "$SCAN"

EXPECTED=$(awk 'NR==1 {print $1, $2}' "$TRUSTED")

OBSERVED=$(awk '$2=="ssh-ed25519" {print $2, $3}' \
  "$SCAN" | sort -u)

if [ -z "$OBSERVED" ] || [ "$EXPECTED" != "$OBSERVED" ]; then
    echo "STOP: Cloud host identity mismatch."
    exit 1
fi

echo "Cloud host public key: MATCH"

KNOWN="$HOME/.ssh/known_hosts"

mkdir -p "$HOME/.ssh"
touch "$KNOWN"
chmod 600 "$KNOWN"

if ssh-keygen -F "$CLOUD_IP" -f "$KNOWN" >/dev/null; then
    echo "Existing host registration preserved"
else
    cat "$SCAN" >> "$KNOWN"
    echo "Verified cloud address registered"
fi

cloud_ssh "true" </dev/null

echo "Strict SSH verification: PASS"
echo "===== CLOUD HOST IDENTITY VERIFICATION: PASS ====="
