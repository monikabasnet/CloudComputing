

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

# CA4 — Operational Runbook

## 1. Purpose

This runbook documents the operational procedures for the CA4 Secure Edge-to-Cloud Threat Monitoring system.

It provides instructions for infrastructure preparation, application deployment, security validation, monitoring, troubleshooting, controlled failure testing, application recovery, persistent storage verification and AWS resource cleanup.

The procedures are intended to support repeatable operation of the implemented distributed system.

## 2. System Overview

The system consists of two deployment sites.

### Edge Site

- macOS workstation.
- Docker Desktop and Docker Compose.
- Python authentication-event producer.
- Prometheus-compatible producer metrics.
- Secure SSH forwarding connections.

### Cloud Site

- AWS EC2 instance.
- Terraform-managed infrastructure.
- Apache Kafka 4.3.1.
- MongoDB 7.0.48.
- Python threat processor.
- Flask REST API.
- Persistent Docker volumes.

### Communication

The edge producer publishes synthetic authentication events to Kafka through an SSH tunnel using TLS.

The cloud processor consumes events, evaluates authentication activity, assigns threat classifications and persists processed records in MongoDB.

The REST API exposes processed records and application health information through a separate SSH forwarding port.

## 3. Operational Safety Rules

Before performing any operation:

- Confirm that the correct CA4 repository is open.
- Review the intended command and its execution mode.
- Preserve existing experimental evidence.
- Do not disclose credentials or private keys.
- Do not disable TLS verification to resolve connectivity problems.
- Do not expose Kafka or MongoDB directly to the public internet.
- Do not delete persistent volumes during normal recovery.
- Do not regenerate existing credentials without planning credential rotation.
- Review AWS resource costs before provisioning infrastructure.
- Preserve required evidence before infrastructure cleanup.

The deployment and shutdown Makefile targets use dry-run mode by default.

Actual execution requires explicitly selecting the corresponding execution target.

## 4. Working Directory

All commands in this runbook assume execution from the parent CloudComputing repository unless otherwise stated.

Verify the working directory:

```bash
pwd
ls CA4
```

Display available automation commands:

```bash
make -C CA4 help
```

Alternatively, enter the CA4 directory:

```bash
cd CA4
make help
```

Do not combine these two working-directory conventions unintentionally.

## 5. Required Tools

The local environment requires:

- Bash.
- Python 3.
- GNU Make.
- Terraform.
- AWS CLI.
- Docker Desktop.
- Docker Compose.
- SSH.
- OpenSSL.
- curl.
- lsof.

Matplotlib is required for quantitative report generation.

Check installed tools:

```bash
python3 --version
terraform version
aws --version
docker --version
docker compose version
ssh -V
openssl version
make --version
```

Check plotting support:

```bash
python3 -c "import matplotlib; print(matplotlib.__version__)"
```

The cloud instance requires a working Docker runtime and Docker Compose.

## 6. Infrastructure Preparation

### 6.1 AWS Authentication

Configure AWS CLI using an authorized AWS identity.

Verify authentication locally:

```bash
aws sts get-caller-identity
```

Do not include the resulting AWS account identifiers or credential information in public screenshots or submission materials.

### 6.2 Terraform Configuration

Terraform source files are located in:

```text
CA4/infra/
```

The infrastructure configuration includes:

- main.tf
- variables.tf
- outputs.tf

Initialize Terraform:

```bash
terraform -chdir=CA4/infra init
```

Validate the configuration:

```bash
terraform -chdir=CA4/infra validate
```

Review the infrastructure plan:

```bash
make -C CA4 plan
```

Review all proposed resources, network permissions and potential AWS costs before applying the plan.

### 6.3 Infrastructure Provisioning

The repository includes:

```text
CA4/scripts/apply-infra.sh
```

Inspect this script and its required configuration before executing it.

Infrastructure provisioning is separate from the nine-stage application deployment.

Do not apply infrastructure changes when performing ordinary application redeployment on an existing EC2 instance.

The reproducibility experiment reused existing infrastructure. Completely fresh infrastructure provisioning was not independently repeated as part of that experiment.

### 6.4 Cloud Runtime Bootstrap

The cloud bootstrap automation prepares the cloud Docker environment.

```bash
make -C CA4 bootstrap
```

Execute this preparation step when the cloud instance requires initial Docker runtime installation.

