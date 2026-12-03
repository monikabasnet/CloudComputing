# CA4 Quantitative Resilience Evaluation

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
| Duration | 60.06 s |
| Published events | 57 |
| Publication throughput | 0.949 events/s |
| Producer errors | 0 |
| Successful health checks | 30/30 |
| Sampled REST availability | 100.00% |
| Mean REST latency | 83.67 ms |
| Maximum REST latency | 138.39 ms |

![Baseline publications](figures/baseline-throughput.png)

![Baseline latency](figures/baseline-rest-latency.png)

## 4. Controlled failure and recovery

| Metric | Original | Improved |
|---|---:|---:|
| Controlled hold | 30.02 s | 30.02 s |
| Observed REST outage | 32.92 s | 32.81 s |
| REST recovery | 2.91 s | 2.79 s |
| Publication recovery | 25.78 s | 21.44 s |
| Producer errors | 5 | 4 |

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

The repeat experiment recorded 4 publication
errors. All 4 contained event identifiers.

Observed error traceability increased from 0% to
100% in the tested error samples.

![Error traceability](figures/error-traceability.png)

## 7. Individual event reconciliation

| Metric | Result |
|---|---:|
| Investigated timed-out events | 4 |
| Events with one MongoDB record | 4 |
| Events not found | 0 |
| Events with duplicate records | 0 |
| Single-record persistence rate | 100.00% |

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
