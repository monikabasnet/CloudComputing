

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

# CA4 — Secure Edge-to-Cloud Threat Monitoring

## 1. Project Overview

This project implements a secure distributed authentication-event monitoring system across a local edge environment and an AWS cloud environment.

The system generates synthetic authentication events, securely transmits them to Apache Kafka, processes authentication activity to identify potential security threats, persists processed records in MongoDB, and exposes event information through a REST API.

The project demonstrates:

- Infrastructure as Code using Terraform.
- Distributed edge-to-cloud computing.
- Containerized application deployment using Docker Compose.
- Secure cross-site communication using SSH and TLS.
- Event-driven processing using Apache Kafka.
- Persistent data storage using MongoDB.
- Authentication threat detection and classification.
- Structured application logging and monitoring.
- Quantitative resilience and recovery evaluation.
- Automated deployment, shutdown and redeployment.
- Experimental evidence collection and integrity verification.

## 2. System Architecture

The deployment consists of two geographically separated logical sites: a local edge site and an AWS cloud site.

### 2.1 Edge Site

The edge environment runs on macOS using Docker Desktop.

Its responsibilities include:

- Generating synthetic authentication events.
- Assigning unique event identifiers.
- Publishing events to the cloud Kafka broker.
- Recording publication acknowledgments and errors.
- Exposing Prometheus-compatible producer metrics.
- Establishing secure cross-site communication through SSH forwarding.

### 2.2 Cloud Site

The cloud environment runs on an AWS EC2 instance provisioned using Terraform.

Its responsibilities include:

- Receiving authentication events through Apache Kafka.
- Processing and classifying authentication activity.
- Persisting processed events in MongoDB.
- Providing REST endpoints for event retrieval and health monitoring.
- Maintaining persistent Kafka and MongoDB storage.

### 2.3 Architecture Diagram

```mermaid
flowchart LR

    subgraph EDGE["Site 1 - Local macOS Edge"]
        P["Python Producer - Docker Desktop"]
        M["Metrics - localhost:8000"]
        U["Local REST Client"]
        T["SSH Client - Loopback Forwarding"]

        P --> M
        P -->|"Kafka TLS - 19094"| T
        U -->|"HTTP - 18080"| T
    end

    subgraph AWS["Site 2 - AWS VPC 10.40.0.0/16"]

        IGW["Internet Gateway"]
        RT["Public Route Table - 0.0.0.0/0 via IGW"]

        subgraph SUBNET["Public Subnet 10.40.1.0/24"]

            SG["Security Group - TCP 22 from authorized /32"]

            subgraph EC2["AWS EC2 Instance"]

                SSH["SSH Server - TCP 22"]
                KF["Loopback Kafka - 127.0.0.1:9095"]
                RF["Loopback REST - 127.0.0.1:8080"]

                subgraph DOCKER["Cloud Docker Compose Network"]

                    K["Kafka 4.3.1 - TLS 9094 - 3 partitions"]
                    C["Python Threat Processor"]
                    R["Flask REST API"]
                    D["MongoDB 7.0.48 - TLS 27017"]
                    KV[("Kafka Named Volume")]
                    MV[("MongoDB Named Volume")]

                    K -->|"TLS consumption"| C
                    C -->|"Authenticated TLS"| D
                    C --- R
                    R --> D
                    K --- KV
                    D --- MV
                end

                SSH --> KF
                SSH --> RF
                KF --> K
                RF --> R
            end

            SG --> SSH
        end

        IGW --- RT
        IGW --> SG
    end

    T <-->|"Encrypted SSH over TCP 22"| IGW

    I["Terraform"] -.-> AWS
    A["Makefile and Bash Automation"] -.-> EDGE
    A -.-> EC2

    classDef edge fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef cloud fill:#dcfce7,stroke:#15803d,color:#14532d
    classDef storage fill:#fef3c7,stroke:#d97706,color:#78350f
    classDef security fill:#ede9fe,stroke:#7c3aed,color:#4c1d95

    class P,M,U edge
    class K,C,R,D cloud
    class KV,MV storage
    class T,SSH,SG,KF,RF security
```

The REST API is hosted by the cloud processor application.

Additional editable architecture diagrams are available in:

- [Architecture Documentation](docs/architecture.md)
- [System Architecture Source](docs/system-architecture.mmd)
- [Event Processing Flow Source](docs/event-processing-flow.mmd)

## 3. Technology Stack

