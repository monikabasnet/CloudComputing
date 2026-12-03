# CA4 Architecture Diagrams

## System Architecture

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

## Event Processing Flow

```mermaid
flowchart TD

    A["Generate synthetic authentication event"]
    B["Assign unique event ID"]
    C["Publish event through secure Kafka connection"]
    D{"Acknowledgment received?"}
    E["Increment successful publication counter"]
    F["Log timeout or publishing error with event ID"]
    G["Kafka topic: auth-events"]
    H["Cloud processor consumes event"]
    I["Evaluate authentication activity"]
    J["Assign threat classification"]
    K["Persist event in MongoDB"]
    L["Expose processed records through REST API"]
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

## Network and Security Boundaries

| Component | Configuration |
|---|---|
| AWS VPC | 10.40.0.0/16 |
| AWS public subnet | 10.40.1.0/24 |
| Internet gateway | Terraform-managed |
| Default route | 0.0.0.0/0 via Internet Gateway |
| SSH ingress | TCP 22 from authorized IPv4 /32 |
| Security group egress | All IPv4 traffic |
| Kafka controller | 9093 |
| Kafka internal TLS | 9094 |
| Cloud Kafka forwarding | 127.0.0.1:9095 |
| Edge Kafka forwarding | 127.0.0.1:19094 |
| MongoDB internal port | 27017 |
| Cloud REST forwarding | 127.0.0.1:8080 |
| Edge REST forwarding | 127.0.0.1:18080 |
| Producer metrics | 8000 |

The edge network uses the existing local internet gateway.
Its LAN CIDR is not a fixed deployment parameter.

The deployment uses application-level SSH forwarding,
not routed site-to-site VPN connectivity.

The cloud EC2 instance acts as the SSH forwarding endpoint.
A separate bastion instance is not deployed.

Kafka traffic is protected by TLS and SSH across sites.
REST traffic is HTTP carried inside the encrypted SSH tunnel.
MongoDB uses authenticated TLS within the cloud deployment.

The authorized administrator address is intentionally omitted.
