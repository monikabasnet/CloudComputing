# CA4 Integrity Packet — CLO7

## CS5287 Cloud Computing | Hybrid Edge–Cloud Threat Monitoring

This packet records the design claims, supporting evidence, assumptions, recovery results and critical evaluation of AI assistance for my individual CA4 implementation. It accompanies the [README](README.md), [Runbook](Runbook.md) and [architecture](docs/architecture.md). Results describe the tested environment, not a guarantee of future availability.

## 1. Design decision and scope

I retained the logical Producer → Kafka → Processor → MongoDB pipeline and migrated its deployment to two independent Kubernetes clusters: local k3d at the edge and K3s on AWS EC2. Edge event generation and centralized cloud processing model a distributed monitoring system. WireGuard connects the sites without introducing a managed service mesh. This is an Edge → Cloud topology implemented using multi-cluster Kubernetes, not a multi-provider cloud deployment.

The edge and cloud node pod networks are `10.42.0.0/24` and `10.52.0.0/24`, respectively, within separate `/16` cluster networks. The WireGuard network is `10.200.0.0/24`. The architecture uses one node per site and Kafka replication factor one; it does not provide high availability.

## 2. Claim–evidence–verification matrix

| ID | Claim | Evidence and verification | Scope / qualification |
|---|---|---|---|
| C1 | Two sites communicate through encrypted WireGuard transport | [VPN and routing automation](scripts/start-vpn.sh); `bash CA4/scripts/verify-vpn.sh`; `bash CA4/scripts/verify-pod-routing.sh`; [deployment preflight](evidence/validation/deployment-automation-preflight.txt) | Bidirectional ping and HTTP tested; not a throughput benchmark |
| C2 | Events traverse the distributed pipeline | [Pipeline evidence](evidence/validation/end-to-end-pipeline.txt); `bash CA4/scripts/verify-pipeline.sh` | Matching event ID, partition, offset and classification; not proof of exactly-once delivery |
| C3 | REST data retrieval is reachable through VPN | [Pipeline verifier](scripts/verify-pipeline.sh), [VPN drill](scripts/vpn-failure-drill.sh) | `/events` retrieves data; `/health` tests availability; HTTP protected by VPN, not independently verified HTTPS or per-client authentication |
| C4 | Application-facing Kafka listeners enforce TLS trust and reject plaintext | [Corrected Kafka test](evidence/validation/post-resume-kafka-tls-corrected.txt) | Edge listener tested with trusted CA, untrusted CA, wrong hostname and plaintext probe; controller listener remains internal plaintext; no claim of mutual TLS |
| C5 | MongoDB requires TLS and authentication | [MongoDB test](evidence/validation/mongodb-tls-enforcement.txt) | Trusted authenticated connection succeeds; untrusted CA and invalid credentials rejected; plaintext attempt unsuccessful |
| C6 | Network access is restricted | [Network isolation](evidence/validation/network-isolation.txt), [Kafka/Loki isolation](evidence/validation/kafka-loki-isolation.txt), [security suite](evidence/validation/final-security-validation.txt) | Authorized processor connections succeed; selected unauthorized probes fail. Connection failure alone does not uniquely establish the enforcement mechanism |
| C7 | Centralized observability operates across sites | [Monitoring targets](evidence/validation/monitoring-targets.txt), [log correlation](evidence/validation/centralized-log-correlation.txt) | Four required scrape targets UP; matching logs observed; not a guarantee of complete log delivery |
| C8 | VPN failure is observable and recovery restores service | [Initial drill](evidence/validation/vpn-failure-drill-initial.txt), [corrected drill](evidence/validation/vpn-failure-drill.txt), [CSV](evidence/validation/vpn-failure-results.csv), [full recovery](evidence/validation/final-recovery-validation.txt) | Controlled outage and sampled REST recovery, not an SLA |
| C9 | Existing environment resumes automatically after EC2 stop/start | [Initial resume](evidence/validation/lifecycle-resume-initial.txt), [corrected resume](evidence/validation/lifecycle-resume-corrected.txt) | One successful corrected end-to-end experiment, 290 seconds including verification |
| C10 | Configuration and deployment automation are repeatable within tested scope | [Deployment validation](evidence/validation/deployment-automation-final.txt), [reproducibility](evidence/validation/final-reproducibility-validation.txt) | 22 equivalent manifests, 52 syntax-validated scripts, 24-stage preview; fresh deployment not tested |
| C11 | Destructive operations are guarded | [Teardown preview](evidence/validation/teardown-preview.txt), [guard test](evidence/validation/teardown-safety-guard.txt) | Preview and rejection tested, permanent cleanup not executed |