| Component | Technology |
|---|---|
| Cloud provider | Amazon Web Services |
| Cloud compute | Amazon EC2 |
| Infrastructure automation | Terraform |
| Edge environment | macOS |
| Container runtime | Docker |
| Container orchestration | Docker Compose |
| Event streaming | Apache Kafka 4.3.1 |
| Database | MongoDB 7.0.48 |
| Application language | Python 3.12 |
| Kafka client | kafka-python 2.2.15 |
| REST API | Flask |
| Monitoring | Prometheus-compatible metrics |
| Secure transport | TLS and SSH |
| Automation | Bash and GNU Make |
| Quantitative visualization | Matplotlib |
| Evidence integrity | SHA-256 |
| Architecture documentation | Mermaid |

## 4. Repository Structure

```text
CA4/
├── apps/
│   ├── producer/
│   └── processor/
├── config/
├── docs/
│   ├── architecture.md
│   ├── system-architecture.mmd
│   └── event-processing-flow.mmd
├── evidence/
│   ├── screenshots/
│   ├── measurements/
│   └── reproducibility/
├── infra/
│   ├── main.tf
│   ├── outputs.tf
│   └── variables.tf
├── reports/
│   ├── figures/
│   ├── resilience-report.md
│   └── resilience-summary.json
├── scripts/
├── security/
├── sites/
│   ├── cloud/
│   └── edge/
├── Makefile
├── README.md
├── RUNBOOK.md
└── IntegrityPacket.md
```

### Directory Responsibilities

| Directory | Purpose |
|---|---|
| apps/ | Producer and processor application source code |
| config/ | Deployment configuration |
| docs/ | Architecture and event-flow documentation |
| evidence/screenshots/ | Visual implementation and validation evidence |
| evidence/measurements/ | Quantitative experimental evidence |
| evidence/reproducibility/ | Shutdown, redeployment and persistence evidence |
| infra/ | Terraform infrastructure configuration |
| reports/ | Quantitative report and generated figures |
| scripts/ | Deployment, security and validation automation |
| security/ | TLS and security-material configuration |
| sites/ | Edge and cloud Docker Compose configuration |

Sensitive runtime files must remain local and must not be included in a public repository or submission archive.

## 5. Infrastructure and Deployment Design

Terraform manages the AWS infrastructure required by the cloud site.

The application deployment uses Docker Compose to manage the following services:

- Apache Kafka.
- MongoDB.
- Cloud threat processor.
- Edge event producer.

The edge producer communicates with Kafka through a secure SSH tunnel.

The REST API is accessed through a separate SSH forwarding port.

Kafka and MongoDB use persistent Docker volumes to retain stored data across application shutdown and redeployment.

The deployment uses a single cloud instance and a single Kafka broker. It is an educational distributed-system implementation rather than a production high-availability cluster.

## 6. Prerequisites

The following prerequisites are required:

- An AWS account with appropriate infrastructure permissions.
- AWS CLI configured locally.
- Terraform.
- Docker Desktop.
- Docker Compose.
- Python 3.
- Bash.
- GNU Make.
- SSH.
- OpenSSL.
- curl.
- lsof.
- Valid SSH credentials.
- Generated TLS certificates and runtime security material.
- Required local configuration files.
- Provisioned AWS cloud infrastructure.
- Docker installed on the cloud instance.

The deployment preflight validates the required tools, configuration files, security material, Docker runtime and cloud connectivity.

Sensitive credentials, private keys, generated secrets and Terraform state must not be committed to a public repository.

## 7. Deployment Instructions

### 7.1 Infrastructure Preparation

The Terraform configuration is located in the `infra/` directory.

Review the infrastructure plan before provisioning resources.

From the repository root:

```bash
make -C CA4 plan
```

Infrastructure provisioning and security-material generation are separate preparation stages.

Refer to the operational runbook for preparation and deployment procedures.

The automated application deployment assumes that the AWS infrastructure and required security material already exist.

### 7.2 Deployment Preflight

```bash
make -C CA4 preflight
```

The preflight validates:

- Required local tools.
- Required deployment files.
- Configuration variables.
- Local Docker runtime.
- Edge Compose configuration.
- SSH private-key availability.
- Client CA certificate validity.
- CA private-key exclusion from runtime files.
- Terraform deployment outputs.
- Cloud SSH connectivity.
- Cloud Docker runtime.

### 7.3 Deployment Dry-Run

```bash
make -C CA4 deploy
```

The default deployment command performs a dry-run.

It displays the planned deployment sequence without executing deployment stages or changing infrastructure.

### 7.4 Execute Application Deployment

