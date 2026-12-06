#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== APPLICATION PIPELINE RECOVERY ====="

START=$(date +%s)
DEADLINE=$((START + RECOVERY_TIMEOUT_SECONDS))
ATTEMPT=0

while true; do
    ATTEMPT=$((ATTEMPT + 1))

    echo "Pipeline recovery attempt: $ATTEMPT"

    if bash "$ROOT/scripts/verify-pipeline.sh" </dev/null; then
        END=$(date +%s)

        echo "Pipeline recovery check duration: $((END - START)) seconds"
        echo "Pipeline recovered without manual restart"
        echo "===== APPLICATION PIPELINE RECOVERY: PASS ====="
        exit 0
    fi

    NOW=$(date +%s)

    if [ "$NOW" -ge "$DEADLINE" ]; then
        echo "STOP: Application recovery timeout exceeded"
        exit 1
    fi

    echo "Waiting for distributed application recovery"
    sleep 10
done
