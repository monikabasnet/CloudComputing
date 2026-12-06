#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

echo "===== CA4 CENTRAL CONFIGURATION VALIDATION ====="

python3 - \
  "$EDGE_POD_CIDR" \
  "$EDGE_SERVICE_CIDR" \
  "$CLOUD_POD_CIDR" \
  "$CLOUD_SERVICE_CIDR" \
  "$VPN_EDGE_IP" \
  "$VPN_CLOUD_IP" \
  "$VPN_PREFIX" <<'PY'
import ipaddress
import itertools
import sys

networks = [
    ipaddress.ip_network(value)
    for value in sys.argv[1:5]
]

edge = ipaddress.ip_address(sys.argv[5])
cloud = ipaddress.ip_address(sys.argv[6])

vpn = ipaddress.ip_network(
    f"{edge}/{sys.argv[7]}",
    strict=False
)

assert edge != cloud
assert cloud in vpn

for first, second in itertools.combinations(
    networks + [vpn], 2
):
    assert not first.overlaps(second), (
        f"Overlapping networks: {first}, {second}"
    )

print("Kubernetes network overlap: NONE")
print("VPN subnet overlap: NONE")
print("VPN endpoint addressing: PASS")
PY

echo "===== CLUSTER-WIDE NETWORK VALIDATION ====="

python3 - \
  "$EDGE_CLUSTER_CIDR" \
  "$CLOUD_CLUSTER_CIDR" \
  "$EDGE_POD_CIDR" \
  "$CLOUD_POD_CIDR" \
  "$EDGE_SERVICE_CIDR" \
  "$CLOUD_SERVICE_CIDR" \
  "$VPN_EDGE_IP" \
  "$VPN_PREFIX" <<'PYNET'
import ipaddress
import itertools
import sys

edge, cloud, edge_node, cloud_node, edge_svc, cloud_svc = [
    ipaddress.ip_network(value)
    for value in sys.argv[1:7]
]

vpn = ipaddress.ip_network(
    f"{sys.argv[7]}/{sys.argv[8]}",
    strict=False
)

assert edge_node.subnet_of(edge)
assert cloud_node.subnet_of(cloud)

networks = [edge, cloud, edge_svc, cloud_svc, vpn]

for first, second in itertools.combinations(networks, 2):
    assert not first.overlaps(second), (
        f"Network overlap: {first}, {second}"
    )

print("Edge node subnet membership: PASS")
print("Cloud node subnet membership: PASS")
print("Cluster-wide network overlap: NONE")
print("===== CLUSTER-WIDE NETWORK VALIDATION: PASS =====")
PYNET

test "$FAILURE_DURATION_SECONDS" -gt 0
test "$RECOVERY_TIMEOUT_SECONDS" -gt 0
test "$BASELINE_PROBE_COUNT" -gt 0
test "$POST_RECOVERY_PROBE_COUNT" -gt 0

echo "Configured outage: $FAILURE_DURATION_SECONDS seconds"
echo "Baseline probes: $BASELINE_PROBE_COUNT"
echo "Post-recovery probes: $POST_RECOVERY_PROBE_COUNT"
echo "Recovery timeout: $RECOVERY_TIMEOUT_SECONDS seconds"

echo "===== BASH SYNTAX VALIDATION ====="

for file in "$ROOT"/scripts/*.sh; do
    bash -n "$file"
done

echo "All Bash scripts: PASS"

echo "===== CENTRAL CONFIGURATION VALIDATION: PASS ====="