```bash
make -C CA4 deploy-execute
```

The deployment orchestrator executes nine stages:

1. Deployment preflight.
2. Secure cloud synchronization.
3. Cloud TLS permission configuration.
4. Cloud data service startup and authenticated readiness.
5. Cloud processor deployment.
6. Secure SSH tunnel establishment.
7. Cross-site REST health validation.
8. Edge producer deployment.
9. End-to-end event verification.

The complete nine-stage deployment was successfully executed during the reproducibility experiment.

## 8. Event Processing Pipeline

The event-processing workflow consists of:

1. Generate a synthetic authentication event.
2. Assign a unique event identifier.
3. Publish the event to Kafka through the secure cross-site connection.
4. Record publication acknowledgment or error.
5. Consume the event using the cloud processor.
6. Evaluate authentication activity.
7. Assign a threat classification.
8. Persist the processed event in MongoDB.
9. Expose the processed record through the REST API.
10. Correlate the event identifier across the pipeline.

```mermaid
flowchart TD

    A["Generate synthetic authentication event"]
    B["Assign unique event ID"]
    C["Publish through secure Kafka connection"]
    D{"Acknowledgment received?"}
    E["Increment successful publication counter"]
    F["Log publishing error with event ID"]
    G["Kafka topic: auth-events"]
    H["Cloud processor consumes event"]
    I["Evaluate authentication activity"]
    J["Assign threat classification"]
    K["Persist event in MongoDB"]
    L["Expose records through REST API"]
    M["Correlate event ID across pipeline"]
    N["Direct MongoDB reconciliation"]

    A --> B --> C
    C --> D
    D -->|"Yes"| E
    D -->|"Error or timeout"| F
    C -->|"Broker accepts event"| G
    G --> H --> I --> J --> K --> L --> M
    F -.->|"Delivery outcome uncertain"| N
    K -.-> N

    classDef normal fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef success fill:#dcfce7,stroke:#15803d,color:#14532d
    classDef warning fill:#fef3c7,stroke:#d97706,color:#78350f

    class A,B,C,G,H,I,J normal
    class E,K,L,M success
    class D,F,N warning
```

Publication acknowledgment timeouts are treated as uncertain delivery outcomes rather than confirmed event loss.

## 9. Kafka Configuration

The Kafka deployment uses the following configuration:

| Parameter | Value |
|---|---|
| Kafka version | 4.3.1 |
| Topic | auth-events |
| Partitions | 3 |
| Replication factor | 1 |
| Minimum in-sync replicas | 1 |
| Consumer group | ca4-threat-processor |
| Internal secure listener | 9094 |
| Cloud forwarded Kafka port | 9095 |
| Local forwarded Kafka port | 19094 |
| Transport security | TLS |

Kafka topic initialization and authenticated broker readiness are integrated into the cloud startup automation.

Consumer offsets are monitored to evaluate whether the processor has caught up with published events.

## 10. MongoDB Configuration

MongoDB provides persistent storage for processed authentication events.

| Parameter | Value |
|---|---|
| MongoDB version | 7.0.48 |
| Database | threat_monitor |
| Collection | security_events |
| Internal port | 27017 |
| Transport security | TLS |
| Database access | Authenticated |
| Application database role | readWrite |
| Persistent storage | Docker named volume |

The MongoDB image is pinned by digest in the deployment configuration.

The application database user is created or validated through automated authenticated initialization.

The database is not directly exposed as a public service.

## 11. Security Architecture

Security controls implemented in the deployment include:

- Restricted AWS network access.
- SSH key-based authentication.
- SSH host-key verification.
- Loopback-bound forwarding ports.
- Kafka TLS communication.
- MongoDB TLS communication.
- MongoDB authentication.
- Restricted application database permissions.
- Non-root producer and processor execution.
- Restricted security-material permissions.
- Explicit file-transfer allowlisting.
- Protected temporary synchronization directories.
- Existing security-material consistency checks.
- Preservation of existing TLS ownership and permissions.
- Exclusion of CA private keys from runtime deployment.
- Exclusion of Terraform state from cloud synchronization.

### 11.1 Application Isolation

The producer and processor applications execute using non-root UID 10001.

Kafka, MongoDB and the processor communicate within the cloud deployment environment.

### 11.2 Secure Synchronization

The cloud synchronization process transfers an explicit allowlist of 14 files through SSH.

Files are extracted into a protected temporary staging directory.

Existing files are compared before installation. Identical files are preserved, and existing security-material differences cause synchronization to abort rather than silently rotate credentials.

