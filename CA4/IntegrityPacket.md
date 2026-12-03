

## Reproducibility Evidence Recovery Disclosure

The original reproducibility archive was unavailable
during final submission preparation.

The original audit previously reported 24/24 successful
checksum verifications. Those original files and their
checksum manifests could not be recovered.

The current reproducibility summary was reconstructed
from previously recorded experimental terminal outputs.

See the [Recovery Note](evidence/reproducibility/RECOVERY-NOTE.md)
and [Reconstructed Summary](evidence/reproducibility/reproducibility-summary.json).

The new checksum manifest verifies only the reconstructed
files. It does not verify the missing original archive.

The original experimental results are retained as
historically recorded observations.

# CA4 — Engineering Integrity Packet

## 1. Project Identification

**Project:** Secure Edge-to-Cloud Threat Monitoring

**Assessment:** CA4 — Cloud Computing

**Deployment environments:**
- Local edge environment using macOS and Docker Desktop.
- AWS cloud environment using EC2 and Docker Compose.

**Infrastructure automation:** Terraform

**Application components:** Python, Apache Kafka, MongoDB and Flask REST API.

## 2. Purpose of the Integrity Packet

This Integrity Packet documents the implementation evidence, experimental methodology, validation results, engineering decisions, reproducibility procedures and limitations of the CA4 project.

The packet provides traceability between the implemented system, recorded experimental observations and supporting repository artifacts.

The evidence includes:

- Infrastructure configuration.
- Application source code.
- Deployment automation.
- Security validation results.
- Terminal screenshots.
- Structured application logs.
- Quantitative CSV measurements.
- Event reconciliation results.
- Reproducibility evidence.
- SHA-256 integrity manifests.
- Architecture documentation.
- Operational procedures.

The reported experimental results are limited to the tested deployment and recorded observation windows.

## 3. Project Implementation Summary

The project implements a distributed authentication-event monitoring pipeline across local edge and AWS cloud environments.

The edge producer generates synthetic authentication events and assigns unique event identifiers.

Events are transmitted securely to Apache Kafka through an SSH tunnel using TLS.

The cloud processor consumes events, evaluates authentication activity, assigns threat classifications and persists processed records in MongoDB.

The processor exposes REST endpoints for health monitoring, recent events, alerts and application metrics.

The deployment demonstrates secure distributed communication, persistent storage, infrastructure automation, observability and controlled failure recovery.

## 4. Architecture Evidence

| Artifact | Purpose |
|---|---|
| [README.md](README.md) | Complete project documentation |
| [RUNBOOK.md](RUNBOOK.md) | Operational procedures |
| [Architecture documentation](docs/architecture.md) | System architecture and event flow |
| [System architecture source](docs/system-architecture.mmd) | Editable architecture diagram |
| [Event processing source](docs/event-processing-flow.mmd) | Editable event-flow diagram |
| [Terraform configuration](infra/) | AWS infrastructure definition |
| [Cloud deployment](sites/cloud/) | Cloud container configuration |
| [Edge deployment](sites/edge/) | Edge container configuration |
| [Application source](apps/) | Producer and processor implementation |
| [Automation scripts](scripts/) | Deployment and validation procedures |

The architecture separates edge event generation from cloud event processing and persistent storage.

The deployment uses a single AWS EC2 instance and a single Kafka broker.

## 5. Implementation Evidence Mapping

| Implementation area | Supporting artifact | Recorded outcome |
|---|---|---|
| AWS infrastructure | infra/ | Infrastructure provisioned |
| Container deployment | sites/ | Edge and cloud services deployed |
| Event generation | apps/producer/ | Synthetic events published |
| Kafka event streaming | sites/cloud/compose.yaml | Three-partition topic operational |
| Threat processing | apps/processor/ | Events processed and classified |
| MongoDB persistence | Cloud deployment and verification scripts | Processed records stored |
| REST API | apps/processor/processor.py | Health, events, alerts and metrics accessible |
| Cross-site communication | scripts/start-tunnel.sh | Secure forwarding operational |
| TLS preparation | Security generation scripts | Secure transport configured |
| Deployment automation | scripts/deploy-all.sh | Nine-stage execution validated |
| Shutdown automation | scripts/stop-all.sh | Six-stage execution validated |
| Quantitative evaluation | reports/ | Measurements and figures generated |
| Reproducibility | evidence/reproducibility/ | Shutdown and redeployment validated |

