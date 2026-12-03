#!/usr/bin/env python3

import csv
import json
import re
import statistics
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parents[1]
MEASUREMENTS = ROOT / "evidence" / "measurements"
ORIGINAL = MEASUREMENTS / "original-experiment"
IMPROVED = MEASUREMENTS / "improved-experiment-20261203T034442Z"
REPORTS = ROOT / "reports"
FIGURES = REPORTS / "figures"

FIGURES.mkdir(parents=True, exist_ok=True)

plt.rcParams.update({
    "figure.figsize": (10, 5),
    "figure.dpi": 150,
    "font.size": 11,
    "axes.grid": True,
    "grid.alpha": 0.25,
    "axes.spines.top": False,
    "axes.spines.right": False
})


def read_csv(path):
    with path.open(newline="") as file:
        return list(csv.DictReader(file))


def read_json(path):
    return json.loads(path.read_text())


def values(rows, key):
    return [float(row[key]) for row in rows]


def cumulative(rows, key):
    numbers = values(rows, key)
    return [n - numbers[0] for n in numbers]


def delta(rows, key):
    return cumulative(rows, key)[-1]


def save_figure(fig, filename):
    fig.tight_layout()
    fig.savefig(
        FIGURES / filename,
        dpi=200,
        bbox_inches="tight"
    )
    plt.close(fig)
    print(f"{filename}: GENERATED")


baseline = read_csv(
    ORIGINAL / "baseline-20261203T032435Z.csv"
)

original = read_csv(
    ORIGINAL / "recovery-20261203T032829Z.csv"
)

improved = read_csv(
    MEASUREMENTS / "recovery-20261203T034443Z.csv"
)

errors = read_json(
    IMPROVED / "publication-errors.json"
)

reconciliation = read_json(
    IMPROVED / "reconciliation-results.json"
)

print("===== CA4 QUANTITATIVE REPORT GENERATION =====")

print("===== CALCULATING BASELINE METRICS =====")

duration = float(baseline[-1]["elapsed_seconds"])
published = delta(baseline, "published_total")

successful = sum(
    int(row["rest_healthy"]) for row in baseline
)

latencies = [
    float(row["rest_latency_ms"])
    for row in baseline
    if row["rest_healthy"] == "1"
]

b = {
    "duration_seconds": round(duration, 3),
    "published_events": int(published),
    "throughput_events_per_second": round(
        published / duration, 3
    ),
    "producer_errors": int(
        delta(baseline, "producer_errors_total")
    ),
    "health_checks": len(baseline),
    "successful_health_checks": successful,
    "sampled_availability_percent": (
        successful / len(baseline) * 100
    ),
    "mean_rest_latency_ms": round(
        statistics.mean(latencies), 2
    ),
    "maximum_rest_latency_ms": round(
        max(latencies), 2
    )
}

print(json.dumps(b, indent=2))


def recovery_summary(rows):
    failed = next(
        float(row["elapsed_seconds"])
        for row in rows
        if row["rest_healthy"] == "0"
    )

    recovered = next(
        float(row["elapsed_seconds"])
        for row in rows
        if row["phase"] == "recovery"
        and row["rest_healthy"] == "1"
    )

    return {
        "samples": len(rows),
        "duration_seconds": float(
            rows[-1]["elapsed_seconds"]
        ),
        "sampled_rest_outage_seconds": round(
            recovered - failed, 3
        ),
        "published_events": int(
            delta(rows, "published_total")
        ),
        "producer_errors": int(
            delta(rows, "producer_errors_total")
        )
    }


o = recovery_summary(original)
i = recovery_summary(improved)

# Original terminal measurements, Screenshot 33.
o.update({
    "controlled_hold_seconds": 30.02,
    "reported_rest_outage_seconds": 32.92,
    "rest_recovery_seconds": 2.91,
    "publication_recovery_seconds": 25.78,
    "timing_source": "Original terminal summary, Screenshot 33"
})