Two consecutive synchronization executions verified:

| Validation | Result |
|---|---|
| Files compared per execution | 14 |
| Unchanged files | 14 |
| Updated files | 0 |
| Created files | 0 |
| Security-material consistency | PASS |
| TLS ownership preservation | PASS |
| TLS permission preservation | PASS |
| Temporary staging cleanup | PASS |
| Cloud container runtime preservation | PASS |

### 11.3 Security Validation

The implementation includes automated validation scripts for:

- AWS security configuration.
- Docker isolation.
- MongoDB security.
- Public network isolation.
- TLS security.

Run the centralized security validation using:

```bash
make -C CA4 security
```

Detailed security evidence is maintained in the evidence directories.

## 12. Network Communication

| Service | Port | Access |
|---|---:|---|
| SSH | 22 | Restricted cloud access |
| Kafka internal TLS | 9094 | Cloud deployment network |
| Kafka forwarded listener | 9095 | Cloud loopback |
| Kafka edge forwarding | 19094 | Local loopback |
| MongoDB | 27017 | Cloud deployment network |
| REST API | 8080 | Cloud loopback |
| REST edge forwarding | 18080 | Local loopback |
| Producer metrics | 8000 | Local loopback |

The Kafka and REST forwarding connections are carried through the encrypted SSH tunnel.

MongoDB is accessed by the cloud processor using authenticated TLS communication.

## 13. REST API

The REST API is accessible through the local SSH forwarding connection.

Base URL:

```text
http://127.0.0.1:18080
```

### Available Endpoints

| Endpoint | Description |
|---|---|
| GET /health | Application and MongoDB connectivity status |
| GET /events | Latest 100 processed events |
| GET /alerts | Recent suspicious authentication events |
| GET /metrics | Prometheus-compatible processor metrics |

### Example Requests

```bash
curl --fail http://127.0.0.1:18080/health
```

```bash
curl --fail http://127.0.0.1:18080/events
```

```bash
curl --fail http://127.0.0.1:18080/alerts
```

```bash
curl --fail http://127.0.0.1:18080/metrics
```

### Example Health Response

```json
{
  "kafka_topic": "auth-events",
  "mongodb": "connected",
  "status": "ok"
}
```

The events endpoint returns a limited recent-event window. Historical event persistence is therefore independently verified through direct authenticated MongoDB queries.

## 14. Threat Detection and Event Correlation

The cloud processor evaluates synthetic authentication activity and assigns threat classifications.

Observed classifications include:

- SUSPICIOUS
- POSSIBLE_BRUTE_FORCE

Each authentication event contains a unique event identifier that supports correlation across:

- Producer publication logs.
- Kafka partition and offset information.
- Processor application logs.
- MongoDB records.
- REST API responses.

The end-to-end verification script validates a selected event across these components.

```bash
make -C CA4 verify
```

The generated authentication workload is synthetic and is used for controlled educational testing.

## 15. Monitoring and Observability

The implementation exposes Prometheus-compatible metrics and structured application logs.

The edge producer metrics endpoint is available at:

```text
http://127.0.0.1:8000/metrics
```

Example:

```bash
curl --fail http://127.0.0.1:8000/metrics
```

Producer metrics include:

- events_produced_total
- producer_errors_total

The monitoring and validation workflow includes:

- Publication counter progression.
- Publication error counters.
- Container runtime status.
- Container restart counts.
- Out-of-memory status.
- CPU and memory utilization.
- SSH tunnel health.
- REST application health.
- Kafka consumer lag.
- End-to-end event correlation.

Run centralized system status inspection:

```bash
make -C CA4 status
```

Run live health and publication validation:

```bash
make -C CA4 health
```

## 16. Quantitative Resilience Evaluation

Controlled experiments evaluated the behavior of the distributed application during SSH tunnel interruption and subsequent restoration.

### 16.1 Experimental Methodology

The evaluation included:

- Baseline performance measurement.
- Controlled SSH tunnel interruption.
- Periodic REST availability sampling.
- Producer publication counter measurement.
- Publication error measurement.
- Script-initiated tunnel restoration.
- Post-recovery consumer lag measurement.
- MongoDB persistence validation.
- Individual timed-out event reconciliation.

Two controlled interruption experiments were conducted.

### 16.2 Baseline Results

| Measurement | Observed result |
|---|---:|
| Baseline measurement samples | 30 |
| Successful REST health checks | 30/30 |
| Sampled REST availability | 100% |
| Successful publications | 57 |
| Publication throughput | 0.949 events/sec |

