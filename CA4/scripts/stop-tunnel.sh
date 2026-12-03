#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

SOCKET="$ROOT/.runtime/tunnel.sock"
TARGET="$CLOUD_USER@$CLOUD_IP"

echo "===== CA4 CONTROLLED TUNNEL SHUTDOWN ====="

if [ -S "$SOCKET" ]; then
  if ssh -S "$SOCKET" -O check "$TARGET" \
    >/dev/null 2>&1; then

    ssh -S "$SOCKET" -O exit "$TARGET"

    echo "CA4 SSH shutdown requested: PASS"
  else
    echo "Inactive control socket detected"
  fi
else
  echo "CA4 tunnel already stopped"
fi

for attempt in $(seq 1 10); do
  if ! lsof -nP -iTCP:"$KAFKA_EDGE_PORT" \
      -sTCP:LISTEN >/dev/null 2>&1 &&
     ! lsof -nP -iTCP:"$REST_EDGE_PORT" \
      -sTCP:LISTEN >/dev/null 2>&1; then
    break
  fi

  sleep 1
done

echo "===== FORWARDING PORT SHUTDOWN VALIDATION ====="

for port in "$KAFKA_EDGE_PORT" "$REST_EDGE_PORT"; do
  if lsof -nP -iTCP:"$port" \
    -sTCP:LISTEN >/dev/null 2>&1; then

    echo "ERROR: Port $port is still listening"
    exit 1
  fi

  echo "Local forwarding port $port: CLOSED - PASS"
done

if [ -S "$SOCKET" ]; then
  rm -f "$SOCKET"
fi

echo "===== CA4 TUNNEL SHUTDOWN: PASS ====="
