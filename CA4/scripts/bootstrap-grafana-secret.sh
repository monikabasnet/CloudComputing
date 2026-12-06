#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/load-config.sh"

OUT="$ROOT/security/generated"
PASSWORD_FILE="$OUT/grafana-password.txt"

mkdir -p "$OUT"

echo "===== GRAFANA SECRET PROVISIONING ====="

if kubectl --context "$EDGE_CONTEXT" \
    get secret grafana-admin \
    -n "$MONITORING_NAMESPACE" >/dev/null 2>&1
then
    echo "Existing Grafana Secret preserved"
else
    if [ ! -s "$PASSWORD_FILE" ]; then
        openssl rand -hex 24 |
          tr -d '\n' > "$PASSWORD_FILE"
    fi

    chmod 600 "$PASSWORD_FILE"

    kubectl --context "$EDGE_CONTEXT" \
      create secret generic grafana-admin \
      -n "$MONITORING_NAMESPACE" \
      --from-file="password=$PASSWORD_FILE"
fi

echo "Grafana password not displayed"
echo "===== GRAFANA SECRET PROVISIONING: PASS ====="
