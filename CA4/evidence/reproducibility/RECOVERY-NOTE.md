# Reproducibility Evidence Recovery Note

## Evidence Status

The original reproducibility evidence archive was
successfully generated and validated on December 3,
2026 (UTC).

The final reproducibility audit reported successful
SHA-256 verification of 24 archived files.

During final documentation validation, the original
reproducibility directory was found to be missing.

Repository searches, Spotlight searches, Trash inspection
and Git history checks did not recover the original files.

The exact cause of the missing directory was not established.

## Reconstructed Evidence

The reconstructed summary in this directory is based on
previously recorded terminal outputs from the actual
shutdown, redeployment and persistence experiments.

It is not a byte-for-byte recovery of the original archive.

The original SHA-256 manifest is unavailable.

Any newly generated checksum applies only to the
reconstructed evidence, not the original archive.

## Recorded Experimental Results

| Measurement | Recorded result |
|---|---:|
| Controlled shutdown duration | 80 seconds |
| Automated redeployment duration | 67 seconds |
| Combined command execution duration | 147 seconds |
| Shutdown stages completed | 6/6 |
| Deployment stages completed | 9/9 |
| Pre-shutdown consumer lag | 0 |
| Kafka partition offset continuity | 3/3 |
| Persistent volumes retained | 2/2 |
| Historical record fields preserved | 8/8 |
| Matching historical documents | 1 |
| Duplicate matching documents | 0 |
| Final measured consumer lag | 0 |
| Final publication observation duration | 15.15 seconds |
| New successful publications | 15 |
| New publication errors | 0 |
| Final publication throughput | 0.990 events/sec |

## Supporting Screenshots

The screenshot collection is located in:

../screenshots/

Relevant numbered milestones are:

- 52: Pre-shutdown evidence snapshot.
- 53: Controlled application shutdown.
- 54: Automated nine-stage redeployment.
- 55: Historical event persistence verification.
- 56: Final reproducibility audit.

These screenshots should be inspected to confirm their
contents and correspondence with the recorded results.

## Limitations

- The original machine-readable archive is unavailable.
- Reconstructed evidence cannot replace original raw logs.
- The original checksum verification cannot currently
  be repeated.
- The experiment was conducted on existing infrastructure.
- Producer and processor exited with code 137.
- System-wide zero data loss was not established.
- Exactly-once delivery was not established.
- Combined execution duration excludes manual verification.

The original experiments were not repeated during this
documentation recovery process.