## 3. Assumptions and limitations

| Assumption | Consequence / validation boundary |
|---|---|
| One EC2 instance and one edge node remain available outside controlled failures | No node redundancy or failover guarantee |
| Authorized edge public IPv4 remains permitted by AWS ingress | Address changes may require reviewed firewall updates |
| Trusted host key, SSH credentials, TLS material and local Terraform inputs remain available | Recovery depends on protected local material; do not regenerate keys casually |
| Simulated authentication events represent the application workload | Threat labels demonstrate application behavior, not validated real-world detection accuracy |
| Probe intervals and timeouts approximate service availability | First successful probe is an observation, not exact recovery instant |
| Existing persistent volumes survive EC2 stop/start | Successful resume is not a tested backup/restore procedure |
| Default manifest equivalence represents the validated deployment | Alternative settings and clean installation require additional tests |

## 4. Failure experiments and recovery notes

### 4.1 VPN outage

The drill establishes a healthy baseline, disables the edge WireGuard interface, probes cloud `/health`, restores the interface and route, and checks recovery and post-recovery stability. The script registers an EXIT restoration trap; this cannot guarantee recovery if the host or process is forcibly killed.

| Measurement | Initial | Corrected |
|---|---:|---:|
| Configured outage | 75 s | 75 s |
| Failure injection to first successful REST probe | 77 s | 80 s |
| VPN restoration to first successful REST probe | 1 s | 1 s |
| Failed outage probes | 14 | 15 |
| Successful post-recovery probes | 5/5 | 5/5 |