### Baseline Publication Throughput

![Baseline Throughput](reports/figures/baseline-throughput.png)

### Baseline REST Latency

![Baseline REST Latency](reports/figures/baseline-rest-latency.png)

### 16.3 Controlled Recovery Results

| Measurement | Original experiment | Improved experiment |
|---|---:|---:|
| Recovery measurement samples | 30 | 28 |
| Producer publication errors | 5 | 4 |
| Error records containing event IDs | 0/5 | 4/4 |

The improved experiment recorded:

| Measurement | Observed result |
|---|---:|
| Actual controlled failure hold | 30.02 seconds |
| Observed REST outage interval | 32.81 seconds |
| REST recovery after restoration initiation | 2.79 seconds |
| Publication recovery after restoration initiation | 21.44 seconds |
| Post-recovery REST health | PASS |
| Publication recovery | PASS |

### Publication Recovery

![Publication Recovery](reports/figures/recovery-publications.png)

### REST Availability

![REST Availability](reports/figures/recovery-availability.png)

### Publication Errors

![Publication Errors](reports/figures/recovery-errors.png)

### Recovery Comparison

![Recovery Comparison](reports/figures/recovery-comparison.png)

The experiments demonstrate recovery from the tested connectivity interruption.

Differences in recovery timing cannot be attributed solely to the producer logging improvement.

## 17. Engineering Improvement and Event Reconciliation

The original producer recorded publication errors without including the associated event identifier.

This prevented direct event-level reconciliation of the five original timeout errors.

The original experimental source code, logs, metrics and CSV measurements were preserved before the logging improvement.

The producer was then modified to include the event identifier in publication error records.

The improved failure experiment generated four publication timeout errors.

All four error records contained valid, unique event identifiers.

### Error Traceability

![Error Traceability](reports/figures/error-traceability.png)

### Individual Event Reconciliation Results

| Measurement | Result |
|---|---:|
| Timed-out events investigated | 4 |
| Valid unique error event IDs | 4 |
| Events persisted exactly once | 4 |
| Events not found | 0 |
| Events with duplicate records | 0 |
| Single-record persistence rate | 100% |

All four investigated timed-out events were subsequently found in MongoDB exactly once.

This demonstrates that a producer acknowledgment timeout does not necessarily represent event loss.

The result applies to the four investigated events and does not establish system-wide exactly-once delivery or zero data loss.

The original five timed-out events remain individually unconfirmed.

## 18. Deployment Reproducibility and Persistence

A controlled application shutdown and automated redeployment experiment was performed on the existing AWS infrastructure.

### 18.1 Controlled Shutdown

The shutdown automation executes six stages:

1. Stop the edge producer.
2. Verify Kafka consumer lag.
3. Stop the SSH tunnel.
4. Stop the cloud processor.
5. Stop Kafka.
6. Stop MongoDB.

Persistent Docker volumes are retained.

### 18.2 Shutdown Measurements

| Measurement | Observed result |
|---|---:|
| Shutdown duration | 80 seconds |
| Successful shutdown stages | 6/6 |
| Kafka consumer lag before cloud shutdown | 0 |
| Persistent volumes retained | 2/2 |

Kafka consumer offsets immediately before cloud shutdown:

| Partition | Committed offset | Log-end offset | Lag |
|---|---:|---:|---:|
| 0 | 1624 | 1624 | 0 |
| 1 | 1574 | 1574 | 0 |
| 2 | 1675 | 1675 | 0 |
| Total | 4873 | 4873 | 0 |

### 18.3 Container Exit Status

| Container | Exit code | OOMKilled |
|---|---:|---|
| Edge producer | 137 | false |
| Cloud processor | 137 | false |
| Kafka | 143 | false |
| MongoDB | 0 | false |

The producer and processor terminated with exit code 137.

Although both reported OOMKilled as false, the exact termination cause was not independently established.

The shutdown therefore demonstrated successful service termination but did not establish graceful termination for every container.

### 18.4 Automated Redeployment

| Measurement | Observed result |
|---|---:|
| Automated redeployment duration | 67 seconds |
| Successful deployment stages | 9/9 |
| Cross-site REST health | PASS |
| New event publication | PASS |
| Event processing | PASS |
| MongoDB persistence | PASS |
| End-to-end event retrieval | PASS |

The combined shutdown and redeployment command execution duration was 147 seconds.

This excludes the manual verification interval between the two commands and is not a measurement of total service outage duration.

