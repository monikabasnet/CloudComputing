# CA4 — Hybrid Edge–Cloud Threat Monitoring

## 1. Architecture Overview

CA4 migrates the existing threat monitoring application to two
independent Kubernetes environments connected through an encrypted
WireGuard VPN.

The edge environment runs locally using Docker and k3d, while the
cloud environment runs K3s on an AWS EC2 instance.

The architecture separates event generation from cloud-based event
processing and persistent storage, while providing centralized
monitoring, logging and operational alerting.

## 2. System Architecture Diagram

```mermaid
flowchart TB

    subgraph AUTOMATION["Infrastructure and Deployment Automation"]
        TF["Terraform Infrastructure"]
        CONFIG["Central Configuration"]
        SCRIPTS["Bash Deployment and Lifecycle Scripts"]
        TEMPLATES["22 Parameterized Manifest Templates"]

        CONFIG --> TEMPLATES
        CONFIG --> SCRIPTS
        TEMPLATES --> SCRIPTS
    end

    subgraph EDGE["EDGE SITE — Local Mac / Docker / k3d"]
        direction TB

        subgraph EDGE_APP["Application Namespace: ca4"]
            PRODUCER["Python Event Producer"]
            EDGE_PROBE["VPN Connectivity Probe"]
        end

        subgraph EDGE_MON["Monitoring Namespace"]
            PROM["Prometheus"]
            GRAFANA["Grafana"]
            ALERT["Alertmanager"]
            EDGE_ALLOY["Edge Alloy"]
            LOKI["Loki"]

            GRAFANA -->|"PromQL queries"| PROM
            GRAFANA -->|"LogQL queries"| LOKI
            PROM -->|"Operational alerts"| ALERT
            EDGE_ALLOY -->|"Loki HTTP TCP 3100"| LOKI
        end

        PROM -->|"Metrics TCP 8000"| PRODUCER
        PRODUCER -.->|"Container logs"| EDGE_ALLOY

        EDGE_GW["WireGuard Gateway<br/>10.200.0.2"]
    end

    VPN["Encrypted WireGuard Tunnel<br/>10.200.0.0/24<br/>UDP 51820"]

    subgraph AWS["CLOUD SITE — AWS EC2 / K3s"]
        direction TB

        FIREWALL["AWS Security Group<br/>Restricted SSH and WireGuard"]

        CLOUD_GW["WireGuard Endpoint<br/>10.200.0.1"]

        subgraph CLOUD_APP["Application Namespace: ca4"]
            KAFKA["Kafka Broker<br/>3 partitions / RF 1<br/>TLS application listeners"]
            PROCESSOR["Python Threat Processor"]
            MONGO["MongoDB<br/>Persistent Storage"]
            REST["REST API<br/>TCP 8080"]
            CLOUD_PROBE["VPN Connectivity Probe"]

            KAFKA -->|"TLS TCP 9094"| PROCESSOR
            PROCESSOR -->|"Authenticated TLS TCP 27017"| MONGO
            PROCESSOR --- REST
        end

        subgraph CLOUD_MON["Monitoring Namespace"]
            EXPORTER["Kafka Exporter"]
            CLOUD_ALLOY["Cloud Alloy"]
        end

        EXPORTER -->|"Kafka TLS"| KAFKA
        PROCESSOR -.->|"Container logs"| CLOUD_ALLOY
        FIREWALL --- CLOUD_GW
    end

    EDGE_GW <-->|"Encrypted transport"| VPN
    VPN <-->|"Encrypted transport"| CLOUD_GW

    PRODUCER -->|"Kafka TLS TCP 9095 via VPN"| KAFKA

    PROM -->|"HTTP /metrics TCP 8080 via VPN"| REST
    PROM -->|"HTTP metrics TCP 9308 via VPN"| EXPORTER

    CLOUD_ALLOY -->|"Loki HTTP TCP 3100 via VPN"| LOKI

    EDGE_PROBE <-->|"Bidirectional pod routing"| CLOUD_PROBE

    CLIENT["Authorized REST Client"]
    CLIENT -->|"HTTP TCP 8080 via VPN"| REST

    TF -.->|"Provision AWS resources"| AWS
    SCRIPTS -.->|"Deploy and verify"| EDGE
    SCRIPTS -.->|"Deploy and verify"| AWS

    classDef edge fill:#eff6ff,stroke:#2563eb,color:#1e3a8a
    classDef cloud fill:#fff7ed,stroke:#ea580c,color:#7c2d12
    classDef vpn fill:#ccfbf1,stroke:#0f766e,color:#134e4a
    classDef automation fill:#f1f5f9,stroke:#64748b,color:#334155

    class PRODUCER,EDGE_PROBE,PROM,GRAFANA,ALERT,EDGE_ALLOY,LOKI edge
    class KAFKA,PROCESSOR,MONGO,REST,CLOUD_PROBE,EXPORTER,CLOUD_ALLOY,FIREWALL cloud
    class EDGE_GW,CLOUD_GW,VPN vpn
    class TF,CONFIG,SCRIPTS,TEMPLATES automation
```

## 3. Network Architecture

| Network | CIDR |
|---|---|
| Edge Kubernetes cluster | 10.42.0.0/16 |
| Edge node pod subnet | 10.42.0.0/24 |
| Edge service network | 10.43.0.0/16 |
| Cloud Kubernetes cluster | 10.52.0.0/16 |
| Cloud node pod subnet | 10.52.0.0/24 |
| Cloud service network | 10.53.0.0/16 |
| WireGuard VPN | 10.200.0.0/24 |

## 4. Application Data Flow

1. The edge producer generates simulated authentication events.
2. Events are published to cloud Kafka using TLS over WireGuard.
3. The cloud processor consumes and classifies authentication events.
4. Processed events are stored in MongoDB using authenticated TLS.
5. The REST API provides access to processed threat events over VPN.
6. Event IDs, Kafka partitions and offsets support end-to-end
   correlation.

## 5. Observability Architecture

Prometheus runs at the edge and collects metrics from the local
producer, cloud processor and cloud Kafka Exporter.

Grafana provides centralized visualization of application metrics,
Kafka consumer lag and operational logs.

Alloy collects container logs at both sites and forwards them to
the edge Loki instance. Cloud log ingestion traverses WireGuard.

Alertmanager receives operational alerts from Prometheus.

## 6. Security Architecture

- Restricted AWS security group ingress.
- Encrypted WireGuard cross-site transport.
- TLS-protected Kafka application listeners.
- Authenticated TLS connections to MongoDB.
- Kubernetes NetworkPolicies.
- Kubernetes role-based access control.
- Cloud Kubernetes Secrets encryption at rest.
- Strict SSH host identity verification.
- Encrypted EC2 root storage.
- Git-excluded generated credentials and Terraform state.

## 7. Infrastructure and Automation

Terraform defines the AWS infrastructure.

Central configuration and 22 parameterized manifest templates
support repeatable configuration generation.

Bash scripts provide deployment orchestration, verification,
failure testing, lifecycle recovery and safe teardown previews.

## 8. Architecture Limitations

- Both Kubernetes clusters use a single-node architecture.
- Kafka uses three partitions and a replication factor of one.
- Cloud availability depends on one EC2 instance.
- The Kafka controller listener uses internal plaintext transport.
- REST and cross-site observability traffic use HTTP protected
  by WireGuard rather than independently verified HTTPS.
- Existing-system recovery has been demonstrated.
- Fresh deployment from scratch has not been tested.
- Permanent infrastructure destruction has not been tested.
