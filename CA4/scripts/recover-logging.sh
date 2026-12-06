#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CENTRALIZED LOGGING RECOVERY ====="

check_logs() {
    for attempt in 1 2 3 4 5 6; do
        echo "Log correlation attempt: $attempt/6"

        if bash "$ROOT/scripts/verify-centralized-logs.sh" \
            </dev/null
        then
            return 0
        fi

        sleep 10
    done

    return 1
}

if check_logs; then
    echo "Centralized logging recovered without restart"
else
    echo "Cloud Alloy recovery required"

    cloud_ssh "sudo k3s kubectl rollout restart \
      deployment/alloy \
      -n '$MONITORING_NAMESPACE'" </dev/null

    cloud_ssh "sudo k3s kubectl rollout status \
      deployment/alloy \
      -n '$MONITORING_NAMESPACE' \
      --timeout=180s" </dev/null

    check_logs
fi

echo "===== CENTRALIZED LOGGING RECOVERY: PASS ====="