recovery_output = (
    IMPROVED / "recovery-output.txt"
).read_text()


def extract_seconds(label):
    match = re.search(
        re.escape(label) + r":\s*([\d.]+) seconds",
        recovery_output
    )

    if not match:
        raise ValueError(
            f"Missing recovery measurement: {label}"
        )

    return float(match.group(1))


i.update({
    "controlled_hold_seconds": extract_seconds(
        "Actual controlled hold"
    ),
    "reported_rest_outage_seconds": extract_seconds(
        "Observed REST outage interval"
    ),
    "rest_recovery_seconds": extract_seconds(
        "REST recovery after restoration initiated"
    ),
    "publication_recovery_seconds": extract_seconds(
        "Publication recovery after restoration initiated"
    ),
    "timing_source": "Archived improved recovery-output.txt"
})

traceable = sum(
    bool(record.get("event_id"))
    for record in errors
)

persisted = sum(
    record["document_count"] == 1
    for record in reconciliation
)

missing = sum(
    record["document_count"] == 0
    for record in reconciliation
)

duplicates = sum(
    record["document_count"] > 1
    for record in reconciliation
)

assert errors and reconciliation

traceability = traceable / len(errors) * 100
persistence = persisted / len(reconciliation) * 100

summary = {
    "baseline": b,
    "original_recovery": o,
    "improved_recovery": i,
    "observability": {
        "original_error_traceability_percent": 0,
        "original_traceability_source": "Screenshot 36",
        "improved_error_traceability_percent": traceability,
        "improved_error_records": len(errors),
        "errors_with_event_ids": traceable
    },
    "event_reconciliation": {
        "investigated_events": len(reconciliation),
        "persisted_once": persisted,
        "not_found": missing,
        "events_with_duplicates": duplicates,
        "single_record_persistence_percent": persistence
    }
}

print("===== GENERATING QUANTITATIVE GRAPHS =====")

# Figure 1: Baseline publications.

fig, ax = plt.subplots()

ax.plot(
    values(baseline, "elapsed_seconds"),
    cumulative(baseline, "published_total"),
    marker="o",
    markersize=3
)

ax.set(
    title="Baseline Event Publication",
    xlabel="Elapsed time (seconds)",
    ylabel="Cumulative new publications"
)

save_figure(fig, "baseline-throughput.png")

# Figure 2: Baseline latency.

fig, ax = plt.subplots()

ax.plot(
    values(baseline, "elapsed_seconds"),
    values(baseline, "rest_latency_ms"),
    marker="o",
    markersize=3,
    label="Measured latency"
)

ax.axhline(
    b["mean_rest_latency_ms"],
    linestyle="--",
    label="Mean latency"
)

ax.set(
    title="Baseline Cross-Site REST Latency",
    xlabel="Elapsed time (seconds)",
    ylabel="Response latency (ms)"
)

ax.legend()

save_figure(fig, "baseline-rest-latency.png")

experiments = [
    ("Original experiment", original),
    ("Improved experiment", improved)
]

# Figure 3: Publication recovery.

fig, ax = plt.subplots()

for label, rows in experiments:
    ax.plot(
        values(rows, "elapsed_seconds"),
        cumulative(rows, "published_total"),
        marker="o",
        markersize=3,
        label=label
    )

ax.set(
    title="Event Publication During Controlled Failure",
    xlabel="Elapsed time (seconds)",
    ylabel="Cumulative new publications"
)

ax.legend()

save_figure(fig, "recovery-publications.png")

# Figure 4: Sampled REST availability.

fig, ax = plt.subplots()

for label, rows in experiments:
    ax.step(
        values(rows, "elapsed_seconds"),
        values(rows, "rest_healthy"),
        where="post",
        label=label
    )

ax.set(
    title="Sampled REST Availability During Recovery",
    xlabel="Elapsed time (seconds)",
    ylabel="Health-check status",
    yticks=[0, 1],
    yticklabels=["Unavailable", "Available"],
    ylim=(-0.15, 1.15)
)