## 7. Configuration and Security Material

The deployment uses local configuration and generated security material.

Required configuration files include:

```text
CA4/config/ca4.env
CA4/config/secrets.env
CA4/config/cluster.local.env
```

Security preparation scripts include:

```text
CA4/scripts/generate-secrets.sh
CA4/scripts/generate-tls.sh
CA4/scripts/generate-kafka-stores.sh
CA4/scripts/prepare-runtime.sh
```

These scripts support preparation of application credentials, TLS certificates, Kafka security stores and runtime security material.

Before executing them in a fresh environment, inspect their configuration requirements and dependencies.

Do not rerun security-generation scripts against a functioning deployment without confirming their behavior.

Regenerating existing credentials or certificates can invalidate authentication and connectivity.

### 7.1 Runtime Security Files

Required runtime files include:

```text
security/runtime/kafka/kafka.keystore.p12
security/runtime/kafka/kafka.truststore.p12
security/runtime/kafka/kafka.credentials
security/runtime/mongodb/mongodb.pem
security/runtime/mongodb/ca.crt
security/runtime/client/ca.crt
```

These paths are relative to the CA4 directory.

### 7.2 Security Requirements

- Keep private security material restricted.
- Preserve existing file ownership and permissions.
- Keep the CA private key outside runtime deployment directories.
- Exclude Terraform state from cloud synchronization.
- Use SSH host-key verification.
- Do not publish passwords or private keys.
- Do not include generated private security material in submission archives.

### 7.3 Credential Rotation

Ordinary synchronization is not a credential-rotation mechanism.

If existing security material differs from the local version, synchronization is designed to abort.

Credential rotation requires a separate coordinated procedure that updates the affected services and clients consistently.

Automated credential rotation was not implemented.

## 8. Deployment Preflight

Execute:

```bash
make -C CA4 preflight
```

The preflight validates:

- Required local tools.
- Required deployment files.
- Required configuration variables.
- Local Docker runtime.
- Edge Compose configuration.
- SSH private-key availability.
- Client CA certificate validity.
- CA private-key exclusion.
- Terraform deployment outputs.
- Cloud SSH connectivity.
- Cloud Docker runtime.

Expected final result:

```text
===== CA4 DEPLOYMENT PREFLIGHT: PASS =====
```

If preflight fails, resolve the reported prerequisite before continuing.

Do not bypass failed security checks.

## 9. Application Deployment

### 9.1 Preview Deployment

Execute:

```bash
make -C CA4 deploy
```

Expected result:

```text
Planned stages: 9
Deployment stages executed: 0
Infrastructure changes: NONE
===== CA4 DEPLOYMENT DRY-RUN: PASS =====
```

This operation previews deployment without executing application deployment stages.

### 9.2 Execute Deployment

After successful preflight and review:

```bash
make -C CA4 deploy-execute
```

The deployment orchestrator executes:

1. Deployment preflight.
2. Secure cloud synchronization.
3. Cloud TLS permission configuration.
4. Cloud data service startup and authenticated readiness.
5. Cloud processor deployment.
6. Secure SSH tunnel establishment.
7. Cross-site REST health validation.
8. Edge producer deployment.
9. End-to-end event verification.

Expected final result:

```text
===== DEPLOYMENT ORCHESTRATION SUMMARY =====
Total stages: 9
Successful stages: 9
===== CA4 APPLICATION DEPLOYMENT: PASS =====
```

The measured redeployment experiment completed all nine stages in 67 seconds.

Actual execution time depends on image availability, network conditions and service readiness.

### 9.3 Deployment Failure Handling

If a deployment stage fails:

1. Preserve the terminal output.
2. Identify the failed stage.
3. Inspect the corresponding deployment script.
4. Check the affected service and its dependencies.
5. Resolve the identified problem.
6. Verify current system state before retrying.

Automatic deployment rollback was not implemented.

Do not assume that a failed deployment leaves all services in their original state.

## 10. Secure Cloud Synchronization

The synchronization script is:

```text
CA4/scripts/sync-cloud.sh
```

The implementation transfers an explicit allowlist of 14 files through SSH.

Files are first extracted into a protected temporary staging directory.

The synchronization process:

1. Validates the staged file inventory.
2. Checks existing security-material consistency.
3. Compares staged and existing files.
4. Preserves identical files.
5. Installs required changes.
6. Preserves existing ownership and permissions.
7. Removes temporary staging files.
8. Verifies the remote file inventory.

The synchronization process was executed twice consecutively during validation.

Both executions reported:

```text
Unchanged files: 14
Updated files: 0
Created files: 0
Temporary staging cleanup: PASS
```

Existing security material and cloud container runtime identity remained unchanged.

### Synchronization Failure Handling

If a security-material mismatch occurs:

- Stop the deployment.
- Identify the differing file.
- Determine whether credential rotation was intended.
- Do not weaken file permissions.
- Do not manually overwrite existing certificates or passwords.

Synchronization is not a transactional multi-file installation mechanism.

Automatic rollback is not available for partially completed file updates.

## 11. Cloud Data Service Readiness

The cloud startup automation integrates MongoDB and Kafka readiness validation.

Relevant scripts:

```text
CA4/scripts/start-cloud-data.sh
CA4/scripts/ensure-mongodb-user.sh
CA4/scripts/ensure-kafka-topic.sh
```

### 11.1 MongoDB Readiness

MongoDB readiness checks validate:

- Administrator TLS authentication.
- Authenticated database connectivity.
- Application database user availability.
- Application database role.
- Application TLS authentication.

The initialization script uses bounded readiness retries.

The application database user has readWrite permissions for the threat_monitor database.

### 11.2 Kafka Readiness

Kafka readiness checks validate:

- TLS broker connectivity.
- Secure client transport.
- Required topic availability.
- Topic partition count.
- Topic replication factor.

Expected topic configuration:

| Parameter | Value |
|---|---|
| Topic | auth-events |
| Partitions | 3 |
| Replication factor | 1 |
| Minimum in-sync replicas | 1 |

Topic creation uses an existing-topic-safe initialization mechanism.

### 11.3 Cloud Deployment

The Makefile provides:

```bash
make -C CA4 cloud
```

Inspect the current deployment state before executing this target independently.

For complete application deployment, prefer the centralized nine-stage orchestrator.

## 12. SSH Tunnel Management

### 12.1 Start the Tunnel

```bash
make -C CA4 tunnel
```

The tunnel provides local forwarding for Kafka and the REST API.

| Service | Local port | Cloud destination |
|---|---:|---|
| Kafka | 19094 | Cloud loopback Kafka listener |
| REST API | 18080 | Cloud loopback REST endpoint |

The forwarding ports are bound to local loopback interfaces.

### 12.2 Verify Forwarding Ports

```bash
lsof -nP -iTCP:19094 -sTCP:LISTEN
lsof -nP -iTCP:18080 -sTCP:LISTEN
```

Verify REST connectivity:

```bash
curl --fail --max-time 10 \
  http://127.0.0.1:18080/health
```

Expected healthy response:

```json
{
  "kafka_topic": "auth-events",
  "mongodb": "connected",
  "status": "ok"
}
```

### 12.3 Stop the Tunnel

```bash
make -C CA4 tunnel-stop
```

Stopping the tunnel interrupts cross-site Kafka publication and REST connectivity.

Do not stop the tunnel during normal operation unless performing controlled testing or shutdown.

### 12.4 Restore the Tunnel

```bash
make -C CA4 tunnel
```

After restoration, verify REST health and producer publication progress.

The producer may require additional time to reconnect and resume successful publication.

## 13. Edge Producer Operation

The edge producer generates synthetic authentication events.

Deploy the edge application:

```bash
make -C CA4 edge
```

The producer runs as a non-root user with UID 10001.

Inspect the local container:

```bash
docker ps -a
```

Inspect producer logs:

```bash
docker logs --tail 30 \
  ca4-threat-monitor-edge-producer-1
```

Verify producer metrics:

```bash
curl --fail --max-time 10 \
  http://127.0.0.1:8000/metrics
```

Relevant metrics:

```text
events_produced_total
producer_errors_total
```

The publication counter records acknowledged successful publications.

The error counter records publishing exceptions, including acknowledgment timeouts.

Counters are process-local and may reset after application restart.

A publication acknowledgment timeout does not independently establish that the corresponding event was lost.

## 14. REST API Operation

The REST API is available through:

```text
http://127.0.0.1:18080
```

### Health Endpoint

```bash
curl --fail http://127.0.0.1:18080/health
```