## 6. Security Implementation Evidence

The following security controls were implemented and examined during the project:

- Restricted AWS network access.
- SSH key-based authentication.
- SSH host-key verification.
- Loopback-bound forwarding ports.
- Kafka TLS transport.
- MongoDB TLS transport.
- Authenticated MongoDB access.
- Restricted application database permissions.
- Non-root application execution.
- Restricted security-material permissions.
- Explicit cloud file-transfer allowlisting.
- Protected temporary synchronization directories.
- Existing security-material consistency validation.
- Exclusion of CA private keys from runtime deployment.
- Exclusion of Terraform state from cloud synchronization.

### 6.1 Security Validation Scripts

| Script | Validation area |
|---|---|
| verify-aws-security.sh | AWS network security configuration |
| verify-docker-isolation.sh | Container and network isolation |
| verify-mongodb-security.sh | MongoDB access controls |
| verify-public-isolation.sh | Public service exposure |
| verify-tls-security.sh | TLS configuration and connectivity |

These scripts are located in the scripts directory.

The centralized security validation command is:

```bash
make -C CA4 security
```

Security conclusions are restricted to the controls and conditions examined during the recorded tests.

The implementation is not claimed to provide comprehensive production security assurance.

## 7. End-to-End Event Correlation

The end-to-end verification procedure correlates a selected authentication event across:

1. Producer publication acknowledgment.
2. Kafka partition and offset.
3. Cloud processor application log.
4. Direct MongoDB record lookup.
5. Cross-site REST response.

The recorded verification results were:

| Validation | Result |
|---|---|
| Producer acknowledgment | PASS |
| Processor event correlation | PASS |
| MongoDB persistence | PASS |
| Cross-site REST retrieval | PASS |
| End-to-end validation | PASS |

The verification command is:

```bash
make -C CA4 verify
```

Successful event correlation demonstrates the observed delivery and persistence of the selected event.

It does not independently establish successful delivery of every generated event.

## 8. Quantitative Experimental Methodology

The quantitative evaluation examined application behavior during normal operation and controlled cross-site connectivity interruption.

The evaluation included:

- Baseline publication throughput.
- REST health availability.
- REST response latency.
- Controlled SSH tunnel interruption.
- Publication acknowledgment errors.
- REST recovery.
- Publication recovery.
- Consumer lag.
- MongoDB persistence.
- Individual timed-out event reconciliation.

Two controlled failure experiments were conducted.

The original experiment was preserved before modifying the producer error logging implementation.

The improved experiment examined whether event identifiers could support individual delivery-outcome investigation.

The experiments simulated SSH tunnel interruption rather than complete AWS infrastructure failure.

## 9. Baseline Performance Evidence

| Measurement | Observed result |
|---|---:|
| Baseline samples | 30 |
| Successful REST health checks | 30 |
| Sampled REST availability | 100% |
| Successful publications | 57 |
| Publication throughput | 0.949 events/sec |

Supporting evidence:

- [Original baseline CSV](evidence/measurements/original-experiment/baseline-20261203T032435Z.csv)
- [Baseline throughput figure](reports/figures/baseline-throughput.png)
- [Baseline REST latency figure](reports/figures/baseline-rest-latency.png)
- [Quantitative report](reports/resilience-report.md)

The sampled availability result applies only to the recorded baseline observation window.

It is not a long-term service availability guarantee.

## 10. Original Controlled Failure Experiment

The original experiment introduced a controlled SSH tunnel interruption and measured application recovery.

The producer reported five publication acknowledgment timeout errors.

The original error records did not contain event identifiers.

Consequently, the individual delivery outcomes of these five timed-out events could not be independently established from the original error logs.

### 10.1 Original Persistence Investigation

The post-recovery MongoDB snapshot reported:

| Measurement | Result |
|---|---:|
| MongoDB documents | 1537 |
| Unique event IDs | 1537 |
| Duplicate event documents | 0 |
| Missing event IDs | 0 |
| Earlier producer counter | 1531 |
| Later producer counter | 1532 |

