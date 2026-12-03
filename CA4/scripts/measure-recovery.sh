#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

mkdir -p "$ROOT/evidence/measurements"

python3 - \
  "$ROOT" \
  "$FAILURE_DURATION_SECONDS" \
  "$RECOVERY_TIMEOUT_SECONDS" \
  "$HEALTH_CHECK_INTERVAL_SECONDS" \
  "$PRODUCER_METRICS_PORT" \
  "$REST_EDGE_PORT" \
  "$KAFKA_TOPIC" <<'PY'

import csv
import json
import subprocess
import sys
import time
import urllib.request
from pathlib import Path
from datetime import datetime, timezone

root = Path(sys.argv[1])
failure_duration = int(sys.argv[2])
recovery_timeout = int(sys.argv[3])
interval = int(sys.argv[4])
metrics_port = int(sys.argv[5])
rest_port = int(sys.argv[6])
topic = sys.argv[7]

metrics_url = f"http://127.0.0.1:{metrics_port}/metrics"
health_url = f"http://127.0.0.1:{rest_port}/health"

stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

output = (
    root / "evidence" / "measurements"
    / f"recovery-{stamp}.csv"
)

start_script = root / "scripts" / "start-tunnel.sh"
stop_script = root / "scripts" / "stop-tunnel.sh"


def metrics():
    with urllib.request.urlopen(metrics_url, timeout=5) as response:
        text = response.read().decode()

    produced = None
    errors = 0
    error_metric_present = False

    for line in text.splitlines():
        if line.startswith("# HELP producer_errors_total "):
            error_metric_present = True

        if line.startswith("events_produced_total{"):
            if f'topic="{topic}"' in line:
                produced = float(line.split()[-1])

        if line.startswith(("producer_errors_total{",
                            "producer_errors_total ")):
            errors += float(line.split()[-1])

    if produced is None or not error_metric_present:
        raise RuntimeError("Required producer metrics missing")

    return produced, errors


def health():
    try:
        with urllib.request.urlopen(
            health_url, timeout=3
        ) as response:
            result = json.load(response)

        return (
            result.get("status") == "ok"
            and result.get("mongodb") == "connected"
        )

    except Exception:
        return False


def run_script(path):
    subprocess.run(
        ["bash", str(path)],
        check=True,
        timeout=60,
        stdin=subprocess.DEVNULL
    )


print("===== CA4 CONTROLLED FAILURE AND RECOVERY =====")
print("Failure duration:", failure_duration, "seconds")
print("Recovery timeout:", recovery_timeout, "seconds")
print("Sampling interval:", interval, "seconds")

if not health():
    raise SystemExit("FAIL: Initial REST health unavailable")

initial_events, initial_errors = metrics()

print("Initial published counter:", initial_events)
print("Initial producer errors:", initial_errors)
print("Pre-failure health: PASS", flush=True)

start_time = time.monotonic()
previous_events = initial_events
previous_errors = initial_errors

restore_required = False
first_failed = None
first_rest_recovered = None
first_publish_recovered = None

with open(output, "w", newline="") as file:
    writer = csv.writer(file)

    writer.writerow([
        "timestamp_utc",
        "elapsed_seconds",
        "phase",
        "published_total",
        "producer_errors_total",
        "rest_healthy"
    ])

    def sample(phase):
        global previous_events, previous_errors

        produced, errors = metrics()
        healthy = health()
        now = time.monotonic()

        if (
            produced < previous_events
            or errors < previous_errors
        ):
            raise RuntimeError("Producer counter reset detected")

        previous_events = produced
        previous_errors = errors

        elapsed = now - start_time

        writer.writerow([
            datetime.now(timezone.utc).isoformat(),
            round(elapsed, 3),
            phase,
            produced,
            errors,
            int(healthy)
        ])

        file.flush()

        print(
            f"Phase={phase} "
            f"Elapsed={elapsed:.2f}s "
            f"Published={produced:.0f} "
            f"Errors={errors:.0f} "
            f"REST={'OK' if healthy else 'FAIL'}",
            flush=True
        )

        return now, produced, errors, healthy

    try:
        sample("before_failure")

        print("===== INTRODUCING CONTROLLED FAILURE =====",
              flush=True)

        restore_required = True

        run_script(stop_script)

        failure_start = time.monotonic()

        print("===== OUTAGE MEASUREMENTS =====", flush=True)

        while True:
            now, produced, errors, healthy = sample("outage")

            if not healthy and first_failed is None:
                first_failed = now

            remaining = failure_duration - (
                time.monotonic() - failure_start
            )

            if remaining <= 0:
                break

            time.sleep(min(interval, remaining))

        outage_events, outage_errors = metrics()

        print("===== RESTORING SSH TUNNEL =====", flush=True)

        recovery_start = time.monotonic()

        actual_hold = recovery_start - failure_start

        run_script(start_script)

        restore_required = False

        print("===== RECOVERY MEASUREMENTS =====", flush=True)

        while True:
            now, produced, errors, healthy = sample("recovery")

            if healthy and first_rest_recovered is None:
                first_rest_recovered = now

            if (
                produced > outage_events
                and first_publish_recovered is None
            ):
                first_publish_recovered = now

            if (
                first_rest_recovered is not None
                and first_publish_recovered is not None
            ):
                break

            if now - recovery_start >= recovery_timeout:
                raise RuntimeError("Recovery timeout exceeded")

            time.sleep(interval)

        print("===== POST-RECOVERY OBSERVATION =====",
              flush=True)

        time.sleep(10)

        _, final_events, final_errors, final_health = sample(
            "post_recovery"
        )

        if first_failed is None:
            raise RuntimeError("Expected REST outage not observed")

        if not final_health:
            raise RuntimeError("Post-recovery REST health failed")

        if final_events <= outage_events:
            raise RuntimeError("Publication recovery not observed")

        print("===== RESILIENCE MEASUREMENT SUMMARY =====")

        print(f"Actual controlled hold: {actual_hold:.2f} seconds")

        print(
            "Observed REST outage interval: "
            f"{first_rest_recovered - first_failed:.2f} seconds"
        )

        print(
            "REST recovery after restoration initiated: "
            f"{first_rest_recovered - recovery_start:.2f} seconds"
        )

        print(
            "Publication recovery after restoration initiated: "
            f"{first_publish_recovered - recovery_start:.2f} seconds"
        )

        print(
            "Publications before restoration: "
            f"{outage_events - initial_events:.0f}"
        )

        print(
            "Publications after restoration initiated: "
            f"{final_events - outage_events:.0f}"
        )

        print(
            "New producer errors before restoration: "
            f"{outage_errors - initial_errors:.0f}"
        )

        print(
            "Total new producer errors during drill: "
            f"{final_errors - initial_errors:.0f}"
        )

        print("Post-recovery REST health: PASS")
        print("Publication recovery: PASS")
        print("CSV evidence:", output.name)

        print("===== CONTROLLED RECOVERY VALIDATION: PASS =====")

    finally:
        if restore_required:
            print("===== SAFETY TUNNEL RESTORATION =====",
                  flush=True)

            try:
                run_script(start_script)
            except Exception:
                print(
                    "WARNING: Restore tunnel manually using "
                    "CA4/scripts/start-tunnel.sh",
                    flush=True
                )

PY