### Recent Events

```bash
curl --fail http://127.0.0.1:18080/events
```

### Recent Alerts

```bash
curl --fail http://127.0.0.1:18080/alerts
```

### Processor Metrics

```bash
curl --fail http://127.0.0.1:18080/metrics
```

The events endpoint returns the latest 100 processed events.

An older event may no longer appear in this response even when it remains stored in MongoDB.

Historical event persistence must therefore be verified through a direct authenticated database query.

## 15. Routine System Monitoring

### 15.1 Centralized Status

```bash
make -C CA4 status
```

The status automation validates:

- Edge producer running state.
- Producer non-root execution.
- Producer metrics.
- SSH control connection.
- Local forwarding ports.
- Cloud container runtime states.
- Processor non-root execution.
- Cloud resource usage.
- Cross-site REST application health.
- Edge resource usage.

Expected result:

```text
===== CA4 CENTRALIZED SYSTEM HEALTH: PASS =====
```

### 15.2 Live Publication Validation

```bash
make -C CA4 health
```

This command combines centralized status inspection with live publication progress and end-to-end verification.

The live publication check observes the producer for approximately 15 seconds.

It validates:

- Publication counter progression.
- Counter session consistency.
- Absence of new publishing errors during the observation.
- End-to-end event correlation.

The final recorded observation measured:

| Measurement | Result |
|---|---:|
| Observation duration | 15.15 seconds |
| New successful publications | 15 |
| New publishing errors | 0 |
| Observed throughput | 0.990 events/sec |

These results describe the measured observation window and are not guaranteed performance targets.

## 16. End-to-End Event Verification

Execute:

```bash
make -C CA4 verify
```

The verification process correlates a selected event across:

1. Edge producer acknowledgment.
2. Kafka partition and offset information.
3. Cloud processor application logs.
4. Direct MongoDB record lookup.
5. Cross-site REST retrieval.

Expected result:

```text
Producer acknowledgment: PASS
Processor event correlation: PASS
MongoDB persistence: PASS
Cross-site REST retrieval: PASS
===== CA4 END-TO-END VALIDATION: PASS =====
```

A successful verification demonstrates delivery and persistence of the selected event.

It does not independently establish successful delivery of every generated event.

## 17. Kafka Consumer Lag Monitoring

Execute:

```bash
bash CA4/scripts/verify-consumer-lag.sh
```

The script examines the consumer group and partition offsets.

Consumer group:

```text
ca4-threat-processor
```

Consumer lag is calculated from the difference between the partition log-end offset and committed consumer offset.

The final recorded validation reported:

| Partition | Committed offset | Log-end offset | Lag |
|---|---:|---:|---:|
| 0 | 1706 | 1706 | 0 |
| 1 | 1673 | 1673 | 0 |
| 2 | 1775 | 1775 | 0 |
| Total | 5154 | 5154 | 0 |

Zero consumer lag indicates that the consumer had caught up at the measurement time.

During active publication, temporary nonzero lag may occur.

Persistent or increasing lag requires investigation.

## 18. Security Validation

Execute:

```bash
make -C CA4 security
```

Security validation scripts include:

```text
verify-aws-security.sh
verify-docker-isolation.sh
verify-mongodb-security.sh
verify-public-isolation.sh
verify-tls-security.sh
```

The security validation workflow examines network restrictions, container isolation, database access controls and TLS behavior.

Review the individual script results rather than relying only on service availability.

A healthy REST endpoint does not independently establish correct security configuration.

Do not disable authentication, certificate validation or network restrictions to make a failing test pass.

## 19. Controlled Failure and Recovery Testing

The resilience experiment simulates interruption of the SSH tunnel.

Relevant measurement scripts:

```text
CA4/scripts/measure-baseline.sh
CA4/scripts/measure-recovery.sh
```

Inspect the script arguments and configuration before running a new experiment.

### 19.1 Preconditions

Before introducing a controlled failure:

- Verify current system health.
- Confirm successful publication progress.
- Verify REST connectivity.
- Preserve existing experimental evidence.
- Ensure that the experiment will not affect unrelated systems.
- Confirm that the tunnel restoration procedure is available.

### 19.2 Experimental Procedure

The controlled failure experiment:

1. Records initial publication and error counters.
2. Confirms pre-failure application health.
3. Stops the SSH tunnel.
4. Observes application behavior during the failure hold.
5. Restores the SSH tunnel.
6. Measures REST and publication recovery.
7. Observes post-recovery publication progress.
8. Saves quantitative CSV evidence.

The improved experiment used a controlled failure hold of approximately 30 seconds.

### 19.3 Recorded Recovery Results

| Measurement | Improved experiment |
|---|---:|
| Actual controlled hold | 30.02 seconds |
| Observed REST outage interval | 32.81 seconds |
| REST recovery after restoration initiation | 2.79 seconds |
| Publication recovery after restoration initiation | 21.44 seconds |
| Producer publishing errors | 4 |
| Publication recovery | PASS |

The recovery measurements are sampled observations.

The experiment simulated connectivity interruption rather than complete infrastructure failure.

Tunnel restoration was initiated by the experiment script.

Autonomous infrastructure self-healing was not implemented.

## 20. Publication Error Reconciliation

The original producer error logs did not include event identifiers.

The producer was subsequently modified to include the event ID in publication error records.

This enabled direct investigation of events associated with acknowledgment timeouts.

The reconciliation script is:

```text
CA4/scripts/reconcile-failed-events.sh
```

The archived improved experiment can be reconciled using:

```bash
bash CA4/scripts/reconcile-failed-events.sh \
  CA4/evidence/measurements/improved-experiment-20261203T034442Z
```

This operation requires the running database and valid deployment configuration.

It queries MongoDB for the recorded event identifiers and saves reconciliation results.

Preserve the existing archived reconciliation results before rerunning the script.

Recorded results:

| Measurement | Result |
|---|---:|
| Timed-out events investigated | 4 |
| Events persisted exactly once | 4 |
| Events not found | 0 |
| Events with duplicate records | 0 |

The four investigated events were found in MongoDB despite producer acknowledgment timeouts.

The original five timed-out events remain individually unconfirmed because their error records lacked event identifiers.

These results do not establish system-wide exactly-once delivery.

## 21. Troubleshooting Guide

### 21.1 Docker Desktop Is Not Running

Symptoms:

- Docker daemon connection failure.
- Local container inspection failure.
- Edge Compose deployment failure.

Actions:

1. Open Docker Desktop.
2. Wait for the Docker engine to become available.
3. Execute:

```bash
docker info
docker compose version
```

4. Repeat deployment preflight.

### 21.2 Cloud SSH Connection Failure

Possible causes:

- EC2 instance is stopped.
- Incorrect infrastructure output.
- Changed cloud address.
- Missing SSH key.
- Restricted security group access.
- Host-key verification failure.

Actions:

- Verify the EC2 instance state.
- Verify Terraform outputs locally.
- Confirm that the correct SSH key is available.
- Review authorized network access.
- Verify host identity through a trusted source.

Do not disable StrictHostKeyChecking as a routine workaround.

### 21.3 Local Forwarding Port Already in Use

Inspect the ports:

```bash
lsof -nP -iTCP:19094 -sTCP:LISTEN
lsof -nP -iTCP:18080 -sTCP:LISTEN
```

Identify the process before terminating it.

If an existing CA4 tunnel is healthy, avoid creating an unnecessary duplicate tunnel.

If a stale CA4 tunnel exists, use the provided tunnel management scripts.

### 21.4 REST Health Check Failure

Possible causes:

- SSH tunnel unavailable.
- Processor container stopped.
- MongoDB unavailable.
- Database authentication failure.
- TLS configuration mismatch.

Actions:

```bash
make -C CA4 status
```

Inspect the first failing dependency.

Restore the affected service before repeating end-to-end validation.

### 21.5 Kafka Publication Timeout

Possible causes:

- Interrupted SSH tunnel.
- Broker startup delay.
- TLS configuration problem.
- Kafka broker unavailability.
- Temporary network disruption.

Actions:

1. Inspect producer logs.
2. Verify local Kafka forwarding.
3. Verify Kafka readiness.
4. Restore connectivity if necessary.
5. Observe publication counter progression.
6. Investigate affected event IDs when available.

Do not interpret acknowledgment timeout as confirmed event loss.

### 21.6 MongoDB Authentication Failure

Check the existing configuration and authenticated readiness.

```bash
bash CA4/scripts/ensure-mongodb-user.sh
```

This script validates or ensures the application database user.