ax.legend()

save_figure(fig, "recovery-availability.png")

# Figure 5: Publishing errors.

fig, ax = plt.subplots()

for label, rows in experiments:
    ax.step(
        values(rows, "elapsed_seconds"),
        cumulative(rows, "producer_errors_total"),
        where="post",
        label=label
    )

ax.set(
    title="Producer Errors During Failure and Recovery",
    xlabel="Elapsed time (seconds)",
    ylabel="Cumulative new errors"
)

ax.legend()

save_figure(fig, "recovery-errors.png")

# Figure 6: Recovery comparison.

fig, ax = plt.subplots()

labels = [
    "Controlled hold",
    "REST downtime",
    "REST recovery",
    "Publication recovery"
]

keys = [
    "controlled_hold_seconds",
    "reported_rest_outage_seconds",
    "rest_recovery_seconds",
    "publication_recovery_seconds"
]

positions = list(range(len(labels)))
width = 0.36

bars1 = ax.bar(
    [x - width / 2 for x in positions],
    [o[key] for key in keys],
    width,
    label="Original experiment"
)

bars2 = ax.bar(
    [x + width / 2 for x in positions],
    [i[key] for key in keys],
    width,
    label="Improved experiment"
)

ax.bar_label(bars1, fmt="%.2f", padding=3)
ax.bar_label(bars2, fmt="%.2f", padding=3)

ax.set(
    title="Controlled Failure Recovery Comparison",
    ylabel="Time (seconds)",
    xticks=positions,
    xticklabels=labels,
    ylim=(0, 40)
)

ax.legend()

save_figure(fig, "recovery-comparison.png")

# Figure 7: Error traceability.

fig, ax = plt.subplots()

bars = ax.bar(
    ["Original producer", "Improved producer"],
    [0, traceability]
)

ax.bar_label(bars, fmt="%.0f%%", padding=4)

ax.set(
    title="Publication Error Traceability",
    ylabel="Errors containing event IDs (%)",
    ylim=(0, 115)
)

save_figure(fig, "error-traceability.png")

print("===== GENERATING MACHINE-READABLE SUMMARY =====")

(REPORTS / "resilience-summary.json").write_text(
    json.dumps(summary, indent=2) + "\n"
)

print("resilience-summary.json: GENERATED")

print("===== GENERATING ENGINEERING REPORT =====")