The observed database count exceeded the producer acknowledgment counter range.

The difference required further investigation.

The producer acknowledgment counter was not treated as a complete representation of all persisted events.

No unsupported conclusion of event loss or duplication was made from the counter difference alone.

### 10.2 Original Evidence Preservation

Before modifying the producer, the following artifacts were archived:

- Original producer source code.
- Original producer logs.
- Original producer metrics.
- Container runtime state.
- Baseline measurement CSV.
- Original recovery measurement CSV.
- Evidence collection timestamp.

The original evidence directory is:

[evidence/measurements/original-experiment/](evidence/measurements/original-experiment/)

All seven archived evidence files passed SHA-256 verification.

## 11. Engineering Improvement

### 11.1 Identified Limitation

The original producer logged publishing errors without recording the associated event identifier.

This prevented direct correlation between acknowledgment timeout errors and stored MongoDB records.

### 11.2 Implemented Modification

The producer error logging implementation was modified to include the event identifier:

```python
event_id=event["event_id"]
```

The modification improved observability without intentionally changing the event-generation or threat-processing logic.

The original producer source and experimental evidence were preserved before the modification.

Python syntax validation passed after the modification.

The improved producer was deployed and end-to-end event correlation was successfully verified.

### 11.3 Improved Failure Experiment

| Measurement | Observed result |
|---|---:|
| Actual controlled failure hold | 30.02 seconds |
| Observed REST outage interval | 32.81 seconds |
| REST recovery after restoration initiation | 2.79 seconds |
| Publication recovery after restoration initiation | 21.44 seconds |
| Publication timeout errors | 4 |
| Error records containing valid event IDs | 4 |
| Unique failed event IDs | 4 |

The improved experiment established that all recorded publication errors contained event identifiers suitable for individual reconciliation.

The difference in recovery timing between the experiments cannot be attributed solely to the logging modification.

## 12. Individual Event Reconciliation

The four event identifiers recorded during the improved failure experiment were independently queried in MongoDB.

| Measurement | Result |
|---|---:|
| Timed-out events investigated | 4 |
| Events with exactly one matching document | 4 |
| Events not found | 0 |
| Events with duplicate matching documents | 0 |
| Single-record persistence rate | 100% |

All four investigated timed-out events were found in MongoDB exactly once.

This demonstrates that a producer acknowledgment timeout did not necessarily represent event loss in the investigated sample.

The result does not establish system-wide exactly-once delivery or zero data loss.

The five original timeout events remain individually unconfirmed.

### Supporting Evidence

- [Publication error records](evidence/measurements/improved-experiment-20261203T034442Z/publication-errors.json)
- [Failed event identifiers](evidence/measurements/improved-experiment-20261203T034442Z/failed-event-ids.json)
- [Reconciliation results](evidence/measurements/improved-experiment-20261203T034442Z/reconciliation-results.json)
- [Improved recovery measurements](evidence/measurements/recovery-20261203T034443Z.csv)
- [Error traceability figure](reports/figures/error-traceability.png)

## 13. Quantitative Report Evidence

The quantitative resilience report contains ten sections and seven generated figures.

| Figure | Evidence |
|---|---|
| Baseline publication throughput | [View figure](reports/figures/baseline-throughput.png) |
| Baseline REST latency | [View figure](reports/figures/baseline-rest-latency.png) |
| Recovery publication progression | [View figure](reports/figures/recovery-publications.png) |
| Recovery REST availability | [View figure](reports/figures/recovery-availability.png) |
| Recovery publication errors | [View figure](reports/figures/recovery-errors.png) |
| Recovery timing comparison | [View figure](reports/figures/recovery-comparison.png) |
| Publication error traceability | [View figure](reports/figures/error-traceability.png) |

The report is available at:

[CA4 Quantitative Resilience Evaluation](reports/resilience-report.md)

The machine-readable quantitative summary is available at:

[Quantitative Summary](reports/resilience-summary.json)

The report generator is:

[scripts/generate-resilience-report.py](scripts/generate-resilience-report.py)

Automated validation confirmed that all seven PNG files were readable and that all seven Markdown image references resolved to existing files.

## 14. Deployment Automation Evidence