Do not regenerate passwords without coordinating the corresponding application configuration.

### 21.7 Kafka Topic Missing or Incorrect

Execute:

```bash
bash CA4/scripts/ensure-kafka-topic.sh
```

Review the reported partition count and replication factor.

Do not delete an existing topic as a routine repair procedure.

Topic deletion can remove stored event data.

### 21.8 Synchronization Permission Failure

The MongoDB TLS directory uses restricted ownership and permissions.

Do not use chmod 777 or recursively loosen security permissions.

Use the corrected secure synchronization mechanism.

Review staged-file validation, existing security-material consistency and privileged file installation results.

### 21.9 Increasing Consumer Lag

Possible causes:

- Processor unavailable.
- Database write failures.
- Insufficient processing capacity.
- Increased publication workload.

Actions:

```bash
bash CA4/scripts/verify-consumer-lag.sh
make -C CA4 status
```

Inspect processor logs and database health.

If necessary, stop event generation while investigating the backlog.

Do not reset consumer offsets without understanding the resulting replay or data-skipping implications.

### 21.10 Container Exit Code 137

Exit code 137 indicates termination associated with SIGKILL.

During the recorded controlled shutdown, the producer and processor exited with code 137.

Both reported OOMKilled=false.

A shutdown timeout is a possible explanation, but the exact cause was not independently established.

Inspect container state, shutdown timing and application logs.

Graceful application signal handling remains a future improvement.

### 21.11 Recovery-Only Scripts

The repository contains:

```text
CA4/scripts/recover-kafka.sh
CA4/scripts/recover-mongodb.sh
```

These scripts are excluded from ordinary deployment orchestration.

Inspect their implementation and understand their effect on persistent data before executing them.

They must not be used as routine startup commands.

## 22. Safe Application Shutdown

### 22.1 Preview Shutdown

```bash
make -C CA4 stop
```

Expected result:

```text
Planned shutdown stages: 6
Executed shutdown stages: 0
Persistent volume deletion: NONE
Infrastructure changes: NONE
===== CA4 SHUTDOWN DRY-RUN: PASS =====
```

### 22.2 Execute Shutdown

Before execution, preserve any required runtime evidence.

```bash
make -C CA4 stop-execute
```

The shutdown sequence:

1. Stops the edge producer.
2. Verifies Kafka consumer lag.
3. Stops the SSH tunnel.
4. Stops the cloud processor.
5. Stops Kafka.
6. Stops MongoDB.

The shutdown process preserves persistent Docker volumes.

Expected result:

```text
Executed shutdown stages: 6
Persistent volume inventory preserved: PASS
Terraform destruction: NOT EXECUTED
EC2 instance shutdown: NOT EXECUTED
===== CA4 SAFE APPLICATION SHUTDOWN: PASS =====
```

The recorded shutdown experiment completed in 80 seconds.

### 22.3 Shutdown Failure Handling

If consumer drain or another shutdown stage fails:

- Preserve the output.
- Inspect which services have already stopped.
- Do not assume the shutdown was rolled back.
- Resolve the reported dependency.
- Decide whether to restore service or continue shutdown.

Automatic rollback was not implemented.

### 22.4 Shutdown Limitations

The recorded exit codes were:

| Container | Exit code |
|---|---:|
| Edge producer | 137 |
| Cloud processor | 137 |
| Kafka | 143 |
| MongoDB | 0 |

All services stopped successfully, but graceful termination was not established for every container.

The Docker stop command also reported a deprecation warning for the --time option. Updating it to --timeout is a future maintenance task unless separately implemented and validated.

## 23. Application Redeployment

After application shutdown, restore the existing deployment using:

```bash
make -C CA4 deploy-execute
```

Verify the restored application:

```bash
make -C CA4 health
bash CA4/scripts/verify-consumer-lag.sh
```

The recorded experiment demonstrated:

| Measurement | Result |
|---|---:|
| Shutdown stages | 6/6 |
| Deployment stages | 9/9 |
| Shutdown duration | 80 seconds |
| Redeployment duration | 67 seconds |
| Persistent volumes retained | 2/2 |
| Kafka partition offset continuity | 3/3 |
| Historical record fields preserved | 8/8 |

The combined command execution duration was 147 seconds.

This excludes manual verification time and is not the total service outage duration.

## 24. Persistent Storage Verification

