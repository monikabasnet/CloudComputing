# CA4 — Hybrid Edge–Cloud Threat Monitoring System

## CS5287 Cloud Computing

CA4 extends the authentication-event processing system developed in CA0–CA3 into a hybrid Kubernetes architecture spanning a local edge environment and an AWS-hosted cloud environment. The original logical pipeline is preserved:

**Producer → Kafka → Processor → MongoDB**

The Processor exposes a REST API for retrieving processed security events. WireGuard provides encrypted cross-site connectivity, while centralized metrics, logs and alerts support operational visibility and recovery testing.

## Demonstration Video

**Demo video:** [Watch the CA4 system demonstration](DEMO_VIDEO_URL)

> Replace `DEMO_VIDEO_URL` with the externally hosted video URL before submission. Verify viewing permissions using a signed-out browser. Maximum duration: **4 minutes**. Follow the [official submission instructions](https://github.com/madajaju/CS5287/blob/master/doc/assignments/README.md#submission-instructions).

The demonstration must show cross-site event publication and processing, a successful REST request and response, VPN failure injection, observed unavailability, recovery and a successful post-recovery check. Use the VPN drill as the primary video scenario; the 290-second EC2 recovery experiment is supplementary evidence.

**Companion deliverables:** [Architecture documentation](docs/architecture.md), [Operational runbook](Runbook.md), [Integrity Packet](IntegrityPacket.md). The runbook and packet must be completed and linked before submission.

## Implementation at a Glance

| Measurement | Validated result |
|---|---:|
| Independent Kubernetes clusters | 2 |
| Ready application and monitoring pods during final lifecycle verification | 13/13 |
| Required Prometheus targets healthy | 4/4 |
| Parameterized manifest templates | 22 |
| Bash scripts syntax validated | 52 |
| Deployment orchestration preview stages | 24 |
| REST recovery after VPN restoration | 1 s in both trials |
| Corrected EC2 resume and full verification | 290 s |
| CA0–CA3 tracked-file integrity | Unchanged against baseline |

**Validation scope:** Existing-system runtime and recovery were demonstrated. Fresh deployment from scratch and permanent infrastructure destruction were not tested.

## Contents

- [Architecture and event flow](#1-system-architecture)
- [Repository and prerequisites](#3-project-structure)
- [Infrastructure and networking](#5-hybrid-kubernetes-platform)
- [Application components](#8-container-images-and-application-reuse)
- [Configuration and security](#14-central-configuration-management)
- [Observability](#19-prometheus-metrics-collection)
- [Resilience experiments](#23-vpn-failure-and-recovery-experiment)
- [Deployment and operations](#26-automated-deployment)
- [Limitations and evidence](#32-deviations-from-ca0ca3)
- [Assessment coverage and final result](#35-ca4-assessment-coverage)

## Quick Start — Existing Environment

Run commands from the repository root on the Mac. These commands assume the existing CA4 infrastructure, credentials and required local monitoring access are available.

```bash
bash CA4/scripts/preflight.sh
bash CA4/scripts/verify.sh
bash CA4/scripts/verify-reproducibility.sh
```

If EC2 is stopped, use the documented resume procedure in Section 28 first. Do not run Terraform apply, destroy or a fresh deployment against the working demonstration environment.

---

## 1. System Architecture

### Topology choice and rationale

The selected topology is **Edge → Cloud, implemented using two independent Kubernetes clusters**. The edge site is a local Mac running Docker and k3d; the second site is an AWS EC2 instance running K3s. This is a hybrid deployment, not a multi-public-cloud deployment or a stretched Kubernetes control plane.

The edge generates authentication events close to their simulated source, while Kafka, processing and persistent storage are centralized in AWS. Independent clusters provide separate operational boundaries. WireGuard was selected instead of a multi-cluster service mesh because it supplies encrypted IP connectivity and explicit routing with a smaller operational footprint for this single-node-per-site experiment. The trade-off is that routing, endpoint changes and recovery must be managed explicitly. The original CA0 reference pipeline is retained; changes concern deployment, transport, compatibility and operations rather than replacing the application stack.

```mermaid
flowchart TB
    subgraph EDGE["Edge site — macOS / Docker / k3d<br/>Cluster 10.42.0.0/16 · Node pods 10.42.0.0/24<br/>Services 10.43.0.0/16"]
        subgraph EA["Application namespace: ca4"]
            P["Python Producer"]
            EP["VPN probe"]
        end
        subgraph EM["Monitoring namespace"]
            PROM["Prometheus"]
            G["Grafana"]
            A["Alertmanager"]
            EL["Edge Alloy"]
            L["Loki"]
        end
        EG["WireGuard gateway: 10.200.0.2"]
    end
    V["Encrypted WireGuard tunnel<br/>10.200.0.0/24 · UDP 51820"]
    subgraph AWS["Cloud site — AWS EC2 / K3s<br/>Cluster 10.52.0.0/16 · Node pods 10.52.0.0/24<br/>Services 10.53.0.0/16"]
        SG["AWS security group<br/>TCP 22 / UDP 51820 · authorized IPv4 /32"]
        CG["WireGuard endpoint: 10.200.0.1"]
        subgraph CA["Application namespace: ca4"]
            K["Kafka StatefulSet — 3 partitions / RF 1"]
            PR["Python Processor"]
            M[("MongoDB StatefulSet")]
            R["REST and metrics — TCP 8080"]
            CP["VPN probe"]
        end
        subgraph CM["Monitoring namespace"]
            X["Kafka Exporter"]
            CL["Cloud Alloy"]
        end
        KD[("Kafka PVC")]
        MD[("MongoDB PVC")]
    end
    EG <--> V
    V <--> CG
    SG --- CG
    P -->|"TLS 9095 via VPN"| K
    K -->|"Events over TLS 9094"| PR
    PR -->|"Authenticated TLS 27017"| M
    PR --- R
    K --> KD
    M --> MD
    PROM -->|"HTTP metrics 8000"| P
    PROM -->|"HTTP metrics 8080 via VPN"| R
    PROM -->|"HTTP metrics 9308 via VPN"| X
    X -->|"Kafka TLS"| K
    G --> PROM
    G --> L
    PROM --> A
    P -.-> EL
    PR -.-> CL
    EL -->|"HTTP 3100"| L
    CL -->|"HTTP 3100 via VPN"| L
    EP <-->|"Pod routing via VPN"| CP
    CLIENT["REST client with VPN reachability"] -->|"HTTP 8080 via VPN"| R
    TF["Terraform"] -.-> AWS
    B["Bash automation and central configuration"] -.-> EDGE
    B -.-> AWS
```

The cross-site arrows represent logical traffic flows through the WireGuard tunnel, not separate public network connections. Detailed architecture: [architecture.md](docs/architecture.md) and [editable Mermaid source](docs/architecture.mmd).

## 2. Event Flow and Sequence Diagram

```mermaid
sequenceDiagram
    participant E as Edge Producer
    participant K as Cloud Kafka
    participant P as Cloud Processor
    participant M as MongoDB
    participant R as REST Client
    E->>K: Publish auth-events (TLS over VPN)
    P->>K: Consume events (TLS)
    K-->>P: Authentication event
    P->>P: Classify authentication activity
    P->>M: Store processed event (authenticated TLS)
    M-->>P: Database result
    R->>P: Retrieve processed events over VPN
    P->>M: Query stored events
    M-->>P: Records
    P-->>R: REST response
```

Event IDs, Kafka partitions and offsets allow correlation across producer logs, processor logs and stored results.

## 3. Project Structure

```text
CA4/
├── README.md
├── apps/
│   ├── producer/                 # Python application and Dockerfile
│   └── processor/                # Python application and Dockerfile
├── config/
│   ├── ca4.env                   # Central operational settings
│   └── templates/                # Parameterized YAML manifests
├── docs/                         # Architecture and operational documentation
├── evidence/
│   ├── screenshots/              # Visual implementation evidence
│   ├── validation/               # Test output and experiment CSVs
│   └── measurements/
├── infra/                        # Terraform definitions
├── networking/wireguard/         # VPN gateway build and local key generation
├── observability/
│   ├── alertmanager/
│   ├── alloy/
│   ├── grafana/dashboards/
│   ├── kafka-exporter/
│   ├── loki/
│   └── prometheus/
├── reports/                      # Assessment documentation
├── scripts/                      # Deployment, lifecycle and validation
├── security/
│   ├── cert-config/
│   └── networkpolicies/
├── sites/
│   ├── edge/kubernetes/
│   └── cloud/kubernetes/
└── tests/
```

Generated files, local Terraform inputs and sensitive key material are not intended for publication.

## 4. Prerequisites and Technology Versions

Required tools: AWS CLI with an authorized profile, Terraform, Docker Desktop, kubectl, k3d, Python 3, OpenSSL, Java keytool, WireGuard tools, SSH, ssh-keygen and Git.

| Component | Observed configuration |
|---|---|
| Edge platform | macOS, Docker, k3d |
| Cloud platform | Ubuntu on AWS EC2 |
| EC2 instance type | c7i-flex.large |
| AWS region | us-east-2 |
| Kubernetes distribution | K3s v1.36.4+k3s1 |
| VPN probe image | busybox:1.37 |
| Gateway base image | alpine:3.22 |
| PyMongo | 4.15.0 |
| Negotiated Kafka TLS | TLS 1.3 |

Exact Kafka, MongoDB and application image tags are defined in the manifests and Dockerfiles; consult these rather than assuming CA2 versions carry forward.

```bash
bash CA4/scripts/preflight.sh
```

An authorized AWS identity, local Terraform inputs, SSH keys and trusted host identity are required for existing-environment operations. Never publish these local inputs.

## 5. Hybrid Kubernetes Platform

| Setting | Edge | Cloud |
|---|---|---|
| Platform | k3d | K3s on EC2 |
| Nodes | 1 | 1 |
| Application namespace | ca4 | ca4 |
| Monitoring namespace | monitoring | monitoring |
| Cluster pod CIDR | 10.42.0.0/16 | 10.52.0.0/16 |
| Node pod CIDR | 10.42.0.0/24 | 10.52.0.0/24 |
| Service CIDR | 10.43.0.0/16 | 10.53.0.0/16 |

The clusters are independent, not members of one stretched Kubernetes control plane.

![Cloud Kubernetes foundation](evidence/screenshots/01-cloud-kubernetes-foundation.png)

## 6. Terraform Infrastructure

Terraform defines the VPC, subnet, internet gateway, routing, EC2 instance, SSH key pair and security group rules.

Files: [main.tf](infra/main.tf), [variables.tf](infra/variables.tf), [outputs.tf](infra/outputs.tf).

The deployed AMI was pinned after a dynamic AMI lookup proposed instance replacement. The existing WireGuard ingress rule was imported into Terraform state. EC2 `prevent_destroy` is enabled, and the root volume is configured as encrypted gp3 storage.

```bash
terraform -chdir=CA4/infra fmt -check
terraform -chdir=CA4/infra validate
```

The reviewed final plan proposed zero creates, two updates and zero deletes. It was **not applied**. One EC2 update had no visible changed attributes in the inspected plan; the WireGuard update concerned description and tags. This is not a no-change plan.

## 7. WireGuard VPN and Cross-Site Networking

| Setting | Value |
|---|---|
| VPN network | 10.200.0.0/24 |
| Edge endpoint | 10.200.0.2 |
| Cloud endpoint | 10.200.0.1 |
| Transport | UDP 51820 |
| Persistent keepalive | 25 s |

The edge gateway shares the edge node network namespace. Routes connect the two node pod subnets through WireGuard. AWS ingress is restricted to the authorized edge IPv4 source.

```bash
bash CA4/scripts/verify-vpn.sh
bash CA4/scripts/verify-pod-routing.sh
```

### Establishing connectivity

After the clusters, gateway, trusted SSH access and protected WireGuard key pairs are available, configure the tunnel using the repository automation:

```bash
bash CA4/scripts/start-vpn.sh
bash CA4/scripts/verify-vpn.sh
bash CA4/scripts/verify-pod-routing.sh
```

The setup script configures the cloud peer and edge peer, enables IPv4 forwarding, assigns VPN addresses, sets the interface MTU and installs routes. The edge peer uses the current EC2 public endpoint and persistent keepalive. Private keys are read from protected local files, never included in documentation.

| Routing location | Destination | Interface |
|---|---|---|
| Edge gateway | 10.52.0.0/24 | wg-ca4 |
| Cloud host | 10.42.0.0/24 | wg-ca4 |

| Traffic | Destination port | Exposure / protection |
|---|---:|---|
| Administrative SSH | TCP 22 | AWS ingress restricted to authorized IPv4 /32; strict host verification |
| WireGuard | UDP 51820 | AWS ingress restricted to authorized IPv4 /32 |
| Producer to Kafka | TCP 9095 | VPN-facing service; TLS |
| Processor to Kafka | TCP 9094 | Cloud internal TLS |
| Processor to MongoDB | TCP 27017 | Cloud internal authenticated TLS |
| REST and processor metrics | TCP 8080 | VPN-facing HTTP |
| Producer metrics | TCP 8000 | Edge internal HTTP |
| Kafka exporter metrics | TCP 9308 | HTTP over VPN |
| Cloud Alloy to Loki | TCP 3100 | HTTP over VPN |

Only SSH and WireGuard were observed in the AWS inbound security group audit. Application ports are not directly opened to the public Internet by that group. See [VPN setup](scripts/start-vpn.sh), [firewall definitions](infra/main.tf) and [VPN services](sites/cloud/kubernetes/vpn-services.yaml).

Both directions passed ICMP and HTTP connectivity checks. The tested routing scope is the existing single-node pod subnets.

![WireGuard handshake and routing](evidence/screenshots/02-wireguard-vpn-handshake-and-routing.png)

![Cross-site pod connectivity](evidence/screenshots/03-cross-site-kubernetes-pod-connectivity.png)

## 8. Container Images and Application Reuse

The existing Python application logic was reused and packaged for the respective edge and cloud platforms. Build and import automation validates image architecture and transfers the cloud image to the cloud runtime.

Sources: [Producer Dockerfile](apps/producer/Dockerfile), [Processor Dockerfile](apps/processor/Dockerfile), [build script](scripts/build-images.sh), [import script](scripts/import-images.sh).

![Application reuse and image validation](evidence/screenshots/04-ca3-application-reuse-and-image-validation.png)

## 9. Producer

The edge Producer generates simulated authentication events with `event_id`, `username`, `source_ip`, `success` and `timestamp`. It publishes to `auth-events` at the cloud VPN endpoint using TLS on TCP 9095. Metrics are exposed on TCP 8000.

Manifest: [producer-deployment.yaml](sites/edge/kubernetes/producer-deployment.yaml).

## 10. Kafka

| Setting | Value |
|---|---|
| Topic | auth-events |
| Partitions | 3 |
| Replication factor | 1 |
| Internal TLS listener | 9094 |
| Edge TLS listener | 9095 |
| Internal controller listener | 9093, plaintext |
| Kafka PVC request | 2 GiB |

Kafka runs as a StatefulSet. Application-facing listeners use TLS; the controller listener is not claimed to use TLS. Kafka TLS client authentication is not enabled, so TLS does not establish individual client identity.

Files: [StatefulSet](sites/cloud/kubernetes/kafka-statefulset.yaml), [Service](sites/cloud/kubernetes/kafka-service.yaml), [topic bootstrap](scripts/bootstrap-kafka-topic.sh).

## 11. MongoDB and Persistent Storage

MongoDB runs as a cloud StatefulSet with persistent storage, authentication and `requireTLS`. The Processor uses a restricted application database account rather than the administrative account. Kafka and MongoDB persistent volumes are distinct from container writable layers; the EC2 root volume is encrypted. Backup and restore of application data have not been demonstrated.

A MongoDB compatibility failure was encountered and a compatible deployment was subsequently validated.

Files: [MongoDB StatefulSet](sites/cloud/kubernetes/mongodb-statefulset.yaml), [database user bootstrap](scripts/bootstrap-mongodb-user.sh).

![MongoDB compatibility failure](evidence/screenshots/06a-mongodb-kernel-compatibility-failure.png)

![MongoDB compatibility recovery](evidence/screenshots/06b-mongodb-compatibility-recovery.png)

## 12. Processor and Threat Classification

The cloud Processor consumes Kafka events, tracks failed authentication attempts, classifies suspicious activity and stores processed records in MongoDB. Repeated failures can produce the classification `POSSIBLE_BRUTE_FORCE`.

The workload uses a dedicated deployment and RBAC configuration. The implementation also validated non-root execution.

Files: [Processor deployment](sites/cloud/kubernetes/processor-deployment.yaml), [Processor RBAC](sites/cloud/kubernetes/processor-rbac.yaml).

![Processor recovery and non-root validation](evidence/screenshots/07-processor-recovery-and-nonroot-validation.png)

## 13. REST API and End-to-End Pipeline

The Processor exposes HTTP on TCP 8080 through the VPN-facing Service. The validation script correlates producer publication, processor storage and REST retrieval using event IDs, Kafka partition and offset, and threat classification.

```bash
bash CA4/scripts/verify-pipeline.sh
```

### Direct REST verification from the edge

The cloud Processor is exposed through `processor-vpn`, a ClusterIP Service with the WireGuard external IP `10.200.0.1`. The following commands were used from the edge probe, not from an arbitrary Internet client:

```bash
kubectl --context k3d-ca4-edge exec -n ca4 vpn-probe -- \
  wget -T 10 -qO- 'http://10.200.0.1:8080/health'

kubectl --context k3d-ca4-edge exec -n ca4 vpn-probe -- \
  wget -T 10 -qO- 'http://10.200.0.1:8080/events?limit=3' | python3 -m json.tool
```

Observed health response:

```json
{"kafka_topic":"auth-events","mongodb":"connected","status":"ok"}
```

Example event object from the observed REST response array (one record shown):

```json
{
  "event_id": "d4d638c2-d05a-4fae-8a81-3705d1dd94fb",
  "failed_attempts": 35,
  "source_ip": "192.0.2.15",
  "status": "POSSIBLE_BRUTE_FORCE",
  "success": false,
  "timestamp": "2026-12-06T08:14:32.336282+00:00",
  "username": "alice"
}
```

These are simulated authentication events. The `limit` parameter is not claimed to enforce an exact result count. VPN reachability is the demonstrated transport boundary; application-level REST authentication was not verified.

![End-to-end cross-site event correlation](evidence/screenshots/08-end-to-end-cross-site-event-correlation.png)

The REST interface is protected in transit across sites by WireGuard; independent HTTPS and application-level REST authentication are not established by the supplied tests.

---

## 14. Central Configuration Management

[ca4.env](config/ca4.env) centralizes network ranges, ports, image settings, namespaces and experiment parameters. Twenty-two manifest templates are rendered into a generated directory. Default output was compared byte-for-byte against the original manifests.

```bash
bash CA4/scripts/validate-config.sh
bash CA4/scripts/render-config.sh
bash CA4/scripts/verify-rendered-config.sh
```

Validation checks subnet membership, network overlap, undefined configuration references and unresolved placeholders. See [configuration templates](config/templates/).

## 15. Secrets and Certificate Management

TLS material and database passwords are generated locally. Existing certificates and passwords are preserved by the repeatable TLS provisioning helper. Certificate/key consistency and expiry checks are performed before reuse.

Scripts: [ensure-tls.sh](scripts/ensure-tls.sh), [bootstrap-secrets.sh](scripts/bootstrap-secrets.sh), [bootstrap-grafana-secret.sh](scripts/bootstrap-grafana-secret.sh).

Generated private keys, passwords, Terraform state, variable files and saved plans must remain excluded from Git. Cloud K3s Secrets encryption was verified as enabled. A final repository-wide credential audit is required before publication.

![TLS certificates and secret provisioning](evidence/screenshots/05-tls-certificates-and-secret-provisioning.png)

## 16. TLS Security Enforcement

| Test | Observed result |
|---|---|
| Trusted Kafka CA and correct identity | PASS; TLS 1.3 |
| Untrusted Kafka certificate | Rejected |
| Incorrect Kafka hostname | Rejected |
| Plaintext Kafka request | TLS fatal alert; rejected |
| Trusted MongoDB TLS and authorized access | PASS |
| Untrusted MongoDB certificate | Rejected |
| MongoDB plaintext connection | Unsuccessful |
| Invalid MongoDB credentials | Rejected |

```bash
bash CA4/scripts/verify-kafka-tls.sh
bash CA4/scripts/verify-mongodb-tls.sh
```

The corrected Kafka negative test sends a lightweight plaintext ApiVersions request and recognizes a TLS fatal alert rather than interpreting every non-empty response as successful plaintext communication. A timeout or unknown response is not accepted as a successful test.

Evidence: [Kafka corrected test](evidence/validation/post-resume-kafka-tls-corrected.txt), [MongoDB TLS test](evidence/validation/mongodb-tls-enforcement.txt).

## 17. Network Isolation

NetworkPolicies restrict Kafka and MongoDB ingress, Processor and Producer egress, Producer metrics ingress and Loki ingress. Authorized Processor connections to Kafka and MongoDB succeeded. Unauthorized database and metrics probes were unsuccessful. Additional Producer egress and Kafka/Loki isolation checks were performed.

```bash
bash CA4/scripts/verify-networkpolicies.sh
```

Connection failures demonstrate unsuccessful tested paths; they do not alone establish the precise enforcement mechanism for every path.

[NetworkPolicy manifests](security/networkpolicies/)

![Kubernetes network isolation](evidence/screenshots/29-kubernetes-network-isolation.png)

![Producer egress enforcement](evidence/screenshots/30-producer-egress-enforcement.png)

## 18. RBAC and Infrastructure Security

| Control | Implementation |
|---|---|
| AWS ingress | Restricted SSH and WireGuard source IPv4 /32 |
| Cross-site encryption | WireGuard |
| Kafka application transport | TLS with CA and hostname verification |
| Database access | TLS and restricted authenticated user |
| Pod traffic | Kubernetes NetworkPolicies |
| Kubernetes authorization | Processor RBAC manifest |
| Cloud Secrets at rest | K3s encryption enabled |
| EC2 root storage | Encrypted gp3 |
| EC2 metadata | IMDSv2 required in Terraform |
| SSH identity | Strict checking and trusted host-key comparison |
| Accidental destruction | Terraform prevent_destroy and preview-only teardown |

```bash
bash CA4/scripts/verify-security.sh
```

![AWS firewall and Secrets encryption](evidence/screenshots/28-aws-firewall-and-secrets-encryption.png)

---

## 19. Prometheus Metrics Collection

Prometheus runs at the edge and scrapes four required jobs:

| Job | Endpoint |
|---|---|
| prometheus | localhost:9090 |
| edge-producer | Edge Service, TCP 8000 |
| cloud-processor | 10.200.0.1:8080/metrics |
| cloud-kafka | 10.200.0.1:9308 |

The cloud endpoints are reached through WireGuard. All four targets were UP during final verification.

[Prometheus manifest](observability/prometheus/prometheus.yaml)

![Prometheus cross-site targets](evidence/screenshots/10-prometheus-cross-site-targets-up.png)

## 20. Grafana Dashboards and Kafka Consumer Lag

Grafana uses Prometheus and Loki datasources. Dashboards provide application metrics, cross-site operational visibility and Kafka consumer lag. Kafka Exporter runs in the cloud monitoring namespace.

Files: [Grafana configuration](observability/grafana/), [Kafka Exporter](observability/kafka-exporter/).

![Grafana cross-site operations](evidence/screenshots/13-grafana-cross-site-operations-dashboard.png)

![Kafka consumer lag dashboard](evidence/screenshots/15-grafana-kafka-lag-dashboard.png)

## 21. Loki and Alloy Centralized Logging

Alloy collects container logs at both sites. Edge Alloy writes to the local Loki Service; cloud Alloy writes to `10.200.0.2:3100/loki/api/v1/push` through WireGuard. Grafana queries centralized logs through Loki.

```bash
bash CA4/scripts/verify-centralized-logs.sh
```

The verifier correlates event IDs, partitions and offsets across both sites. Fresh timestamps were inspected after EC2 resume to distinguish new processing from historical log matches.

Files: [Alloy](observability/alloy/), [Loki](observability/loki/).

![Centralized cross-site logs](evidence/screenshots/18-grafana-centralized-cross-site-logs.png)

![Cross-site log correlation](evidence/screenshots/19-centralized-cross-site-event-correlation.png)

## 22. Operational Alerting

Prometheus evaluates operational alert rules and sends alerts to Alertmanager. During the controlled VPN outage, cross-site target failures and dashboard disruption were observed.

Files: [alert rules](observability/prometheus/alert-rules.yaml), [Alertmanager](observability/alertmanager/alertmanager.yaml).

![Operational alert rules](evidence/screenshots/20-prometheus-operational-alert-rules.png)

![VPN failure alerts](evidence/screenshots/22-prometheus-vpn-failure-alerts.png)

---

## 23. VPN Failure and Recovery Experiment

**Objective:** Measure REST availability during a controlled WireGuard interruption and verify complete cross-site recovery.

**Method:** Establish five successful baseline probes, inject a VPN failure, restore connectivity and observe recovery followed by five post-recovery probes. The current configured outage is 75 seconds. The initial restoration omitted a required pod-subnet route; the corrected script explicitly restores it.

| Measurement | Initial | Corrected |
|---|---:|---:|
| Failure injection to first successful REST probe | 77 s | 80 s |
| VPN restoration to first successful REST probe | 1 s | 1 s |
| Failed outage probes | 14 | 15 |
| Successful outage probes | 0 | 0 |
| Successful baseline probes | 5/5 | 5/5 |
| Successful post-recovery probes | 5/5 | 5/5 |

The corrected experiment was not faster. Its engineering improvement was complete subnet routing restoration and subsequent pipeline and logging validation. Probe timing measures observed availability, not exact continuous downtime.

![Comparative resilience measurements](evidence/screenshots/27-comparative-resilience-measurements.png)

Evidence: [initial drill](evidence/validation/vpn-failure-drill-initial.txt), [corrected drill](evidence/validation/vpn-failure-drill.txt), [initial CSV](evidence/validation/vpn-failure-results-initial.csv), [corrected CSV](evidence/validation/vpn-failure-results.csv), [complete recovery](evidence/validation/final-recovery-validation.txt).

### Incident response procedure

1. Confirm the baseline using `verify-vpn.sh`, `verify-pod-routing.sh` and `verify-pipeline.sh`.
2. Preserve the existing measurement CSV and logs before repeating the drill (the script rewrites its measurement CSV).
3. Run the controlled failure only when an outage is acceptable:

   ```bash
   bash CA4/scripts/vpn-failure-drill.sh
   ```

4. Observe failed REST probes and monitoring alerts. The drill disables the edge WireGuard interface and restores it together with the cloud pod route. The recovery trap provides best-effort restoration on normal shell exit; it cannot guarantee recovery after a host crash or SIGKILL.
5. If recovery fails, inspect both routes and peer handshakes. With the existing gateway, trusted SSH and keys available, rerun `bash CA4/scripts/start-vpn.sh` to restore tunnel configuration.
6. Confirm fresh events, centralized logs and monitoring after recovery:

   ```bash
   bash CA4/scripts/verify-vpn.sh
   bash CA4/scripts/verify-pod-routing.sh
   bash CA4/scripts/recover-pipeline.sh
   bash CA4/scripts/recover-logging.sh
   bash CA4/scripts/verify.sh
   ```

7. If verification still fails, retain diagnostic evidence and stop rather than repeatedly restarting infrastructure or regenerating credentials.

See the companion runbook for detailed bring-up, incident response and cleanup procedures.

The [failure drill script](scripts/vpn-failure-drill.sh) intentionally interrupts connectivity. Do not run it during an ordinary demonstration without planning for the outage.

## 24. EC2 Lifecycle Recovery Experiment

**Objective:** Demonstrate recovery of the existing environment following an actual EC2 stop/start operation, including secure handling of a changed public IP.

The initial automated resume restored infrastructure but aborted when application event correlation was attempted too early. Subsequent diagnostics identified a separate Kafka plaintext verification failure. Both verification paths were corrected before the second experiment.

| Measurement | Corrected result |
|---|---:|
| Resume start (UTC) | 22:34:47, 6 Dec 2026 |
| Completion (UTC) | 22:39:37, 6 Dec 2026 |
| Total resume and verification | 290 s |
| Application recovery check | 20 s |
| Application verification attempts | 2 |
| Logging recovery attempts | 1 |
| Ready application and monitoring pods | 13/13 |
| Required Prometheus targets UP | 4/4 |

The first application check failed and the bounded retry succeeded. Logging recovered without an Alloy restart during the corrected experiment. The complete workflow finished without manual intervention.

The 290-second result includes EC2 health checks, workload recovery and verification. It is not exact application downtime or a guaranteed recovery-time objective.

Evidence: [initial resume](evidence/validation/lifecycle-resume-initial.txt), [corrected resume](evidence/validation/lifecycle-resume-corrected.txt), [corrected pause](evidence/validation/lifecycle-pause-corrected.txt).

## 25. Engineering Challenges and Corrective Actions

| Challenge | Correction and validation |
|---|---|
| MongoDB compatibility failure | Compatible deployment validated |
| Missing subnet route after VPN restoration | Explicit route restoration; full recovery passed |
| Changed EC2 public IP | Compare trusted host key before registering new address |
| Alloy logging interruption | Bounded retries and conditional cloud Alloy restart |
| Pod readiness preceded application readiness | Bounded pipeline correlation retries; second attempt passed |
| KafkaConsumer plaintext test exited 137 | Isolated failure and replaced client initialization with lightweight protocol probe |
| Non-empty plaintext response misinterpreted | Identified TLS fatal alert and implemented protocol-aware validation |
| Terraform proposed EC2 replacement | Pinned deployed AMI and enabled prevent_destroy |
| Existing WireGuard rule outside Terraform state | Imported existing rule without creating a duplicate |
| Missing Terraform inputs | Recovered existing settings locally and matched original provisioning public key |

The initial memory-exhaustion hypothesis for exit 137 was not supported by the sampled cgroup counters. The producer subsequently showed restarts, and the exact SIGKILL cause remains unconfirmed. The correction avoids the problematic test path; it does not establish the root cause.

---

## 26. Automated Deployment

The deployment orchestrator provides a 24-stage preview covering prerequisites, rendering, cluster setup, namespaces, VPN, TLS and Secrets, images, data workloads, applications, observability, policies and verification.

```bash
bash CA4/scripts/deploy.sh --plan
```

### Bring-up workflow and execution boundary

Run from the repository root on macOS. Configure an authorized AWS profile, review `config/ca4.env`, provide the protected Terraform inputs and original provisioning public key, and establish trusted operational SSH access. Do not copy existing private keys or Terraform state into Git.

```bash
bash CA4/scripts/preflight.sh
bash CA4/scripts/validate-config.sh
bash CA4/scripts/provision-infrastructure.sh --plan
bash CA4/scripts/deploy.sh --plan
```

The infrastructure wrapper is a plan/review step, not an automatic provisioning command. A new environment requires separately reviewed Terraform provisioning and trusted SSH bootstrap before application deployment. Inspect the current `deploy.sh` execution guard and required confirmation before attempting its execution mode; never bypass it on the existing demonstration system. The intended single-entry-point execution is `bash CA4/scripts/deploy.sh --execute` only if the current script permits it and its prerequisites are met. Fresh execution remains untested.

| Stage group | Implementation |
|---|---|
| Cluster initialization | `setup-edge-cluster.sh`, `setup-cloud-cluster.sh`, `create-namespaces.sh` |
| Networking | `setup-edge-gateway.sh`, `start-vpn.sh`, `deploy-vpn-probes.sh` |
| Configuration and security material | `render-config.sh`, `ensure-tls.sh`, `bootstrap-secrets.sh`, `bootstrap-config.sh` |
| Image distribution | `build-images.sh`, `import-images.sh`, `transfer-cloud-image.sh` |
| Data and application | `deploy-cloud-data.sh`, topic/user bootstrap, `deploy-applications.sh` |
| Observability and isolation | `deploy-observability.sh`, `deploy-networkpolicies.sh` |
| Verification | `verify.sh` |

Per-site manifests: [edge](sites/edge/kubernetes/) and [cloud](sites/cloud/kubernetes/). The renderer uses site-specific configuration to generate manifests. Image build/import scripts handle architecture selection and distribution to the separate runtimes; a shared registry is not required by the implemented workflow.

For the existing deployment, use the quick-start verification commands or the resume workflow rather than fresh execution.

See [deploy.sh](scripts/deploy.sh) for current execution modes and prerequisites. The preview and existing-environment validation passed. A fresh deployment execution has not been tested; do not present the preview as a successful fresh deployment.

## 27. Unified System Verification

```bash
bash CA4/scripts/verify.sh
```

This checks central configuration, VPN, pod routing, security, application correlation, centralized logging, workload status and required monitoring targets. Local monitoring access must be available for checks that query localhost.

[Final security evidence](evidence/validation/final-security-validation.txt) · [Post-resume unified verification](evidence/validation/post-resume-unified-verification.txt)

## 28. Pause and Resume Automation

Preview before executing lifecycle operations:

```bash
bash CA4/scripts/pause.sh --plan
bash CA4/scripts/resume.sh --plan
```

**Warning:** The following commands change EC2 runtime state and interrupt cloud service availability. Preserve evidence and avoid running them during active demonstrations.

```bash
bash CA4/scripts/pause.sh --execute
# Later, with Docker Desktop and the required local access available:
bash CA4/scripts/resume.sh --execute
```

Resume waits for EC2 health, verifies the trusted SSH host identity, restores cluster and VPN readiness, checks workloads, retries application verification, recovers logging if necessary and performs unified verification.

A new server or legitimate host-key rotation requires independent trust establishment. Never disable strict host checking to bypass an identity mismatch.

## 29. Safe Teardown and Cost Management

```bash
bash CA4/scripts/teardown.sh --plan
```

Teardown is deliberately preview-only. The destructive execution guard was tested and rejected execution. No EC2 termination, Terraform destroy, cluster deletion or persistent data deletion was performed by this script.

Stopping EC2 when not demonstrating reduces compute usage. EBS and other retained AWS resources can still incur charges. Check AWS billing and applicable Free Tier or credit eligibility; no zero-cost guarantee is made.

### Permanent cleanup boundary

Before permanent cleanup, preserve evidence and securely back up any required data and local state. Review CA4 ownership and the exact Terraform-managed resources; never target CA0–CA3. Stop EC2 using the tested pause script when only temporary cost reduction is required. Permanent removal would require a separately approved CA4-only destruction plan, explicit review of `prevent_destroy`, and deletion of the CA4 gateway and edge cluster. These destructive steps are intentionally not executable through the current teardown wrapper and have not been tested. Do not remove safeguards merely to obtain a successful cleanup claim.

Evidence: [teardown preview](evidence/validation/teardown-preview.txt), [execution safeguard](evidence/validation/teardown-safety-guard.txt).

## 30. Reproducibility Validation

```bash
bash CA4/scripts/verify-reproducibility.sh
```

| Scope | Status |
|---|---|
| Configuration rendering and default equivalence | Verified |
| 52 Bash scripts | Syntax validated |
| 24-stage deployment preview | Verified |
| Existing-system runtime | Live tested |
| VPN failure recovery | Live tested |
| EC2 pause and resume | Live tested |
| Terraform plan | Reviewed, not applied |
| Teardown preview and rejection guard | Verified |
| Fresh deployment from scratch | Not tested |
| Permanent infrastructure destruction | Not tested |

[Final reproducibility validation](evidence/validation/final-reproducibility-validation.txt)

## 31. Operational Troubleshooting

Run these checks from the Mac against the existing environment:

```bash
kubectl --context k3d-ca4-edge get nodes
kubectl --context k3d-ca4-edge get pods -n ca4
kubectl --context k3d-ca4-edge get pods -n monitoring
bash CA4/scripts/verify-vpn.sh
bash CA4/scripts/verify-pod-routing.sh
bash CA4/scripts/verify-pipeline.sh
bash CA4/scripts/verify-centralized-logs.sh
```

| Symptom | First diagnostic action |
|---|---|
| SSH host mismatch | Stop and verify trusted server identity |
| VPN works but pod traffic fails | Inspect subnet routes in both directions |
| Pods ready but no matching events | Inspect recent application logs and allow bounded retries |
| Cloud logs missing | Check VPN, Loki reachability and Alloy status |
| Monitoring targets down | Check VPN, workload readiness and local monitoring access |
| TLS verification interrupted | Inspect process exit, cgroup counters and isolated TLS tests |
| Terraform proposes replacement | Stop; review plan and pinned AMI |

Review diagnostic output for sensitive values before sharing it. Do not regenerate existing keys or passwords as a generic recovery step.

---

## 32. Deviations from CA0–CA3

### Explicit comparison with CA2

| CA2 | CA4 | Rationale |
|---|---|---|
| Amazon EKS, three workers | Local k3d plus EC2 K3s, one node each | Separate edge and cloud sites with a smaller resource footprint |
| Private ECR images | Architecture-aware local builds and image imports | Reachable images across independent runtimes |
| EKS internal service DNS | Internal DNS plus WireGuard-facing services | Cross-site reachability without exposing application ports publicly |
| EBS CSI-backed PVCs | Cloud StatefulSets with persistent storage on the K3s host | Preserve state in the selected single-node platform |
| HPA and throughput experiment | VPN and EC2 failure/recovery experiments | Evaluate multi-site resilience rather than claim CA4 autoscaling |
| CA2 application destroy/redeploy demonstrated | CA4 existing-system recovery demonstrated | Fresh CA4 deployment and permanent teardown remain untested |

CA3 security and observability concepts are retained and adapted to the two-site environment. CA2 versions and scaling results are not presented as CA4 measurements.

CA4 preserves the original application pipeline while changing deployment and operational boundaries.

| Area | CA4 change |
|---|---|
| Deployment | Independent edge and cloud Kubernetes clusters |
| Networking | WireGuard and explicit cross-site pod routing |
| Kafka | Dedicated edge-facing TLS listener |
| Processing and storage | Cloud-hosted Processor and MongoDB |
| Observability | Centralized edge Prometheus, Grafana and Loki with cross-site collection |
| Configuration | Central environment file and parameterized manifests |
| Resilience | Controlled VPN failure and EC2 lifecycle experiments |
| Automation | Deployment preview, unified verification, pause/resume and teardown guard |

The tracked CA0–CA3 files were checked against `ca4-compose-ssh-baseline` and remained unchanged. This comparison does not cover ignored or untracked files.

## 33. Known Limitations and Future Improvements

- Both Kubernetes clusters have one node; the cloud depends on one EC2 instance.
- Kafka replication factor is one and MongoDB is not a demonstrated replica set.
- Kafka application TLS does not provide mutual TLS client authentication; the controller listener is plaintext.
- REST and cross-site observability use HTTP over WireGuard rather than independently verified HTTPS.
- Cloud Secrets encryption does not establish equivalent encryption on the edge or replace an external secret manager.
- Recovery tests use limited controlled trials; no statistically established availability or latency guarantee is claimed.
- Fresh deployment, permanent destruction and backup/restore have not been demonstrated.
- Terraform plan updates remain unapplied; full state convergence has not been established.
- The exact cause of the earlier Kafka verification SIGKILL remains unresolved.

Future work includes replicated data services, multi-node clusters, stronger application identity, HTTPS, backup/restore testing and an isolated clean deployment experiment.

## 34. Evidence Index

The following screenshot names were observed in the repository inventory. Additional screenshots captured later should be copied into `evidence/screenshots/` and reviewed before publication.

| # | Evidence | Demonstrates |
|---|---|---|
| 01 | [Screenshot 01](evidence/screenshots/01-cloud-kubernetes-foundation.png) | Cloud kubernetes foundation |
| 02 | [Screenshot 02](evidence/screenshots/02-wireguard-vpn-handshake-and-routing.png) | Wireguard vpn handshake and routing |
| 03 | [Screenshot 03](evidence/screenshots/03-cross-site-kubernetes-pod-connectivity.png) | Cross site kubernetes pod connectivity |
| 04 | [Screenshot 04](evidence/screenshots/04-ca3-application-reuse-and-image-validation.png) | Ca3 application reuse and image validation |
| 05 | [Screenshot 05](evidence/screenshots/05-tls-certificates-and-secret-provisioning.png) | Tls certificates and secret provisioning |
| 06a | [Screenshot 06a](evidence/screenshots/06a-mongodb-kernel-compatibility-failure.png) | Mongodb kernel compatibility failure |
| 06b | [Screenshot 06b](evidence/screenshots/06b-mongodb-compatibility-recovery.png) | Mongodb compatibility recovery |
| 07 | [Screenshot 07](evidence/screenshots/07-processor-recovery-and-nonroot-validation.png) | Processor recovery and nonroot validation |
| 08 | [Screenshot 08](evidence/screenshots/08-end-to-end-cross-site-event-correlation.png) | End to end cross site event correlation |
| 09 | [Screenshot 09](evidence/screenshots/09-cross-site-application-metrics.png) | Cross site application metrics |
| 10 | [Screenshot 10](evidence/screenshots/10-prometheus-cross-site-targets-up.png) | Prometheus cross site targets up |
| 11 | [Screenshot 11](evidence/screenshots/11-prometheus-cross-site-metric-queries.png) | Prometheus cross site metric queries |
| 12 | [Screenshot 12](evidence/screenshots/12-sensitive-files-git-protection.png) | Sensitive files git protection |
| 13 | [Screenshot 13](evidence/screenshots/13-grafana-cross-site-operations-dashboard.png) | Grafana cross site operations dashboard |
| 14 | [Screenshot 14](evidence/screenshots/14-kafka-consumer-lag-monitoring.png) | Kafka consumer lag monitoring |
| 14a | [Screenshot 14a](evidence/screenshots/14a-automated-monitoring-validation.png) | Automated monitoring validation |
| 15 | [Screenshot 15](evidence/screenshots/15-grafana-kafka-lag-dashboard.png) | Grafana kafka lag dashboard |
| 16 | [Screenshot 16](evidence/screenshots/16-loki-cross-site-connectivity.png) | Loki cross site connectivity |
| 17 | [Screenshot 17](evidence/screenshots/17-alloy-cross-site-log-ingestion.png) | Alloy cross site log ingestion |
| 18 | [Screenshot 18](evidence/screenshots/18-grafana-centralized-cross-site-logs.png) | Grafana centralized cross site logs |
| 19 | [Screenshot 19](evidence/screenshots/19-centralized-cross-site-event-correlation.png) | Centralized cross site event correlation |
| 20 | [Screenshot 20](evidence/screenshots/20-prometheus-operational-alert-rules.png) | Prometheus operational alert rules |
| 21 | [Screenshot 21](evidence/screenshots/21-vpn-failure-injection.png) | Vpn failure injection |
| 22 | [Screenshot 22](evidence/screenshots/22-prometheus-vpn-failure-alerts.png) | Prometheus vpn failure alerts |
| 23 | [Screenshot 23](evidence/screenshots/23-grafana-cross-site-outage.png) | Grafana cross site outage |
| 24 | [Screenshot 24](evidence/screenshots/24-vpn-recovery-measurements.png) | Vpn recovery measurements |
| 24a | [Screenshot 24a](evidence/screenshots/24a-post-failure-subnet-routing-recovery.png) | Post failure subnet routing recovery |
| 25 | [Screenshot 25](evidence/screenshots/25-post-failure-pipeline-recovery.png) | Post failure pipeline recovery |
| 26 | [Screenshot 26](evidence/screenshots/26-automated-full-system-recovery.png) | Automated full system recovery |
| 27 | [Screenshot 27](evidence/screenshots/27-comparative-resilience-measurements.png) | Comparative resilience measurements |
| 28 | [Screenshot 28](evidence/screenshots/28-aws-firewall-and-secrets-encryption.png) | Aws firewall and secrets encryption |
| 29 | [Screenshot 29](evidence/screenshots/29-kubernetes-network-isolation.png) | Kubernetes network isolation |
| 30 | [Screenshot 30](evidence/screenshots/30-producer-egress-enforcement.png) | Producer egress enforcement |

### Additional captured or planned evidence

| Screenshot | Subject |
|---|---|
| 31–36 | Additional security validation; add actual filenames after copying |
| 37 | Unified configuration |
| 38 | Terraform integration |
| 39 | Deployment automation |
| 40a | Automated cloud pause |
| 40b | Automated cloud resume and recovery (`40b-automated-cloud-resume-and-recovery.png`) |
| 41 | Reproducibility validation (`41-reproducibility-validation.png`; capture confirmed, repository placement pending) |

No separate architecture screenshot is required for this README because Mermaid is embedded. Confirm the assignment's evidence requirements independently.

### Key machine-readable evidence

| Evidence | Purpose |
|---|---|
| [Deployment automation](evidence/validation/deployment-automation-final.txt) | Preview, plan and existing-system verification |
| [Security suite](evidence/validation/final-security-validation.txt) | Security and functional checks |
| [VPN experiment CSV](evidence/validation/vpn-failure-results.csv) | Quantitative probe data |
| [Corrected lifecycle](evidence/validation/lifecycle-resume-corrected.txt) | Automated stop/start recovery |
| [Reproducibility](evidence/validation/final-reproducibility-validation.txt) | Consolidated validation scope |

## 35. CA4 Assessment Coverage

The following mapping uses the official CA4 rubric. It identifies evidence and remaining deliverables, not predicted grades.

| Official criterion | Weight | Implementation and evidence | Remaining validation / deliverable |
|---|---:|---|---|
| Design & Architecture | 20% | Sections 1–7; topology rationale, CIDRs, gateways, Mermaid diagrams; screenshots 01–03 | Verify GitHub rendering |
| Connectivity & Security | 15% | Sections 7, 13, 15–18; direct REST requests, VPN routing, TLS and firewall checks; [security suite](evidence/validation/final-security-validation.txt) | REST HTTPS and individual client authentication not established |
| Deployment Automation | 15% | Sections 6, 8, 14, 26–30; [deployment validation](evidence/validation/deployment-automation-final.txt) | Fresh deployment and permanent teardown not tested; Terraform plan not applied |
| Resilience & Runbooks | 25% | Sections 23–25, 28, 31; [VPN measurements](evidence/validation/vpn-failure-results.csv), [lifecycle recovery](evidence/validation/lifecycle-resume-corrected.txt) | Complete companion runbook and failure/recovery video |
| Documentation & Usability | 10% | README, architecture, quick start, evidence index and demo link location | Add external video URL and verify links |
| Integrity Packet (CLO7) | 15% | Sections 25, 30, 33, 36; initial failures, corrections, assumptions and recovery evidence | Complete companion Integrity Packet with source verification |
| **Total** | **100%** | | |

## 36. Integrity Packet and AI Assistance

AI assistance was used during implementation, diagnostic reasoning, script refinement and documentation preparation. Proposed changes were evaluated using actual terminal output and controlled experiments. Initial failures were retained rather than overwritten to conceal unsuccessful attempts.

The Integrity Packet should map engineering claims to evidence, document assumptions and limitations, and critically evaluate AI-generated recommendations. Particularly relevant examples include the unsupported memory-exhaustion hypothesis, the initial incorrect interpretation of a TLS alert, and the distinction between Kubernetes readiness and application-level recovery.

**Integrity Packet:** [IntegrityPacket.md](IntegrityPacket.md) (complete before submission). Include claim-to-evidence mapping, assumptions, AI critique, recovery notes and verification against relevant official documentation. Do not describe a recommendation as independently verified unless that verification was actually performed.

### Final submission checks

- [ ] Replace the demo video placeholder with an externally hosted link; confirm access and duration of at most four minutes.
- [ ] Complete `Runbook.md` and `IntegrityPacket.md` and verify their links.
- [ ] Add remaining screenshots using actual filenames; review screenshots and logs for sensitive information.
- [ ] Verify both Mermaid diagrams render on GitHub and synchronize the architecture source with the README if needed.
- [ ] Audit Git-tracked files and history for credentials, private keys, generated secrets and Terraform state.
- [ ] Confirm all evidence links resolve and CA0–CA3 remain unchanged.
- [ ] Submit according to the official assignment instructions.

The assignment is individual; no separate paper or proposal is required.

## 37. Final Result

CA4 demonstrated a functioning hybrid edge–cloud threat monitoring pipeline with secure cross-site networking, application TLS, centralized metrics and logs, operational alerting and measured recovery from controlled failures.

The corrected lifecycle experiment completed in **290 seconds**, with **13/13 application and monitoring pods ready** and **4/4 required Prometheus targets healthy**. Configuration equivalence, deployment previews and existing-environment recovery were validated. Fresh deployment and permanent destruction remain explicitly untested.

The original logical cloud pipeline remains:

**Producers → Pub/Sub Hub → Processor → Database/Analytics**

CA4 extends this pipeline with hybrid Kubernetes operation, cross-site security, observability and evidence-based lifecycle automation.
