#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

echo "===== CA4 LIVE PUBLICATION PROGRESS ====="

echo "===== VALIDATION TIMESTAMP UTC ====="

date -u '+%Y-%m-%dT%H:%M:%SZ'

python3 - "$PRODUCER_METRICS_PORT" "$KAFKA_TOPIC" <<'PY'
import json
import math
import re
import sys
import time
import urllib.request

port = sys.argv[1]
topic = sys.argv[2]

url = f"http://127.0.0.1:{port}/metrics"

def read_metrics():
    with urllib.request.urlopen(url, timeout=10) as response:
        lines = response.read().decode().splitlines()

    def counter(name, required=True):
        values = []

        for line in lines:
            if not line.startswith(name + "{"):
                continue

            labels = line.split("}", 1)[0]

            if f'topic="{topic}"' not in labels:
                continue

            value = float(line.split()[-1])

            assert math.isfinite(value)
            assert value >= 0

            values.append(value)

        if required and not values:
            raise RuntimeError("Missing metric: " + name)

        return sum(values)

    return {
        "published": counter("events_produced_total"),
        "errors": counter("producer_errors_total", False),
        "created": counter("events_produced_created")
    }

print("===== INITIAL PRODUCER COUNTERS =====")

before = read_metrics()

print("Initial publications:", int(before["published"]))
print("Initial historical errors:", int(before["errors"]))

start = time.monotonic()

print("===== LIVE OBSERVATION WINDOW =====")
print("Observation duration: 15 seconds", flush=True)

for sample in range(1, 6):

    time.sleep(3)

    current = read_metrics()

    assert current["created"] == before["created"]
    assert current["published"] >= before["published"]
    assert current["errors"] >= before["errors"]

    print(
        f"Sample {sample}: "
        f"Published={int(current['published'])} "
        f"Errors={int(current['errors'])}",
        flush=True
    )

after = current
elapsed = time.monotonic() - start

published = after["published"] - before["published"]
errors = after["errors"] - before["errors"]

print("===== LIVE PUBLICATION SUMMARY =====")

print(f"Actual observation duration: {elapsed:.2f} seconds")
print("Initial publication counter:", int(before["published"]))
print("Final publication counter:", int(after["published"]))
print("New successful publications:", int(published))
print("New publishing errors:", int(errors))
print(f"Observed throughput: {published / elapsed:.3f} events/sec")

assert published > 0, "No live publication progress"
assert errors == 0, "New publishing errors observed"

print("Producer metrics session consistency: PASS")
print("Live publication progress: PASS")
print("No new publishing errors: PASS")
PY

echo "===== CURRENT END-TO-END VERIFICATION ====="

bash "$ROOT/scripts/verify-end-to-end.sh"

echo "===== CA4 LIVE PUBLICATION VALIDATION: PASS ====="
