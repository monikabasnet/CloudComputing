#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

GATEWAY="$VPN_GATEWAY_CONTAINER"
OUT="$ROOT/evidence/validation/vpn-failure-results.csv"
OUTAGE_SECONDS="$FAILURE_DURATION_SECONDS"

mkdir -p "$(dirname "$OUT")"

restore_vpn() {
    docker exec "$GATEWAY" \
      ip link set "$VPN_INTERFACE" up

    docker exec "$GATEWAY" \
      ip route replace "$CLOUD_POD_CIDR" \
      dev "$VPN_INTERFACE"
}

trap restore_vpn EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

probe() {
    local phase="$1"
    local timestamp start end result duration

    timestamp=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
    start=$(python3 -c 'import time; print(time.monotonic())')

    if kubectl --context "$EDGE_CONTEXT" \
        exec -n "$APP_NAMESPACE" vpn-probe -- \
        wget -T "$PROBE_TIMEOUT_SECONDS" -qO- \
        "http://$VPN_CLOUD_IP:$REST_API_PORT/health" \
        >/dev/null 2>&1
    then
        result=UP
    else
        result=DOWN
    fi

    end=$(python3 -c 'import time; print(time.monotonic())')

    duration=$(python3 -c \
      "print(round(($end-$start)*1000,2))")

    echo "$timestamp,$phase,$result,$duration" |
      tee -a "$OUT"
}

echo "timestamp,phase,status,probe_duration_ms" > "$OUT"

echo "===== BASELINE CONNECTIVITY ====="

for i in $(seq 1 "$BASELINE_PROBE_COUNT"); do
    probe baseline
    sleep "$PROBE_INTERVAL_SECONDS"
done

if grep -q ',baseline,DOWN,' "$OUT"; then
    echo "STOP: Baseline is unhealthy."
    exit 1
fi

echo "===== VPN FAILURE INJECTION ====="

docker exec "$GATEWAY" \
  ip link set "$VPN_INTERFACE" down

FAILURE_START=$(date +%s)

echo "VPN interface disabled"
echo "Failure timestamp: $(date -u)"
echo "Planned outage: $OUTAGE_SECONDS seconds"

while [ "$(($(date +%s)-FAILURE_START))" -lt "$OUTAGE_SECONDS" ]; do
    probe outage
    sleep "$PROBE_INTERVAL_SECONDS"
done

echo "===== VPN RECOVERY ACTION ====="

restore_vpn

RECOVERY_START=$(date +%s)

echo "VPN interface enabled"

RECOVERED=0

while [ "$(($(date +%s)-RECOVERY_START))" -lt "$RECOVERY_TIMEOUT_SECONDS" ]; do

    probe recovery

    if tail -1 "$OUT" | grep -q ',recovery,UP,'; then
        RECOVERED=1
        break
    fi

    sleep "$PROBE_INTERVAL_SECONDS"
done

if [ "$RECOVERED" -ne 1 ]; then
    echo "FAIL: REST recovery timed out"
    exit 1
fi

RECOVERY_END=$(date +%s)

echo "===== POST-RECOVERY STABILITY ====="

for i in $(seq 1 "$POST_RECOVERY_PROBE_COUNT"); do
    probe post-recovery
    sleep "$PROBE_INTERVAL_SECONDS"
done

echo "===== RESILIENCE MEASUREMENTS ====="

echo "Failure injection to first successful REST probe: $((RECOVERY_END-FAILURE_START)) seconds"

echo "VPN restoration to first successful REST probe: $((RECOVERY_END-RECOVERY_START)) seconds"

python3 - "$OUT" "$POST_RECOVERY_PROBE_COUNT" <<'PY'
import csv
import sys
from collections import Counter

with open(sys.argv[1]) as f:
    rows = list(csv.DictReader(f))

for phase in ("baseline", "outage", "recovery", "post-recovery"):
    samples = [r for r in rows if r["phase"] == phase]
    counts = Counter(r["status"] for r in samples)

    print(
        f"{phase}: "
        f"{counts['UP']} successful, "
        f"{counts['DOWN']} failed"
    )

assert any(
    r["phase"] == "outage" and r["status"] == "DOWN"
    for r in rows
), "Failure was not observed"

post = [r for r in rows if r["phase"] == "post-recovery"]

assert len(post) == int(sys.argv[2])
assert all(r["status"] == "UP" for r in post)

print("Failure observation: PASS")
print("REST recovery: PASS")
print("Post-recovery stability: PASS")
PY

echo "===== VPN FAILURE AND REST RECOVERY: PASS ====="