The initial experiment exposed a missing subnet route after interface restoration. Explicit route restoration corrected this. The corrected result was not faster; it improved completeness of recovery. REST success alone was insufficient, so pod routing, pipeline correlation and centralized logging were checked separately. See C8 and the [incident procedure](Runbook.md#5-vpn-failure-drill).

### 4.2 EC2 lifecycle experiment

The initial automated resume restored infrastructure but failed immediate event correlation. Subsequent checks established that application processing recovered. Bounded retries were added, along with conditional logging recovery and a corrected Kafka security probe.

The corrected experiment completed from 22:34:47 to 22:39:37 UTC on December 6, 2026. Total resume and verification duration was 290 seconds. Application verification succeeded on attempt two (20-second check duration); logging succeeded on attempt one. Final verification showed 13/13 application and monitoring workloads ready and 4/4 required Prometheus targets UP. No manual application or Alloy restart was required in that corrected run.

The 290 seconds includes EC2 health checks and validation, and is not exact application downtime. The 20 seconds measures the application recovery check, not total outage. These are individual experimental observations, not statistical guarantees.

## 5. AI assistance and critical evaluation

ChatGPT assisted with shell scripts, configuration refactoring, diagnostic hypotheses, verification logic and documentation. The following records distinguish suggestions from observed results. They are paraphrases of the interaction, not verbatim prompt transcripts.

| AI-assisted suggestion / assumption | Evaluation and observed evidence | Decision and corrective action |
|---|---|---|
| Restoring the VPN interface should restore connectivity | Initial drill revealed missing cloud pod subnet route despite REST recovery | Add explicit route replacement; verify pod routing and application/log correlation |
| Kubernetes readiness is sufficient for immediate application verification | Initial resume failed with no matching event IDs; later fresh events succeeded | Add bounded application-level retries; corrected resume passed on second attempt |
| Exit 137 might indicate producer memory exhaustion; consider increasing limit | Sampled cgroup counters showed zero OOM kills and peak about 41.9 MiB of 256 MiB; Python and SSL imports succeeded | Withhold memory increase; isolate failing stage. Exact SIGKILL cause remains unknown, and sampled counters cannot exclude earlier or external kills |
| A KafkaConsumer plaintext connection is a suitable negative test | Repeated exit 137 occurred during that test, while trusted TLS and certificate rejection succeeded | Replace client initialization with a small Kafka ApiVersions protocol probe |
| Any nonempty response to plaintext indicates failure | Probe returned `15030300020250`, a seven-byte TLS alert with fatal level 2 and description 80 | Correct response parser to recognize fatal TLS alerts, handle fragmented reads and reject unknown responses/timeouts; corrected test and unified suite passed |
| Dynamic latest AMI selection is suitable for the existing infrastructure | Terraform proposed EC2 replacement due to changed AMI | Pin deployed AMI and add prevent_destroy; reviewed plan showed zero creates/deletes and two updates; plan not applied |
| Resume can rely on the previous public IP's known_hosts entry | EC2 restart changed address; strict SSH checking rejected unknown host | Compare trusted host public key before registering new address; retain strict checking; corrected lifecycle passed |
| Ready Alloy deployment implies log ingestion is healthy | Post-resume cloud log count was initially zero | Verify actual cross-site event correlation and conditionally restart cloud Alloy only after repeated failed checks |

### Verification of AI-assisted work

I used actual terminal outputs, live Kubernetes configuration, cgroup diagnostics, Terraform plan inspection, protocol response bytes and repeated functional tests to evaluate recommendations. A PASS marker was accepted only within the scope of the associated test. Initial failures were retained instead of replacing them with successful outputs. The final documentation was AI-assisted and requires my review against the repository before submission.

Reference material for further independent checking (not claimed as previously consulted):

- [WireGuard quick start](https://www.wireguard.com/quickstart/) — interface and peer configuration.
- [Kubernetes NetworkPolicies](https://kubernetes.io/docs/concepts/services-networking/network-policies/) — policy scope and enforcement.
- [Kubernetes probes](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/) — readiness semantics.
- [TLS 1.3 specification, RFC 8446](https://www.rfc-editor.org/rfc/rfc8446#section-6) — alert records and fatal errors.
- [Terraform lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) — destruction protection.

## 6. Evidence integrity and reproducibility

Run from the repository root:

```bash
bash CA4/scripts/verify-reproducibility.sh
git diff --exit-code ca4-compose-ssh-baseline -- CA0 CA1 CA2 CA3
```

The recorded reproducibility validation passed configuration rendering, deployment preview, existing runtime evidence, VPN recovery, EC2 resume and teardown preview. It checks saved evidence markers as well as configuration; it does not rerun all experiments. CA0–CA3 were unchanged in the recorded comparison.

Preserve the initial and corrected logs and CSV files. Before repeating the VPN drill for the demo, copy its existing CSV to a separate protected evidence file because the drill overwrites it. Review screenshots and logs for credentials and identifying infrastructure details before publishing. Keep generated keys, passwords, Terraform state, plans and local variable files excluded from Git. Do not publish raw diagnostic logs without review.

## 7. Outstanding validation and submission review

- Fresh deployment from scratch is untested; deployment guards assume some existing cluster/SSH prerequisites.
- Terraform plan updates were reviewed but not applied.
- Permanent teardown and backup/restore are untested; preview is not equivalent to destruction.
- No independent application-layer HTTPS, individual REST authentication, multi-node failover or exactly-once delivery is claimed.
- Confirm evidence links and screenshot filenames, Mermaid rendering, and external demo permissions before submission.
- Review this packet personally, correct any statement that does not match my work, and add any additional AI assistance or sources actually used.

## 8. Conclusion

The evidence supports a functioning two-site pipeline with encrypted connectivity, tested security controls, centralized observability and recovery from controlled VPN and EC2 interruptions. The engineering corrections demonstrate evidence-based evaluation of AI-assisted recommendations. The documented limitations define the boundary of the claims rather than implying untested capabilities.