report = f"""# CA4 Quantitative Resilience Evaluation

## 1. Objective

Evaluate cross-site threat monitoring performance during
normal operation and controlled network interruption,
including recovery and event persistence.

## 2. Experimental methodology

The edge producer ran in local Docker. Kafka, MongoDB
and the processor ran on an AWS EC2 instance.

Cross-site communication used SSH forwarding and Kafka TLS.

A 60-second baseline was followed by two separate
controlled SSH tunnel interruption experiments.

The configured outage duration was 30 seconds,
sampling interval was 2 seconds, and recovery timeout
was 120 seconds.

Cloud services remained running. Tunnel restoration
was initiated by the experiment script.

## 3. Baseline performance

| Metric | Measured result |
|---|---:|
| Duration | {b['duration_seconds']:.2f} s |
| Published events | {b['published_events']} |
| Publication throughput | {b['throughput_events_per_second']:.3f} events/s |
| Producer errors | {b['producer_errors']} |
| Successful health checks | {b['successful_health_checks']}/{b['health_checks']} |
| Sampled REST availability | {b['sampled_availability_percent']:.2f}% |
| Mean REST latency | {b['mean_rest_latency_ms']:.2f} ms |
| Maximum REST latency | {b['maximum_rest_latency_ms']:.2f} ms |

![Baseline publications](figures/baseline-throughput.png)

![Baseline latency](figures/baseline-rest-latency.png)

## 4. Controlled failure and recovery

| Metric | Original | Improved |
|---|---:|---:|
| Controlled hold | {o['controlled_hold_seconds']:.2f} s | {i['controlled_hold_seconds']:.2f} s |
| Observed REST outage | {o['reported_rest_outage_seconds']:.2f} s | {i['reported_rest_outage_seconds']:.2f} s |
| REST recovery | {o['rest_recovery_seconds']:.2f} s | {i['rest_recovery_seconds']:.2f} s |
| Publication recovery | {o['publication_recovery_seconds']:.2f} s | {i['publication_recovery_seconds']:.2f} s |
| Producer errors | {o['producer_errors']} | {i['producer_errors']} |

Both experiments recovered within the configured timeout.
REST connectivity recovered before publication resumed.
No producer restart was observed during either drill.

![Publication recovery](figures/recovery-publications.png)

![Sampled availability](figures/recovery-availability.png)

![Producer errors](figures/recovery-errors.png)

![Recovery comparison](figures/recovery-comparison.png)

## 5. Original experiment investigation

Five Kafka acknowledgment timeouts occurred.
The original producer error logs lacked event identifiers.

A later consumer group inspection showed zero lag
across all three partitions.

MongoDB inspection found 1537 documents, 1537 unique
event IDs and zero duplicate documents.

The database count exceeded the later producer success
counter by five. This numerical correspondence did not
prove that the five timed-out events had been delivered.

Supporting evidence: Screenshots 34, 35 and 36.

## 6. Engineering improvement

The producer exception handler was modified to include
the affected event ID in structured error logs.

Original evidence was archived and checksummed before
the producer was rebuilt.

The repeat experiment recorded {len(errors)} publication
errors. All {traceable} contained event identifiers.

Observed error traceability increased from 0% to
{traceability:.0f}% in the tested error samples.

![Error traceability](figures/error-traceability.png)

## 7. Individual event reconciliation

| Metric | Result |
|---|---:|
| Investigated timed-out events | {len(reconciliation)} |
| Events with one MongoDB record | {persisted} |
| Events not found | {missing} |
| Events with duplicate records | {duplicates} |
| Single-record persistence rate | {persistence:.2f}% |

All four investigated events from the improved experiment
were found in MongoDB despite acknowledgment timeouts.

This demonstrates that an acknowledgment timeout does
not necessarily imply event loss.

## 8. Limitations

- The experiments simulated SSH tunnel interruption,
  not complete EC2, Kafka or MongoDB failure.
- Tunnel restoration was script-initiated, not autonomous.
- Availability and recovery times are sampled observations.
- Publication throughput is not database write throughput.
- The original five timed-out events remain individually
  unconfirmed because their error logs lacked event IDs.
- Four reconciled events do not establish system-wide
  zero data loss or exactly-once delivery guarantees.
- Two experiments cannot establish statistically
  significant performance improvement.
- Recovery timing differences cannot be attributed
  to the logging change alone.
- The deployment uses a single cloud instance and broker.

## 9. Evidence provenance and reproduction

Plots are generated from archived CSV measurements.
Event reconciliation is calculated from saved JSON evidence.

Original restoration timings are transcribed from
Screenshot 33. The original database snapshot and
traceability findings are supported by Screenshots 35 and 36.

Improved restoration timings are extracted from the
archived recovery-output.txt file.

CSV-derived sampled outage intervals are retained
separately in resilience-summary.json.

Baseline publication calculations use the first CSV
sample as the counter reference.

To audit and regenerate the report, run the following
commands from the repository root:

    bash CA4/scripts/audit-resilience-evidence.sh
    python3 CA4/scripts/generate-resilience-report.py

Supporting evidence is stored under
CA4/evidence/measurements/.

## 10. Conclusion

Both controlled experiments demonstrated recovery of
cross-site connectivity and event publication.

The structured logging improvement enabled individual
reconciliation of timed-out events, providing stronger
evidence of delivery outcomes without claiming
unsupported system-wide guarantees.
"""

(REPORTS / "resilience-report.md").write_text(report)

print("resilience-report.md: GENERATED")
print("===== QUANTITATIVE REPORT GENERATION COMPLETE =====")