Kafka and MongoDB use named Docker volumes.

Recorded volume names:

```text
ca4-threat-monitor_kafka-data
ca4-threat-monitor_mongodb-data
```

The volume inventories were identical before shutdown, after shutdown and after redeployment.

Volume retention alone does not prove complete record integrity.

The reproducibility experiment also independently compared one historical MongoDB record.

The selected record retained:

- Original MongoDB document identifier.
- Original event identifier.
- Username.
- Source IP.
- Authentication success value.
- Timestamp.
- Failed-attempt count.
- Threat classification.

All eight fields matched exactly.

Exactly one matching document was found.

No duplicate matching document was observed.

The experiment also demonstrated that new Kafka publications resumed from the previous log-end offsets across all three partitions.

Do not execute destructive volume operations during normal application recovery.

## 25. Evidence Management

Evidence is organized into:

```text
CA4/evidence/screenshots/
CA4/evidence/measurements/
CA4/evidence/reproducibility/
```

### 25.1 Screenshot Evidence

Screenshots document implementation, deployment, security testing, resilience testing and reproducibility validation.

Preserve original numbered filenames and letter-suffixed supporting captures.

Before submission, inspect screenshots for credentials, private keys and unnecessary personal information.

### 25.2 Original Experimental Evidence

The original experiment archive is located at:

```text
CA4/evidence/measurements/original-experiment/
```

It contains preserved source code, logs, metrics, runtime state and measurement CSV files.

Verify the original integrity manifest:

```bash
(
  cd CA4/evidence/measurements/original-experiment
  shasum -a 256 -c SHA256SUMS.txt
)
```

All seven original evidence checksums passed during the final audit.

### 25.3 Reproducibility Evidence

The original reproducibility archive contained shutdown, redeployment, persistence and final health evidence.

Verify the final manifest:

```bash
(
  cd CA4/evidence/reproducibility
  shasum -a 256 -c RECONSTRUCTED-SHA256SUMS.txt
)
```

The original audit reported 24 successful checks. The current reconstructed manifest verifies two files.

Do not overwrite preserved experimental evidence when conducting new tests.

Use a separate timestamped evidence directory for additional experiments.

## 26. Quantitative Report Generation

Audit the quantitative evidence:

```bash
make -C CA4 audit
```

Regenerate the report:

```bash
make -C CA4 report
```

The report generator is:

```text
CA4/scripts/generate-resilience-report.py
```

The report outputs include:

```text
CA4/reports/resilience-report.md
CA4/reports/resilience-summary.json
CA4/reports/figures/
```

The generated report includes seven quantitative figures covering baseline performance, recovery behavior and error traceability.

Review the generated figures visually before submission.

Report generation does not require repeating the original failure experiments.

## 27. Final Demonstration Procedure

Before the demonstration:

- Confirm the required AWS resources are running.
- Confirm Docker Desktop is available.
- Verify that the deployment configuration is available.
- Verify that evidence and documentation are accessible.
- Review the assignment demonstration requirements.

Recommended demonstration sequence:

```bash
make -C CA4 help
make -C CA4 status
make -C CA4 health
make -C CA4 verify
```

Show the REST health endpoint:

```bash
curl --fail http://127.0.0.1:18080/health
```

Show producer metrics:

```bash
curl --fail http://127.0.0.1:8000/metrics
```

Show Kafka consumer lag:

```bash
bash CA4/scripts/verify-consumer-lag.sh
```

Explain:

- Edge and cloud architecture.
- Secure cross-site communication.
- Kafka event streaming.
- Threat classification.
- MongoDB persistence.
- Structured event correlation.
- Quantitative recovery results.
- Automated shutdown and redeployment.
- Historical record preservation.
- Known technical limitations.

Use the archived evidence to demonstrate previous experiments rather than repeating destructive or unnecessary tests.

## 28. AWS Cost Management and Cleanup

Application shutdown does not automatically stop AWS infrastructure charges.

The EC2 instance and associated resources may remain billable even when Docker containers are stopped.

AWS Free Tier eligibility, credits and resource limits must be checked against the actual account and current usage.

Do not assume that the deployment is cost-free.

### 28.1 Before Infrastructure Cleanup

Confirm that:

- Required screenshots are preserved.
- Experimental logs are saved.
- Quantitative reports are generated.
- README and runbook are complete.
- Integrity Packet is complete.
- Required demonstration or grading access is satisfied.
- Submission files are backed up.
- Any required cloud-resident data has been exported.

Destroying the EC2 instance may permanently remove cloud-resident application data and Docker volumes.

### 28.2 Stop Application Services

```bash
make -C CA4 stop
```

Review the shutdown preview.

If shutdown is required:

```bash
make -C CA4 stop-execute
```

### 28.3 Temporary EC2 Stop

If the deployment must remain available for later demonstration, consider stopping the EC2 instance instead of destroying the infrastructure.

Review the storage configuration and restart implications first.

Stopping an instance generally stops its instance compute charges, but associated storage and other resources may remain billable.

A public address may change after restarting, depending on its configuration.

### 28.4 Permanent Infrastructure Cleanup

Only perform permanent cleanup after confirming that the infrastructure is no longer required.

Preview the destruction plan:

```bash
terraform -chdir=CA4/infra plan -destroy
```

Review every proposed deletion.

If permanent destruction is authorized and all required data has been preserved:

```bash
terraform -chdir=CA4/infra destroy
```

Do not use automatic approval for the final destruction operation.

Review the interactive confirmation carefully.

### 28.5 Post-Cleanup Verification

After infrastructure cleanup, inspect the AWS console and relevant regions for remaining project resources.

Check for:

- EC2 instances.
- EBS volumes.
- EBS snapshots.
- Public IPv4 addresses.
- Other networking resources.
- Any manually created resources not managed by Terraform.

Do not delete unrelated AWS resources.

Review AWS Billing and Cost Management for remaining charges.

Billing information may not update immediately.

## 29. Operational Limitations

The implemented system has the following limitations:

- Single AWS cloud instance.
- Single Kafka broker.
- Kafka replication factor one.
- No broker redundancy.
- No independently tested fresh-infrastructure redeployment.
- No autonomous infrastructure self-healing.
- No automatic deployment rollback.
- Non-transactional multi-file synchronization.
- Process-local counters reset after restart.
- Producer and processor graceful termination not established.
- Limited historical retrieval through the REST API.
- Sampled availability and recovery measurements.
- Limited event-level reconciliation sample.
- No established system-wide exactly-once delivery guarantee.
- No established system-wide zero-data-loss guarantee.

These limitations should be considered when interpreting the experimental results.

## 30. Operational Command Reference

| Command | Purpose |
|---|---|
| make -C CA4 help | Display automation commands |
| make -C CA4 preflight | Validate prerequisites |
| make -C CA4 plan | Review Terraform infrastructure plan |
| make -C CA4 deploy | Preview application deployment |
| make -C CA4 deploy-execute | Execute application deployment |
| make -C CA4 bootstrap | Prepare cloud Docker runtime |
| make -C CA4 cloud | Deploy cloud services |
| make -C CA4 tunnel | Establish SSH tunnel |
| make -C CA4 edge | Deploy edge producer |
| make -C CA4 status | Inspect system status |
| make -C CA4 health | Validate live application health |
| make -C CA4 verify | Verify end-to-end event correlation |
| make -C CA4 security | Run security validation |
| make -C CA4 audit | Audit quantitative evidence |
| make -C CA4 report | Regenerate quantitative report |
| make -C CA4 tunnel-stop | Stop SSH tunnel |
| make -C CA4 stop | Preview application shutdown |
| make -C CA4 stop-execute | Execute application shutdown |

## 31. Related Documentation

- [Project README](README.md)
- [Architecture Documentation](docs/architecture.md)
- [Integrity Packet](IntegrityPacket.md)
- [Quantitative Resilience Report](reports/resilience-report.md)
- [Quantitative Summary](reports/resilience-summary.json)
- [Reconstructed Reproducibility Summary](evidence/reproducibility/reproducibility-summary.json)

## 32. Conclusion

This runbook provides operational guidance for the implemented secure edge-to-cloud threat monitoring system.

The documented automation supports deployment, authenticated service readiness, secure synchronization, monitoring, controlled connectivity recovery, application shutdown and redeployment.

Recorded experiments demonstrated successful recovery from connectivity interruption, event-level reconciliation, Kafka offset continuity and preservation of a selected historical MongoDB record.

Operational procedures prioritize security-material protection, persistent storage retention, evidence integrity and controlled AWS resource management.