The project includes centralized automation for deployment, monitoring, security validation, evidence auditing, report generation and application shutdown.

The final automation audit reported:

| Validation | Result |
|---|---:|
| Shell scripts syntax-validated | 36/36 |
| Python source files syntax-validated | 3/3 |
| Makefile targets | 18 |
| Deployment dry-run stages | 9 |
| Shutdown dry-run stages | 6 |
| Deployment dry-run execution count | 0 |
| Shutdown dry-run execution count | 0 |
| Quantitative evidence audit | PASS |

Deployment and shutdown commands use safe dry-run defaults.

Actual execution requires explicitly selecting the execution target.

### 14.1 Permanent Deployment Improvements

The deployment automation was improved to address observed operational issues:

- MongoDB authenticated readiness retries.
- Kafka TLS readiness retries.
- Automated database user initialization.
- Automated Kafka topic initialization.
- Removal of fixed startup waiting.
- Corrected SSH standard-input handling.
- Secure Kafka password environment handling.
- Structured REST health-response validation.
- Protected staged cloud synchronization.
- Existing TLS ownership and permission preservation.

Recovery-only scripts were excluded from ordinary deployment orchestration.

## 15. Secure Synchronization Reproducibility

The initial synchronization mechanism encountered an ownership conflict involving restricted MongoDB TLS files.

The synchronization process was modified to use a protected temporary staging directory and privileged file comparison.

Existing security-material differences cause synchronization to abort rather than silently replace credentials.

Two consecutive synchronization executions were performed.

| Measurement | Run 1 | Run 2 |
|---|---:|---:|
| Verified synchronized files | 14 | 14 |
| Unchanged files | 14 | 14 |
| Updated files | 0 | 0 |
| Created files | 0 | 0 |
| Temporary staging cleanup | PASS | PASS |
| Security-material preservation | PASS | PASS |
| Cloud container runtime preservation | PASS | PASS |

Existing security-material checksums, TLS ownership, permissions and cloud container runtime identity remained unchanged.

This establishes repeatability for the tested existing deployment.

It does not establish transactional multi-file synchronization or automatic rollback.

## 16. Controlled Application Shutdown

A controlled shutdown experiment was executed using the centralized shutdown automation.

The shutdown sequence included:

1. Stop the edge producer.
2. Verify Kafka consumer drain.
3. Stop the SSH tunnel.
4. Stop the cloud processor.
5. Stop Kafka.
6. Stop MongoDB.

### 16.1 Shutdown Results

| Measurement | Result |
|---|---:|
| Shutdown execution duration | 80 seconds |
| Successful shutdown stages | 6/6 |
| Consumer lag before cloud shutdown | 0 |
| Persistent volumes retained | 2/2 |
| Terraform destruction | Not executed |
| EC2 instance shutdown | Not executed |

### 16.2 Consumer Drain Evidence

| Partition | Committed offset | Log-end offset | Lag |
|---|---:|---:|---:|
| 0 | 1624 | 1624 | 0 |
| 1 | 1574 | 1574 | 0 |
| 2 | 1675 | 1675 | 0 |
| Total | 4873 | 4873 | 0 |

The consumer had caught up across all three partitions at the pre-shutdown measurement time.

### 16.3 Container Termination Evidence

| Container | Exit code | OOMKilled |
|---|---:|---|
| Edge producer | 137 | false |
| Cloud processor | 137 | false |
| Kafka | 143 | false |
| MongoDB | 0 | false |

All application containers stopped successfully.

However, graceful termination was not established for every container.

The producer and processor exited with code 137, indicating termination associated with SIGKILL.

Both reported OOMKilled as false.

The exact termination cause was not independently established.

### Supporting Evidence