### 18.5 Kafka Offset Continuity

| Partition | Pre-shutdown log-end offset | First post-redeployment publication offset |
|---|---:|---:|
| 0 | 1624 | 1624 |
| 1 | 1574 | 1574 |
| 2 | 1675 | 1675 |

New publications resumed from the previous log-end offsets across all three partitions.

This demonstrates observed Kafka offset continuity following redeployment.

### 18.6 Historical MongoDB Record Persistence

A historical authentication event was selected before shutdown.

After redeployment, the same event was retrieved directly from MongoDB using authenticated TLS communication.

| Validation | Result |
|---|---|
| Matching MongoDB documents | 1 |
| Duplicate matching documents | 0 |
| Original MongoDB document ID | Identical |
| Original event ID | Identical |
| Original timestamp | Identical |
| Username | Identical |
| Source IP | Identical |
| Authentication success value | Identical |
| Failed-attempt count | Identical |
| Threat classification | Identical |
| Complete record equality | PASS |

All eight fields of the selected historical record were identical.

The Kafka and MongoDB persistent volume inventories were also identical before shutdown, after shutdown and after redeployment.

### 18.7 Final Live System Validation

| Measurement | Observed result |
|---|---:|
| Observation duration | 15.15 seconds |
| Initial publication counter | 253 |
| Final publication counter | 268 |
| New successful publications | 15 |
| New publication errors | 0 |
| Observed publication throughput | 0.990 events/sec |
| Consumer group state | Stable |
| End-to-end event validation | PASS |

Final Kafka consumer offsets:

| Partition | Committed offset | Log-end offset | Lag |
|---|---:|---:|---:|
| 0 | 1706 | 1706 | 0 |
| 1 | 1673 | 1673 | 0 |
| 2 | 1775 | 1775 | 0 |
| Total | 5154 | 5154 | 0 |

### 18.8 Reproducibility Evidence

The reproducibility evidence includes:

- Pre-shutdown system health.
- Pre-shutdown producer metrics.
- Historical event correlation.
- Persistent volume inventories.
- Shutdown execution logs.
- Shutdown timestamps and duration.
- Redeployment execution logs.
- Redeployment timestamps and duration.
- Historical event comparison.
- Final live system health.
- Final Kafka consumer lag.
- Consolidated reproducibility summary.
- SHA-256 integrity manifests.

The original audit verified 24 files. That archive is now unavailable; the reconstructed evidence has a separate two-file integrity manifest.

See [Reconstructed Reproducibility Summary](evidence/reproducibility/reproducibility-summary.json).

## 19. Deployment Automation Commands

The Makefile provides centralized access to deployment, monitoring, validation and reporting operations.

Run commands from the CA4 directory, or use `make -C CA4` from the parent repository.

| Command | Purpose |
|---|---|
| make help | Display available commands |
| make preflight | Validate deployment prerequisites |
| make plan | Generate Terraform infrastructure plan |
| make deploy | Safe deployment dry-run |
| make deploy-execute | Execute application deployment |
| make bootstrap | Install cloud Docker runtime |
| make cloud | Deploy cloud services |
| make tunnel | Establish secure SSH tunnel |
| make edge | Deploy edge producer |
| make status | Inspect current system status |
| make health | Validate live system health |
| make verify | Verify end-to-end event correlation |
| make security | Run security validation |
| make audit | Audit quantitative evidence |
| make report | Regenerate quantitative resilience report |
| make tunnel-stop | Stop SSH tunnel |
| make stop | Safe shutdown dry-run |
| make stop-execute | Execute application shutdown |

The final deployment automation audit validated:

| Component | Result |
|---|---:|
| Shell scripts | 36/36 |
| Python source files | 3/3 |
| Makefile targets | 18 |
| Deployment dry-run stages | 9 |
| Shutdown dry-run stages | 6 |

Both deployment and shutdown use safe dry-run defaults.

Actual execution requires explicitly selecting the corresponding execution target.

## 20. Safe Application Shutdown

Preview the shutdown sequence:

```bash
make -C CA4 stop
```

Execute the application shutdown:

```bash
make -C CA4 stop-execute
```

The shutdown automation stops event generation and verifies that Kafka consumer lag is zero before stopping the remaining services.

The shutdown process does not intentionally remove:

- Docker containers.
- Docker images.
- Persistent Docker volumes.
- TLS certificates.
- Security material.
- Experimental evidence.
- AWS infrastructure.

Application shutdown does not terminate the EC2 instance.

