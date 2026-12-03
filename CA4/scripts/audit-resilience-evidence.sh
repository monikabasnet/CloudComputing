#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "===== CA4 QUANTITATIVE EVIDENCE AUDIT ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== ORIGINAL EXPERIMENT INTEGRITY ====="

(
  cd "$ROOT/evidence/measurements/original-experiment"
  shasum -a 256 -c SHA256SUMS.txt
)

python3 - "$ROOT" <<'PY'
import csv
import json
import math
import sys
import uuid
from pathlib import Path

root = Path(sys.argv[1])
measurements = root / "evidence" / "measurements"

original = measurements / "original-experiment"

improved = (
    measurements /
    "improved-experiment-20261203T034442Z"
)

baseline = original / "baseline-20261203T032435Z.csv"
recovery1 = original / "recovery-20261203T032829Z.csv"
recovery2 = measurements / "recovery-20261203T034443Z.csv"

required = [
    baseline,
    recovery1,
    recovery2,
    improved / "publication-errors.json",
    improved / "failed-event-ids.json",
    improved / "reconciliation-results.json",
    improved / "recovery-output.txt",
    improved / "producer-test.log",
    improved / "start-utc.txt",
    improved / "end-utc.txt"
]

print("===== REQUIRED EVIDENCE INVENTORY =====")

for path in required:
    assert path.is_file(), f"Missing file: {path.name}"
    assert path.stat().st_size > 0, f"Empty file: {path.name}"

    print(f"{path.name}: PASS")

print("Required evidence files:", len(required))

print("===== CSV STRUCTURE VALIDATION =====")

def validate_csv(path, recovery=False):

    with path.open(newline="") as file:
        reader = csv.DictReader(file)
        rows = list(reader)

        columns = {
            "timestamp_utc",
            "elapsed_seconds",
            "published_total",
            "producer_errors_total",
            "rest_healthy"
        }

        columns.add(
            "phase" if recovery else "rest_latency_ms"
        )

        assert columns.issubset(
            set(reader.fieldnames or [])
        )

    assert len(rows) > 1

    elapsed = [
        float(row["elapsed_seconds"])
        for row in rows
    ]

    published = [
        float(row["published_total"])
        for row in rows
    ]

    errors = [
        float(row["producer_errors_total"])
        for row in rows
    ]

    assert all(
        math.isfinite(value) and value >= 0
        for value in elapsed + published + errors
    )

    assert all(
        b >= a for a, b in zip(elapsed, elapsed[1:])
    )

    assert all(
        b >= a for a, b in zip(published, published[1:])
    )

    assert all(
        b >= a for a, b in zip(errors, errors[1:])
    )

    assert all(
        row["rest_healthy"] in ("0", "1")
        for row in rows
    )

    if recovery:
        phases = {row["phase"] for row in rows}

        assert phases == {
            "before_failure",
            "outage",
            "recovery",
            "post_recovery"
        }

        assert any(
            row["phase"] == "outage"
            and row["rest_healthy"] == "0"
            for row in rows
        )

        assert rows[-1]["rest_healthy"] == "1"

    else:
        assert all(
            math.isfinite(float(row["rest_latency_ms"]))
            and float(row["rest_latency_ms"]) >= 0
            for row in rows
        )

    print(f"{path.name}: {len(rows)} samples")
    print("CSV structure and counter consistency: PASS")

    return rows


baseline_rows = validate_csv(baseline)
original_rows = validate_csv(recovery1, True)
improved_rows = validate_csv(recovery2, True)

print("===== BASELINE EVIDENCE VALIDATION =====")

assert len(baseline_rows) == 30

assert all(
    row["rest_healthy"] == "1"
    for row in baseline_rows
)

print("Baseline health checks: 30/30")
print("Baseline sampled availability: 100.00%")
print("Baseline evidence validation: PASS")

print("===== RECOVERY ERROR COUNTER VALIDATION =====")

def error_delta(rows):
    return (
        float(rows[-1]["producer_errors_total"])
        - float(rows[0]["producer_errors_total"])
    )

original_errors = error_delta(original_rows)
improved_errors = error_delta(improved_rows)

assert original_errors == 5
assert improved_errors == 4

print("Original experiment errors:", int(original_errors))
print("Improved experiment errors:", int(improved_errors))
print("Recovery error counter validation: PASS")

print("===== EVENT RECONCILIATION EVIDENCE =====")

errors = json.loads(
    (improved / "publication-errors.json").read_text()
)

ids = json.loads(
    (improved / "failed-event-ids.json").read_text()
)

results = json.loads(
    (improved / "reconciliation-results.json").read_text()
)

assert len(errors) == len(ids) == len(results) == 4

assert all(
    str(uuid.UUID(value)) == value
    for value in ids
)

assert len(set(ids)) == 4

assert {
    record["event_id"] for record in errors
} == set(ids)

assert {
    record["event_id"] for record in results
} == set(ids)

for result in results:
    assert result["document_count"] == 1
    assert len(result["records"]) == 1

    assert (
        result["records"][0]["event_id"]
        == result["event_id"]
    )

print("Validated timed-out event IDs: 4")
print("Matching MongoDB records: 4")
print("Missing investigated events: 0")
print("Duplicate investigated events: 0")
print("Event reconciliation evidence: PASS")

print("===== QUANTITATIVE EVIDENCE AUDIT: PASS =====")

PY