- Shutdown execution log (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Shutdown duration (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Stopped cloud container states (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Stopped edge container state (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

## 17. Automated Redeployment Experiment

The application was redeployed using the complete nine-stage deployment orchestrator.

The experiment reused existing AWS infrastructure and security material.

| Measurement | Result |
|---|---:|
| Redeployment duration | 67 seconds |
| Successful deployment stages | 9/9 |
| Cloud data service readiness | PASS |
| Cloud processor deployment | PASS |
| Secure SSH tunnel | PASS |
| Cross-site REST health | PASS |
| Edge producer deployment | PASS |
| End-to-end event verification | PASS |

The combined shutdown and redeployment command execution duration was 147 seconds.

This excludes the manual verification interval and is not a measurement of total service outage duration.

### Supporting Evidence

- Redeployment execution log (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Redeployment duration (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- [Reconstructed Reproducibility Summary](evidence/reproducibility/reproducibility-summary.json)

## 18. Kafka Offset Continuity

Kafka partition offsets were compared before shutdown and after redeployment.

| Partition | Pre-shutdown log-end offset | First new publication offset |
|---|---:|---:|
| 0 | 1624 | 1624 |
| 1 | 1574 | 1574 |
| 2 | 1675 | 1675 |

New publications resumed from the previous log-end offsets across all three partitions.

The observed result demonstrates offset continuity following redeployment.

It does not independently prove retention of every historical Kafka message.

## 19. Persistent Volume Retention

The following persistent Docker volumes were retained:

- ca4-threat-monitor_kafka-data
- ca4-threat-monitor_mongodb-data

The volume inventories were compared at three stages:

1. Before application shutdown.
2. After application shutdown.
3. After automated redeployment.

All three inventories were identical.

Supporting evidence:

- Pre-shutdown volumes (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Post-shutdown volumes (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Post-redeployment volumes (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

Volume inventory equality was supplemented with direct historical MongoDB record comparison.

## 20. Historical Record Persistence

A historical authentication event was selected and independently verified before application shutdown.

After redeployment, the same event was queried directly from MongoDB using authenticated TLS communication.

The complete record was compared against the preserved pre-shutdown evidence.

| Field | Comparison result |
|---|---|
| MongoDB document identifier | Identical |
| Event identifier | Identical |
| Username | Identical |
| Source IP | Identical |
| Authentication success value | Identical |
| Timestamp | Identical |
| Failed-attempt count | Identical |
| Threat classification | Identical |

| Measurement | Result |
|---|---:|
| Matching MongoDB documents | 1 |
| Duplicate matching documents | 0 |
| Identical record fields | 8/8 |
| Complete record equality | PASS |

The selected historical record was preserved unchanged across application shutdown and redeployment.

The historical record was queried directly because the REST events endpoint returns only the latest 100 records.

Supporting evidence:

- Pre-shutdown event (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Persistence test event ID (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Post-redeployment event (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Persistence validation summary (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

The result applies to the independently compared historical record and does not establish complete database equality.

## 21. Final Live System Validation

Following automated redeployment, the system was subjected to final live health and publication-progress validation.

| Measurement | Result |
|---|---:|
| Observation duration | 15.15 seconds |
| Initial publication counter | 253 |
| Final publication counter | 268 |
| New successful publications | 15 |
| New publishing errors | 0 |
| Observed publication throughput | 0.990 events/sec |
| End-to-end event verification | PASS |

The final consumer group state was Stable.

### Final Kafka Consumer Lag

| Partition | Committed offset | Log-end offset | Lag |
|---|---:|---:|---:|
| 0 | 1706 | 1706 | 0 |
| 1 | 1673 | 1673 | 0 |
| 2 | 1775 | 1775 | 0 |
| Total | 5154 | 5154 | 0 |

### Final Resource Utilization Snapshot

| Component | Memory usage | Configured limit | Utilization |
|---|---:|---:|---:|
| Kafka | 458.7 MiB | 1.25 GiB | 35.83% |
| MongoDB | 87.7 MiB | 1 GiB | 8.56% |
| Cloud processor | 37.41 MiB | 256 MiB | 14.61% |
| Edge producer | 20.89 MiB | 256 MiB | 8.16% |

These measurements describe the recorded observation time rather than maximum system capacity.

Supporting evidence:

- Final system health (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))
- Final consumer lag (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

## 22. Screenshot Evidence

The screenshot collection is organized in:

[evidence/screenshots/](evidence/screenshots/)

The local inventory identified 65 PNG files, including numbered screenshots and letter-suffixed supporting captures.

Original filenames are retained to preserve the implementation sequence.

The screenshot collection covers implementation and validation activities, including:

- Infrastructure provisioning.
- Cloud and edge deployment.
- Kafka configuration.
- MongoDB configuration.
- Secure cross-site connectivity.
- Application health.
- Security testing.
- Quantitative resilience testing.
- Event reconciliation.
- Deployment automation.
- Controlled shutdown.
- Automated redeployment.
- Historical persistence verification.
- Final reproducibility auditing.

### Selected Final Milestone Screenshots

| Screenshot | Evidence purpose |
|---|---|
| 50-safe-shutdown-automation-validation.png | Safe shutdown dry-run and health validation |
| 51-final-deployment-automation-audit.png | Consolidated deployment automation audit |
| 52-pre-shutdown-persistence-snapshot.png | Pre-shutdown baseline preservation |
| 53-controlled-application-shutdown.png | Actual six-stage shutdown |
| 54-automated-nine-stage-redeployment.png | Actual nine-stage redeployment |
| 55-historical-event-persistence-validation.png | Exact historical record comparison |
| 56-final-reproducibility-audit.png | Consolidated reproducibility validation |

These filenames identify the intended milestone captures. Their presence and readability must be confirmed during the final submission audit.

Screenshot evidence supplements the machine-readable logs and measurement artifacts.

## 23. Evidence Integrity Verification

SHA-256 integrity manifests were generated to detect changes to archived experimental evidence.

### 23.1 Original Experiment Manifest

Manifest:

[evidence/measurements/original-experiment/SHA256SUMS.txt](evidence/measurements/original-experiment/SHA256SUMS.txt)

Verification command:

```bash
(
  cd CA4/evidence/measurements/original-experiment
  shasum -a 256 -c SHA256SUMS.txt
)
```

Recorded result: 7/7 evidence files verified.

### 23.2 Pre-Shutdown Evidence Manifest

Manifest:

evidence/reproducibility/SHA256SUMS.txt (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

Verification command:

```bash
(
  cd CA4/evidence/reproducibility
  shasum -a 256 -c RECONSTRUCTED-SHA256SUMS.txt
)
```

Historical result: 6/6 baseline files verified. The original manifest is now unavailable.

### 23.3 Final Reproducibility Manifest

Manifest:

evidence/reproducibility/FINAL-SHA256SUMS.txt (original artifact unavailable; [see recovery note](evidence/reproducibility/RECOVERY-NOTE.md))

Verification command:

```bash
(
  cd CA4/evidence/reproducibility
  shasum -a 256 -c RECONSTRUCTED-SHA256SUMS.txt
)
```

Historical result: 24/24 original files verified. The original manifest is now unavailable.

### 23.4 Integrity Interpretation

Checksum verification demonstrates consistency between archived files and their recorded manifests.

It does not independently prove the authenticity of every experimental observation or establish that the evidence could never have been modified before manifest creation.

## 24. Evidence Reproduction Commands

Run these commands from the parent repository.

### Quantitative Evidence Audit

```bash
make -C CA4 audit
```

### Quantitative Report Generation

```bash
make -C CA4 report
```

### Deployment Preview

```bash
make -C CA4 deploy
```

### Shutdown Preview

```bash
make -C CA4 stop
```

### Live System Verification

When the application is running:

```bash
make -C CA4 status
make -C CA4 health
make -C CA4 verify
```

### Kafka Consumer Lag

```bash
bash CA4/scripts/verify-consumer-lag.sh
```

### Security Validation

```bash
make -C CA4 security
```

The archived experiments do not need to be repeated to reproduce the quantitative report.

Actual deployment, shutdown and controlled failure experiments should only be repeated when required and after preserving existing evidence.

## 25. Engineering Decisions and Rationale

| Engineering decision | Rationale |
|---|---|
| Terraform infrastructure automation | Repeatable infrastructure configuration |
| Docker Compose deployment | Consistent multi-service application operation |
| Kafka event streaming | Decoupled event publication and consumption |
| MongoDB persistence | Structured event storage and retrieval |
| SSH forwarding | Restricted cross-site service access |
| TLS transport | Protection of application communication |
| Non-root application containers | Reduced application privilege |
| Persistent Docker volumes | Storage retention across application restart |
| Structured event identifiers | End-to-end event correlation |
| Error event ID logging | Individual timeout reconciliation |
| Authenticated readiness retries | More reliable service initialization |
| Protected synchronization staging | Preservation of restricted security permissions |
| Safe dry-run defaults | Reduced accidental operational changes |
| SHA-256 manifests | Archived evidence consistency verification |
| Quantitative CSV measurements | Reproducible experimental analysis |

The design prioritizes a functioning educational distributed deployment within a limited cloud-resource environment.

The single-instance architecture does not provide production-grade redundancy.

## 26. Consolidated Validation Summary

| Validation area | Recorded result |
|---|---|
| Infrastructure deployment | Operational |
| Edge producer deployment | PASS |
| Kafka topic configuration | PASS |
| MongoDB authenticated readiness | PASS |
| Cross-site REST connectivity | PASS |
| End-to-end event correlation | PASS |
| Baseline measurement validation | PASS |
| Controlled connectivity recovery | PASS |
| Improved publication error traceability | PASS |
| Individual timed-out event reconciliation | 4/4 |
| Repeated secure synchronization | 2/2 |
| Deployment automation audit | PASS |
| Controlled shutdown execution | 6/6 |
| Automated redeployment execution | 9/9 |
| Kafka partition offset continuity | 3/3 |
| Persistent volume retention | 2/2 |
| Historical record field equality | 8/8 |
| Final measured consumer lag | 0 |
| Final live publication validation | PASS |
| Quantitative evidence audit | PASS |
| Final reproducibility evidence integrity | 24/24 |

These results describe the recorded implementation and experimental validation.

They are not a substitute for independent assessment against the assignment requirements.

## 27. Limitations and Threats to Validity

The following limitations apply to the implementation and experimental conclusions.

### Infrastructure Limitations

- The deployment uses a single AWS EC2 instance.
- Kafka uses a single broker with replication factor one.
- Broker redundancy and multi-instance failover were not implemented.
- Completely fresh infrastructure provisioning was not independently repeated during the reproducibility experiment.

### Experimental Limitations

- Failure experiments simulated SSH tunnel interruption.
- Complete EC2, Kafka and MongoDB failures were not evaluated by these experiments.
- Tunnel restoration was initiated by automation scripts.
- Autonomous infrastructure self-healing was not implemented.
- Availability and recovery measurements were sampled observations.
- Two failure experiments are insufficient to establish statistically significant performance improvement.
- Publication throughput is not equivalent to database write throughput.
- Recovery timing differences cannot be attributed solely to the logging modification.

### Data Integrity Limitations

- The five original timed-out events remain individually unconfirmed.
- Four reconciled timeout events do not establish system-wide exactly-once delivery.
- System-wide zero data loss was not established.
- Historical persistence validation independently compared one selected database record.
- Kafka offset continuity does not independently prove retention of every historical message.

### Operational Limitations

- Producer and processor containers exited with code 137 during controlled shutdown.
- The exact forced termination cause was not established.
- In-memory application counters reset after restart.
- Automatic deployment rollback was not implemented.
- Secure synchronization is not transactional across multiple files.
- The REST events endpoint exposes only a limited recent-event window.
- Combined shutdown and redeployment execution duration excludes manual verification time.

These limitations are retained to ensure that experimental conclusions remain consistent with the available evidence.

## 28. Academic Integrity and AI Assistance

Generative AI assistance was used during project development and documentation preparation.

The assistance included:

- Infrastructure and application implementation guidance.
- Shell and Python scripting assistance.
- Deployment automation development.
- Troubleshooting and error interpretation.
- Experimental methodology guidance.
- Quantitative analysis and visualization assistance.
- Documentation drafting and organization.

The recorded deployment commands and validation procedures were executed in the project environment.

Experimental results reported in this packet are based on recorded terminal outputs and archived evidence rather than invented measurements.

The student should review the implementation, understand the submitted code, verify the documented claims and ensure that the final submission complies with the institution's academic integrity and AI-use requirements.

Any additional disclosure required by the assessment instructions must be included before submission.

## 29. Sensitive Information and Submission Safety

The final submission must not disclose:

- AWS access credentials.
- Secret access keys.
- Session tokens.
- SSH private keys.
- CA private keys.
- Application passwords.
- Generated private TLS material.
- Kafka store passwords.
- Sensitive Terraform state.
- Unnecessary personal or account identifiers.

Configuration examples and preparation scripts should be retained where appropriate to support reproducibility without disclosing actual credentials.

Screenshots, logs, configuration files and archived evidence must be reviewed for sensitive information before submission.

Original private evidence should be preserved separately when a sanitized submission copy is required.

Do not modify original archived evidence merely to make an existing checksum manifest pass.

Any sanitized evidence copy should be clearly identified and accompanied by an appropriate new integrity manifest if required.

## 30. AWS Resource Management

The project was developed with attention to limited cloud-resource usage.

Application shutdown does not automatically eliminate AWS infrastructure charges.

The controlled shutdown experiment intentionally preserved the existing EC2 infrastructure and persistent storage.

Final infrastructure cleanup must occur only after:

- Required demonstrations are completed.
- Submission requirements are satisfied.
- Required evidence is preserved.
- Necessary cloud-resident data is exported.
- The infrastructure is no longer required.

Cleanup procedures are documented in the operational runbook.

AWS Free Tier eligibility and actual billing must be verified through the AWS account.

No claim is made that the deployment incurred zero cost.

## 31. Conclusion

The CA4 project demonstrates a functioning secure distributed authentication-event monitoring pipeline across local edge and AWS cloud environments.

The implementation integrates infrastructure automation, secure event streaming, authenticated persistent storage, structured application logging, REST-based monitoring and centralized operational automation.

Controlled resilience experiments demonstrated recovery from connectivity interruption and enabled individual reconciliation of four timed-out publication events.

The reproducibility experiment demonstrated successful controlled application shutdown, automated redeployment, Kafka offset continuity, persistent volume retention and complete preservation of a selected historical MongoDB record.

Final live validation demonstrated successful event publication, processing, persistence and retrieval with zero measured Kafka consumer lag.

The preserved experimental artifacts, quantitative reports, screenshots, structured logs and integrity manifests provide traceable supporting evidence for the recorded results.

The project documents its limitations transparently and avoids unsupported claims of production-grade availability, system-wide exactly-once delivery or guaranteed zero data loss.

## Design Assumptions

- The local macOS workstation represents the edge site.
- AWS EC2 represents the second deployment site.
- Both sites have working internet connectivity during normal operation.
- The authorized SSH source address remains valid during operation.
- Required credentials and TLS material are provisioned securely.
- The authentication workload is synthetic.
- The single Kafka broker and MongoDB instance are sufficient for
  the educational workload, but do not provide high availability.
- Persistent Docker volumes remain available during application
  shutdown and redeployment.
- Producer acknowledgment counters do not necessarily equal
  the number of persisted events.
- Sampled measurements represent the tested observation windows.
- The failure scenario is loss of cross-site SSH connectivity,
  not complete infrastructure destruction.

## Evaluation and Critique of AI-Assisted Work

AI-generated recommendations were treated as engineering
suggestions requiring execution and validation.

| AI-assisted recommendation | Observed issue or evaluation | Verified response |
|---|---|---|
| Fixed startup waiting | Fixed delay did not establish authenticated service readiness | Added bounded MongoDB and Kafka readiness checks |
| Cloud file synchronization | Existing restricted TLS ownership caused operational conflicts | Introduced protected staging and privileged comparison; two repeated synchronization tests passed |
| SSH command execution | Some remote commands consumed standard input | Added explicit standard-input protection and validated remote shell syntax |
| Producer error interpretation | Acknowledgment timeout did not establish event loss | Added event IDs to error logs and reconciled four events directly against MongoDB |
| Shutdown automation | Successful stopping did not establish graceful termination | Inspected actual exit codes and documented code 137 for producer and processor |
| Documentation evidence references | Original reproducibility files were unavailable during final review | Disclosed missing originals and created a separately identified reconstructed summary |
| Evidence integrity claims | Historical checksums could not verify reconstructed files | Generated a distinct reconstructed-evidence manifest |

The recorded terminal outputs, syntax checks, runtime
tests and database queries were used to evaluate these
recommendations.

Unsupported claims of exactly-once delivery, complete
data retention, autonomous self-healing and graceful
termination were not accepted.

AI assistance supported implementation and documentation,
but experimental conclusions were restricted to the
observed results.