AWS infrastructure charges may continue while the instance and associated resources remain provisioned.

Infrastructure cleanup must be performed separately after evidence collection and demonstration requirements are satisfied.

## 21. Evidence and Integrity Verification

Experimental evidence is organized into three main directories.

### 21.1 Screenshot Evidence

```text
evidence/screenshots/
```

This directory contains implementation, deployment, security, resilience and reproducibility screenshots.

The screenshot collection includes numbered evidence and additional letter-suffixed supporting captures.

### 21.2 Quantitative Evidence

```text
evidence/measurements/
```

This directory contains:

- Baseline CSV measurements.
- Original recovery CSV measurements.
- Improved recovery CSV measurements.
- Archived original producer source.
- Structured application logs.
- Publication error records.
- Failed event identifiers.
- MongoDB reconciliation results.
- SHA-256 integrity manifests.

### 21.3 Reproducibility Evidence

```text
evidence/reproducibility/
```

This directory contains controlled shutdown, redeployment, persistence and final runtime verification evidence.

### 21.4 Quantitative Evidence Audit

```bash
make -C CA4 audit
```

### 21.5 Original Experiment Integrity

From the repository root:

```bash
(
  cd CA4/evidence/measurements/original-experiment
  shasum -a 256 -c SHA256SUMS.txt
)
```

### 21.6 Reproducibility Evidence Integrity

```bash
(
  cd CA4/evidence/reproducibility
  shasum -a 256 -c RECONSTRUCTED-SHA256SUMS.txt
)
```

SHA-256 verification establishes consistency with the recorded integrity manifests. It does not independently establish the authenticity of every experimental claim.

Detailed evidence mapping is provided in the [Integrity Packet](IntegrityPacket.md).

## 22. Quantitative Report Reproduction

The quantitative resilience report is generated from preserved experimental measurements and structured evidence.

The report includes seven figures:

1. Baseline publication throughput.
2. Baseline REST latency.
3. Recovery publication progression.
4. Recovery REST availability.
5. Recovery publication errors.
6. Recovery timing comparison.
7. Publication error traceability.

Regenerate the report using:

```bash
make -C CA4 report
```

Alternatively:

```bash
python3 CA4/scripts/generate-resilience-report.py
```

Report generation requires Python and Matplotlib.

Available report files:

- [Quantitative Resilience Report](reports/resilience-report.md)
- [Quantitative Summary](reports/resilience-summary.json)
- [Reconstructed Reproducibility Summary](evidence/reproducibility/reproducibility-summary.json)

## 23. Operational Documentation

The operational runbook describes system preparation, deployment, health monitoring, troubleshooting, recovery, safe shutdown and infrastructure cleanup.

See [RUNBOOK.md](RUNBOOK.md).

The Integrity Packet provides evidence mapping, experimental provenance, validation results and documented limitations.

See [IntegrityPacket.md](IntegrityPacket.md).

## 24. Limitations

The implementation and experimental evaluation have the following limitations:

1. The deployment uses a single AWS cloud instance.

2. Kafka uses one broker with replication factor one and does not provide broker redundancy.

3. Controlled failure experiments simulated SSH tunnel interruption rather than complete EC2, Kafka or MongoDB failure.

4. Tunnel restoration was script-initiated rather than autonomous infrastructure self-healing.

5. Availability and recovery times were sampled observations.

6. Publication throughput is not equivalent to database write throughput.

7. The original five publication timeout errors could not be individually reconciled because their error logs lacked event identifiers.

8. Four successfully reconciled timed-out events do not establish system-wide exactly-once delivery or zero data loss.

9. Two failure experiments are insufficient to establish statistically significant performance improvement.

10. Recovery timing differences cannot be attributed solely to the producer logging modification.

11. Producer and processor containers exited with code 137 during controlled shutdown.

12. Both reported OOMKilled as false, but the exact forced termination cause was not established.

13. In-memory counters reset after application restart.

14. Historical persistence verification independently compared one selected database record.

15. Kafka offset continuity does not independently prove retention of every historical message.

16. Redeployment reused existing AWS infrastructure and security material rather than provisioning a completely fresh environment.

17. Automatic deployment rollback was not implemented.

18. Secure synchronization is not a transactional multi-file installation mechanism.

19. The combined shutdown and redeployment execution duration excludes manual verification time.

20. The REST events endpoint exposes a limited recent-event window rather than arbitrary historical event retrieval.

These limitations define the scope of the demonstrated results and identify opportunities for future improvement.

## 25. Future Improvements

