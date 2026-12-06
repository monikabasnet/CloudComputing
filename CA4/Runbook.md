# CA4 — Operational Runbook
## CS5287 Cloud Computing | Hybrid Edge–Cloud Threat Monitoring

This runbook accompanies the [README](README.md), [architecture](docs/architecture.md) and [Integrity Packet](IntegrityPacket.md). It describes operation of the existing two-site system, controlled failure testing, recovery and cleanup. Run commands from the `CloudComputing` repository root on the Mac unless stated otherwise.

## Contents

- [1. Operational topology](#1-operational-topology)
- [2. Prerequisites and bring-up](#2-prerequisites-and-bring-up)
- [3. Routine health checks](#3-routine-health-checks)
- [4. REST verification](#4-rest-verification)
- [5. VPN failure drill](#5-vpn-failure-drill)
- [6. Incident response](#6-incident-response)
- [7. EC2 lifecycle recovery](#7-ec2-lifecycle-recovery)
- [8. Security verification](#8-security-verification)
- [9. Teardown and cost management](#9-teardown-and-cost-management)
- [10. Evidence and acceptance criteria](#10-evidence-and-acceptance-criteria)
- [11. Demonstration checklist](#11-demonstration-checklist)
- [12. Limitations](#12-limitations)

## 1. Operational topology

| Site | Responsibilities | Network |
|---|---|---|
| Edge: Mac, Docker, k3d | Producer, Prometheus, Grafana, Alertmanager, Loki, Alloy, VPN probe | Pod subnet 10.42.0.0/24; services 10.43.0.0/16 |
| Cloud: AWS EC2, K3s | Kafka, processor, MongoDB, Kafka Exporter, Alloy, VPN probe | Pod subnet 10.52.0.0/24; services 10.53.0.0/16 |
| WireGuard | Encrypted cross-site transport | 10.200.0.0/24; edge .2, cloud .1; UDP 51820 |

The cluster-wide pod CIDRs are 10.42.0.0/16 and 10.52.0.0/16. The routed node pod subnets are /24. Application namespace: `ca4`; monitoring namespace: `monitoring`.

| Flow | Port | Protection |
|---|---:|---|
| Edge producer to Kafka | 9095 | TLS over VPN |
| Processor to Kafka | 9094 | TLS |
| Processor to MongoDB | 27017 | Authenticated TLS |
| Edge probe to processor REST | 8080 | HTTP over VPN |
| Prometheus to producer | 8000 | Internal HTTP |
| Prometheus to processor/exporter | 8080/9308 | HTTP over VPN |
| Cloud Alloy to edge Loki | 3100 | HTTP over VPN |
| Administrative SSH | 22 | Restricted source, strict host verification |

## 2. Prerequisites and bring-up

Required: Docker Desktop, AWS CLI with authorized profile, Terraform, kubectl, k3d, Python 3, OpenSSL, keytool, WireGuard tools, SSH, ssh-keygen and Git. Keep local Terraform inputs, SSH keys and generated certificates/passwords outside version control. The central settings are in `CA4/config/ca4.env`.

```bash
bash CA4/scripts/preflight.sh
bash CA4/scripts/validate-config.sh
bash CA4/scripts/render-config.sh
bash CA4/scripts/verify-rendered-config.sh
terraform -chdir=CA4/infra fmt -check
terraform -chdir=CA4/infra validate
bash CA4/scripts/deploy.sh --plan
```

### Existing environment (preferred for demonstration)

If EC2 is stopped, start Docker Desktop and run:

```bash
bash CA4/scripts/resume.sh --plan
bash CA4/scripts/resume.sh --execute
```

If already running, use `bash CA4/scripts/deploy.sh --verify-existing`. Do not redeploy a healthy environment.

### Fresh environment (procedure, not runtime-tested)

Prepare authorized AWS access, a compatible pinned Ubuntu AMI, protected `infra/terraform.tfvars.json` with all required variables, and the provisioning/operational SSH keys. Initialize Terraform providers using `terraform -chdir=CA4/infra init`. Review:

```bash
bash CA4/scripts/provision-infrastructure.sh --plan
```

The wrapper generates a saved plan and rejects managed-resource deletion; it never applies the plan. Review all proposed changes locally, including costs and ownership. For an explicitly approved fresh environment only, an operator may apply the reviewed saved plan with `terraform -chdir=CA4/infra apply ca4-provision.tfplan`. Do not apply the existing environment's pending updates merely for demonstration. Establish independently verified SSH host identity and authorized access before deployment.

**Known bootstrap limitation:** `deploy.sh --execute` checks the edge and cloud deployments before running its setup stages. Therefore the edge context, cloud K3s and authenticated SSH must already be available for those checks. Initialize the edge and cloud clusters separately if needed, following the setup scripts and verified SSH prerequisites. A clean-machine deployment has not been demonstrated.

```bash
# Fresh, isolated environment only; do not run on the working deployment.
bash CA4/scripts/deploy.sh --execute --confirm-deployment
```

The 24-stage workflow validates prerequisites, renders configuration, initializes clusters and SSH, creates namespaces, configures WireGuard, deploys probes, validates routing, provisions TLS and Secrets, builds/imports images, deploys Kafka/MongoDB, bootstraps the topic/database user, deploys applications and observability, applies NetworkPolicies and verifies the system. Existing producer/processor deployments are guarded against redeployment. Inspect failures before retrying; do not regenerate existing credentials or delete persistent volumes.

## 3. Routine health checks

```bash
bash CA4/scripts/verify-cloud-host.sh
bash CA4/scripts/verify-vpn.sh
bash CA4/scripts/verify-pod-routing.sh
bash CA4/scripts/verify-pipeline.sh
bash CA4/scripts/verify-centralized-logs.sh
bash CA4/scripts/verify.sh
```

Expected: bidirectional VPN handshake and pod connectivity, matching event IDs/partitions/offsets, fresh centralized log correlation, all required monitoring targets UP and `CA4 UNIFIED SYSTEM VERIFICATION: PASS`.

```bash
bash <<'BASH'
set -euo pipefail
source CA4/scripts/common.sh
kubectl --context "$EDGE_CONTEXT" get nodes
kubectl --context "$EDGE_CONTEXT" get pods -n "$APP_NAMESPACE"
kubectl --context "$EDGE_CONTEXT" get pods -n "$MONITORING_NAMESPACE"
cloud_ssh 'sudo k3s kubectl get nodes' </dev/null
cloud_ssh "sudo k3s kubectl get pods -n '$APP_NAMESPACE'" </dev/null
cloud_ssh "sudo k3s kubectl get pods -n '$MONITORING_NAMESPACE'" </dev/null
BASH
```

When the local Prometheus port-forward is active, inspect `http://localhost:9090/targets`. If needed, start `kubectl --context k3d-ca4-edge -n monitoring port-forward svc/prometheus 9090:9090` in a separate terminal after checking the service name. Required jobs: prometheus, edge-producer, cloud-processor, cloud-kafka. Grafana and Loki provide dashboard and log inspection; keep local forwards bound to localhost.

## 4. REST verification

The processor runs in the cloud application namespace. The `processor-vpn` Service exposes TCP 8080 on the cloud VPN address. Requests originate from the edge probe, not a public Internet endpoint. HTTP is protected by WireGuard; independent HTTPS or REST user authentication is not established by this evidence.

```bash
bash <<'BASH'
set -euo pipefail
source CA4/scripts/load-config.sh
for endpoint in health events; do
  kubectl --context "$EDGE_CONTEXT" exec -n "$APP_NAMESPACE" vpn-probe -- \
    wget -T 10 -qO- "http://$VPN_CLOUD_IP:$REST_API_PORT/$endpoint"
  echo
done
BASH
```

`/health` checks availability; `/events` retrieves processed records. A representative observed event contains `event_id`, `username`, `source_ip`, `success`, `timestamp`, `failed_attempts` and `status` (e.g. `POSSIBLE_BRUTE_FORCE`). Run `verify-pipeline.sh` to correlate records with producer and processor logs. Do not treat a health response alone as proof of data recovery.

## 5. VPN failure drill

**Impact:** intentionally interrupts cross-site traffic. Run only in the CA4 test environment, with Docker Desktop running, laptop awake, EC2 healthy and no concurrent deployment or lifecycle operation.

### Baseline and evidence preservation

```bash
bash CA4/scripts/verify.sh
```

Before a new drill, preserve the original CSV and write new console output to a unique file. The script overwrites `vpn-failure-results.csv`.

```bash
bash -o pipefail -c '
set -eu
D=CA4/evidence/validation
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
cp -p "$D/vpn-failure-results.csv" "$D/vpn-failure-results-before-$STAMP.csv"
bash CA4/scripts/vpn-failure-drill.sh 2>&1 | tee "$D/vpn-drill-$STAMP.txt"
cp -p "$D/vpn-failure-results.csv" "$D/vpn-drill-$STAMP.csv"
'
```

The script performs five baseline probes, disables the edge WireGuard interface, samples `/health` during the configured 75-second outage, restores the interface **and cloud pod route**, waits for REST recovery (configured timeout 180 seconds), and checks five post-recovery probes. An EXIT trap attempts restoration on normal exit or handled interruption; it cannot guarantee recovery after SIGKILL or host failure. Probe duration and interval can extend wall-clock timings.

### Emergency restoration

If the drill fails or is interrupted, restore the route explicitly:

```bash
bash <<'BASH'
set -euo pipefail
source CA4/scripts/common.sh
docker exec "$VPN_GATEWAY_CONTAINER" ip link set "$VPN_INTERFACE" up
docker exec "$VPN_GATEWAY_CONTAINER" ip route replace "$CLOUD_POD_CIDR" dev "$VPN_INTERFACE"
BASH
bash CA4/scripts/verify-vpn.sh
bash CA4/scripts/verify-pod-routing.sh
bash CA4/scripts/recover-pipeline.sh
bash CA4/scripts/recover-logging.sh
bash CA4/scripts/verify.sh
```

If the interface or peer configuration is missing, use `start-vpn.sh` after verifying SSH identity and existing keys. Stop and investigate if any check fails; do not repeatedly inject failure.

### Recorded results

| Measurement | Initial | Corrected |
|---|---:|---:|
| Planned outage | 75 s | 75 s |
| Failure to first successful REST probe | 77 s | 80 s |
| Restoration to first successful REST probe | 1 s | 1 s |
| Failed outage probes | 14 | 15 |
| Successful post-recovery probes | 5/5 | 5/5 |

The initial drill restored REST but exposed a missing subnet route. The corrected drill restored the route and complete cross-site functionality. The corrected experiment was not faster; it demonstrated more complete recovery. These are sampled observations, not exact downtime or availability guarantees.

Evidence: [initial drill](evidence/validation/vpn-failure-drill-initial.txt), [corrected drill](evidence/validation/vpn-failure-drill.txt), [CSV](evidence/validation/vpn-failure-results.csv), [full recovery](evidence/validation/final-recovery-validation.txt).

## 6. Incident response

Record UTC time, symptoms, affected site, commands, results and any configuration changes. Preserve failed outputs separately. Do not expose credentials in logs or screenshots.

| Symptom | Diagnose | Recover / acceptance |
|---|---|---|
| Cross-site REST unavailable | VPN handshake, routes, pod probes, cloud readiness | Restore interface and route; verify REST and pipeline |
| SSH host key unknown after restart | Confirm instance identity and trusted saved host public key | `verify-cloud-host.sh`; never disable strict checking |
| Pods Ready but no matching events | Producer/processor logs, Kafka/MongoDB readiness | `recover-pipeline.sh`; require fresh correlated events |
| Cloud logs absent | Alloy readiness, Loki reachability, VPN route | `recover-logging.sh`; verify fresh cross-site logs |
| Prometheus target DOWN | Target endpoint, service, policy, VPN | Restore connectivity; wait for scrape refresh; all four UP |
| TLS test exits 137 | Container status, cgroup events, unbuffered test output | Run corrected TLS test; do not infer OOM without evidence |
| Terraform proposes replacement | Inspect plan actions and AMI | Stop; preserve pinned AMI and prevent_destroy |

### Application and logging diagnostics

```bash
bash <<'BASH'
set -euo pipefail
source CA4/scripts/common.sh
kubectl --context "$EDGE_CONTEXT" logs deployment/producer -n "$APP_NAMESPACE" --tail=30
cloud_ssh "sudo k3s kubectl logs deployment/processor -n '$APP_NAMESPACE' --tail=30" </dev/null
cloud_ssh "sudo k3s kubectl logs deployment/alloy -n '$MONITORING_NAMESPACE' --tail=30" </dev/null
BASH
```

`recover-pipeline.sh` retries verification every 10 seconds until success or the configured deadline; an individual attempt may extend beyond the deadline. It does not restart workloads. `recover-logging.sh` tries correlation six times, then conditionally restarts cloud Alloy, waits for rollout and tries another six times. This changes the running logging workload only if needed. Check timestamps after recovery to exclude historical-only matches.

If recovery fails, preserve diagnostics, check resource usage and policies, and investigate the specific failing component. Do not delete Kafka/MongoDB volumes or regenerate credentials as a generic recovery action.

## 7. EC2 lifecycle recovery

```bash
bash CA4/scripts/pause.sh --plan
# Intentionally interrupts cloud service:
bash CA4/scripts/pause.sh --execute
# When ready to resume:
bash CA4/scripts/resume.sh --plan
bash CA4/scripts/resume.sh --execute
```

Resume starts the existing instance, waits for AWS health checks, verifies the trusted host identity, preserves existing clusters and gateway, restores VPN, waits for workloads, retries pipeline correlation, recovers logging if necessary, waits 30 seconds for monitoring refresh and runs unified verification. A changed public IP is registered only after matching the trusted host key. If the trusted key is missing or mismatches, stop and independently verify identity; do not blindly accept a scanned key.

| Corrected experiment | Observed result |
|---|---:|
| Total resume and verification | 290 s |
| Pipeline recovery check | 20 s |
| Pipeline attempts | 2 |
| Logging attempts | 1 |
| Ready application/monitoring pods | 13/13 |
| Healthy Prometheus targets | 4/4 |

The first resume experiment failed at immediate event correlation. Bounded retries corrected the assumption that Kubernetes readiness guarantees application readiness. The corrected experiment completed without manual intervention. The 290 seconds includes EC2 startup and verification, not exact downtime.

Evidence: [initial resume](evidence/validation/lifecycle-resume-initial.txt), [corrected resume](evidence/validation/lifecycle-resume-corrected.txt).

## 8. Security verification

```bash
bash CA4/scripts/verify-networkpolicies.sh
bash CA4/scripts/verify-kafka-tls.sh
bash CA4/scripts/verify-mongodb-tls.sh
bash CA4/scripts/verify-security.sh
```

Require trusted TLS and correct hostname, rejection of untrusted certificates and wrong hostname, plaintext Kafka rejection, MongoDB authenticated TLS and invalid credential rejection. The Kafka negative probe recognizes a TLS fatal alert or connection closure/reset; timeout and unknown responses are not accepted as PASS. The original KafkaConsumer test received exit 137; its precise termination cause was not established. Do not weaken TLS or increase resources simply to pass a test.

Evidence: [security suite](evidence/validation/final-security-validation.txt), [corrected Kafka test](evidence/validation/post-resume-kafka-tls-corrected.txt).

## 9. Teardown and cost management

### Reversible pause (recommended before submission)

Use `pause.sh --plan` and `pause.sh --execute` when the cloud is not needed. Preserve Docker volumes, Terraform state, generated keys and evidence. Stopping EC2 reduces compute charges but EBS and other retained resources may still incur charges. Check AWS billing and Free Tier eligibility; do not assume zero cost.

### Permanent cleanup (manual procedure; not tested)

```bash
bash CA4/scripts/teardown.sh --plan
```

The script inventories resources and checks destruction protection. `--execute` is rejected. After assessment and explicit approval, archive evidence and source, securely back up state and credentials, and back up required application data with a verified restore procedure. Review exact CA4 ownership and ensure no shared CA0–CA3 resources are affected. Only then consider removing the named CA4 gateway and edge cluster (`docker rm -f ca4-edge-vpn-gateway`, `k3d cluster delete ca4-edge`); these commands are destructive and must not be run before evidence/data preservation. For AWS, review a Terraform destroy plan in the CA4 state only. The EC2 `prevent_destroy` safeguard intentionally blocks destruction; any change to it requires separate explicit approval and a new reviewed plan. Do not bypass it during routine operation. Verify remaining AWS resources and billing after any approved cleanup. No permanent deletion or backup/restore test is claimed.

Evidence: [teardown preview](evidence/validation/teardown-preview.txt), [safety guard](evidence/validation/teardown-safety-guard.txt).

## 10. Evidence and acceptance criteria

```bash
bash CA4/scripts/verify-reproducibility.sh
```

| Check | Recorded scope |
|---|---|
| Configuration | 22 rendered manifests matched defaults |
| Automation | 52 scripts syntax validated; 24-stage preview |
| Existing runtime | Unified verification passed |
| VPN resilience | Failure observed, REST and full system recovered |
| Lifecycle | Corrected automated resume passed |
| Teardown | Preview and rejection guard passed |
| Previous assignments | CA0–CA3 unchanged |

See [final reproducibility evidence](evidence/validation/final-reproducibility-validation.txt) and [screenshots](evidence/screenshots/). A saved PASS marker is historical evidence, not a substitute for a fresh runtime test. For every incident retain the failure output, corrective action, fresh verification and remaining uncertainty.

## 11. Demonstration checklist

Maximum video duration: four minutes. Use the VPN drill rather than the longer EC2 recovery experiment. Prepare terminals and dashboards before recording; preserve original evidence first.

| Suggested time | Demonstrate |
|---|---|
| 0:00–0:25 | Architecture, two sites and WireGuard |
| 0:25–0:55 | Event correlation and successful `/events` response |
| 0:55–2:50 | VPN drill, failed health probes, restoration and successful probes |
| 2:50–3:40 | Fresh pipeline/log recovery and monitoring |
| 3:40–4:00 | Results, evidence and limitations |

Timing is a suggested recording plan, not a measured drill duration. If editing for length, label cuts/time compression transparently. Upload externally, verify viewing permissions and replace the demo URL placeholder in README.

## 12. Limitations

Both clusters are single-node; Kafka replication factor is one; the cloud relies on one EC2 instance. REST and cross-site observability HTTP rely on VPN encryption. Fresh deployment, permanent teardown and backup/restore are not runtime-tested. Terraform plan updates were reviewed but not applied. Recovery measurements are from controlled experiments, not statistical guarantees. The runbook is based on inspected scripts and recorded results; proposed fresh bring-up and permanent cleanup procedures require separate validation and approval.
