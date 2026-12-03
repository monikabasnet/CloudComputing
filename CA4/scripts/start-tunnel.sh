#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

RUNTIME="$ROOT/.runtime"
SOCKET="$RUNTIME/tunnel.sock"
TARGET="$CLOUD_USER@$CLOUD_IP"

mkdir -p "$RUNTIME"
chmod 700 "$RUNTIME"

echo "===== CA4 SECURE CROSS-SITE TUNNEL ====="

if [ -S "$SOCKET" ]; then
  if ssh -S "$SOCKET" -O check "$TARGET" 2>/dev/null; then
    echo "SSH tunnel: ALREADY RUNNING"
    exit 0
  fi

  rm -f "$SOCKET"
fi

for port in "$KAFKA_EDGE_PORT" "$REST_EDGE_PORT"; do
  if lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "ERROR: Local port $port is occupied"
    exit 1
  fi
done

echo "Local tunnel ports: AVAILABLE"

ssh -f -N -M \
  -S "$SOCKET" \
  -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -o ConnectTimeout=15 \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=15 \
  -o ServerAliveCountMax=3 \
  -L "127.0.0.1:${KAFKA_EDGE_PORT}:127.0.0.1:${KAFKA_EXTERNAL_PORT}" \
  -L "127.0.0.1:${REST_EDGE_PORT}:127.0.0.1:${REST_API_PORT}" \
  "$TARGET"

echo "===== SSH CONTROL CONNECTION ====="

ssh -S "$SOCKET" -O check "$TARGET"

echo "===== LOCAL FORWARDING PORTS ====="

for port in "$KAFKA_EDGE_PORT" "$REST_EDGE_PORT"; do
  lsof -nP -iTCP:"$port" -sTCP:LISTEN
done

echo "===== FORWARDED REST HEALTH CHECK ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${REST_EDGE_PORT}/health" |
  python3 -m json.tool

echo "Cross-site REST connectivity: PASS"

echo "===== SSH TUNNEL STARTUP COMPLETE ====="
