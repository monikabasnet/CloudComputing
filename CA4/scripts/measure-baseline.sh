#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

mkdir -p "$ROOT/evidence/measurements"

export CA4_BASELINE_CSV="$ROOT/evidence/measurements/baseline-$(date -u '+%Y%m%dT%H%M%SZ').csv"

python3 - \
  "$BASELINE_DURATION_SECONDS" \
  "$HEALTH_CHECK_INTERVAL_SECONDS" \
  "$PRODUCER_METRICS_PORT" \
  "$REST_EDGE_PORT" \
  "$KAFKA_TOPIC" <<'PY'

import csv
import json
import os
import statistics
import sys
import time
import urllib.request
from datetime import datetime, timezone

duration = int(sys.argv[1])
interval = int(sys.argv[2])
metrics_port = int(sys.argv[3])
rest_port = int(sys.argv[4])
topic = sys.argv[5]

metrics_url = f"http://127.0.0.1:{metrics_port}/metrics"
health_url = f"http://127.0.0.1:{rest_port}/health"

output = os.environ["CA4_BASELINE_CSV"]


def read_metrics():
    with urllib.request.urlopen(metrics_url, timeout=5) as response:
        content = response.read().decode()

    produced = None
    errors = 0.0
    error_metric_present = False

    for line in content.splitlines():
        if line.startswith("# HELP producer_errors_total "):
            error_metric_present = True

        if line.startswith("events_produced_total{"):
            if f'topic="{topic}"' in line:
                produced = float(line.split()[-1])

        if line.startswith(("producer_errors_total{",
                            "producer_errors_total ")):
            errors += float(line.split()[-1])

    if produced is None:
        raise RuntimeError("Producer event counter missing")

    if not error_metric_present:
        raise RuntimeError("Producer error metric missing")

    return produced, errors


def check_health():
    start = time.monotonic()

    try:
        with urllib.request.urlopen(health_url, timeout=3) as response:
            result = json.load(response)

        healthy = (
            result.get("status") == "ok"
            and result.get("mongodb") == "connected"
        )

    except Exception:
        healthy = False

    latency = (time.monotonic() - start) * 1000

    return healthy, latency


print("===== CA4 QUANTITATIVE BASELINE =====", flush=True)
print(f"Target duration: {duration} seconds")
print(f"Sampling interval: {interval} seconds")
print(f"Configured topic: {topic}")

start_time = time.monotonic()
initial_events, initial_errors = read_metrics()

print(f"Initial published counter: {initial_events:.0f}")
print(f"Initial error counter: {initial_errors:.0f}")

print("===== BASELINE SAMPLES =====", flush=True)

samples = []
previous_events = initial_events
previous_errors = initial_errors

with open(output, "w", newline="") as file:
    writer = csv.writer(file)

    writer.writerow([
        "timestamp_utc",
        "elapsed_seconds",
        "published_total",
        "producer_errors_total",
        "rest_healthy",
        "rest_latency_ms"
    ])

    while True:
        produced, errors = read_metrics()
        healthy, latency = check_health()

        elapsed = time.monotonic() - start_time

        if produced < previous_events or errors < previous_errors:
            raise SystemExit("FAIL: Producer counter reset detected")

        previous_events = produced
        previous_errors = errors

        timestamp = datetime.now(timezone.utc).isoformat()

        samples.append((elapsed, produced, errors, healthy, latency))

        writer.writerow([
            timestamp,
            round(elapsed, 3),
            produced,
            errors,
            int(healthy),
            round(latency, 3)
        ])

        file.flush()

        print(
            f"Elapsed={elapsed:6.1f}s "
            f"Published={produced:.0f} "
            f"Errors={errors:.0f} "
            f"REST={'OK' if healthy else 'FAIL'} "
            f"Latency={latency:.2f}ms",
            flush=True
        )

        if elapsed >= duration:
            break

        time.sleep(min(interval, duration - elapsed))

elapsed, final_events, final_errors, _, _ = samples[-1]

published = final_events - initial_events
new_errors = final_errors - initial_errors

successful_checks = sum(row[3] for row in samples)
availability = successful_checks / len(samples) * 100

latencies = [row[4] for row in samples if row[3]]

print("===== BASELINE MEASUREMENT SUMMARY =====")
print(f"Actual duration: {elapsed:.2f} seconds")
print(f"Initial published counter: {initial_events:.0f}")
print(f"Final published counter: {final_events:.0f}")
print(f"Events published during baseline: {published:.0f}")
print(f"Average publication throughput: {published / elapsed:.3f} events/sec")
print(f"New producer errors: {new_errors:.0f}")
print(f"REST health checks: {len(samples)}")
print(f"Successful health checks: {successful_checks}")
print(f"Sampled REST availability: {availability:.2f}%")

if latencies:
    print(f"Mean REST latency: {statistics.mean(latencies):.2f} ms")
    print(f"Maximum REST latency: {max(latencies):.2f} ms")

print("CSV evidence:", os.path.basename(output))

if published <= 0 or new_errors != 0 or availability != 100:
    raise SystemExit("===== BASELINE VALIDATION: FAIL =====")

print("===== BASELINE VALIDATION: PASS =====")

PY