Potential extensions include:

- Multi-broker Kafka deployment.
- Increased Kafka replication factor.
- MongoDB replica-set deployment.
- Graceful application shutdown and signal handling.
- Persistent threat-detection state.
- Automated infrastructure recovery.
- Automated deployment rollback.
- Historical event lookup through the REST API.
- Centralized metrics collection and visualization.
- Expanded workload and failure testing.
- Automated credential rotation.
- More comprehensive event-level data reconciliation.
- Fresh-infrastructure reproducibility testing.

These are proposed improvements and are not claimed as implemented features.

## 26. Conclusion

The CA4 project demonstrates a functioning secure distributed authentication-event monitoring pipeline across local edge and AWS cloud environments.

The implementation combines Terraform infrastructure automation, containerized applications, Kafka event streaming, MongoDB persistent storage, authenticated TLS communication, SSH forwarding, structured logging and REST-based monitoring.

Controlled resilience experiments demonstrated recovery from connectivity interruption and enabled individual reconciliation of four timed-out publication events.

The reproducibility experiment demonstrated successful six-stage application shutdown, nine-stage automated redeployment, Kafka offset continuity, persistent volume retention and complete preservation of the selected historical MongoDB record.

Final live validation demonstrated successful event publication, processing, persistence and retrieval with zero measured consumer lag.

The project provides operational automation, quantitative measurements and preserved experimental evidence while transparently documenting the limitations of the tested deployment.

## Reference Stack Continuity and CA2 Deviations

CA4 extends the authentication-event pipeline selected in
CA0 and subsequently deployed in CA2.

| Component | CA0 / CA2 | CA4 |
|---|---|---|
| Cloud provider | AWS | AWS |
| Event streaming | Kafka 4.3.1 | Kafka 4.3.1 |
| Database | MongoDB 8.0.29 | MongoDB 7.0.48 |
| Applications | Python producer and processor | Same application roles |
| REST framework | Flask | Flask |
| Topic | auth-events | auth-events |
| Database | threat_monitor | threat_monitor |
| Collection | security_events | security_events |
| CA2 orchestration | Amazon EKS / Kubernetes | Docker Compose |
| CA2 application images | Private ECR images | Site-specific application builds |
| Persistent storage | Kubernetes EBS-backed PVCs | Docker named volumes |
| Deployment topology | Cloud-hosted pipeline | Local edge and AWS cloud |

The core reference stack remains unchanged.

CA4 adapts the previous deployment architecture to the
Edge-to-Cloud topology. Docker Compose replaces Kubernetes
orchestration to simplify operation across a local Docker
environment and a single cloud instance.

The MongoDB version changed from 8.0.29 to the validated
7.0.48 deployment image. The image is pinned by digest.
The exact original cause of the version change is not
independently established by the retained evidence.

The CA4 deployment successfully validated authenticated
MongoDB access, application compatibility and persistence
with the selected image.

Application images are built for their respective deployment
environments. Successful deployment demonstrates image
compatibility on the tested hosts, rather than general
multi-architecture registry compatibility.

The topology prioritizes secure cross-site operation and
limited infrastructure usage over production redundancy.

## Secure Connectivity Configuration

The deployment uses SSH local port forwarding.

Equivalent forwarding configuration:

```bash
ssh -N \
  -o StrictHostKeyChecking=yes \
  -o ExitOnForwardFailure=yes \
  -o ServerAliveInterval=15 \
  -o ServerAliveCountMax=3 \
  -L 127.0.0.1:19094:127.0.0.1:9095 \
  -L 127.0.0.1:18080:127.0.0.1:8080 \
  CLOUD_USER@CLOUD_HOST
```

CLOUD_USER and CLOUD_HOST represent the deployed SSH
destination. The actual automation obtains its destination
from Terraform outputs and uses the configured SSH key.

The operational command is:

```bash
make -C CA4 tunnel
```

The AWS VPC uses 10.40.0.0/16 with a public subnet of
10.40.1.0/24 and an Internet Gateway default route.

Inbound SSH is restricted to an authorized IPv4 /32.
Kafka, MongoDB and REST are not intentionally exposed
as public inbound services.

Verify cross-site connectivity:

```bash
curl --fail http://127.0.0.1:18080/health
make -C CA4 verify
```

See [Network Architecture](docs/architecture.md).

## Demo Video

**Video link:** 

The demonstration covers the two-site architecture,
end-to-end event flow, secure REST retrieval, controlled
SSH tunnel interruption and recovery.
