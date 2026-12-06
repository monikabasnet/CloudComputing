#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

run_check() {
    echo
    echo "===== RUNNING: $1 ====="

    bash "$ROOT/scripts/$1" </dev/null
}

echo "===== CA4 UNIFIED SYSTEM VERIFICATION ====="

run_check validate-config.sh
run_check verify-vpn.sh
run_check verify-pod-routing.sh
run_check verify-security.sh

echo "===== EDGE WORKLOAD STATUS ====="

kubectl --context "$EDGE_CONTEXT" \
  get pods -n "$APP_NAMESPACE"

kubectl --context "$EDGE_CONTEXT" \
  get pods -n "$MONITORING_NAMESPACE"

echo "===== CLOUD WORKLOAD STATUS ====="

cloud_ssh "sudo k3s kubectl get pods \
  -n '$APP_NAMESPACE'" </dev/null

cloud_ssh "sudo k3s kubectl get pods \
  -n '$MONITORING_NAMESPACE'" </dev/null

echo "===== PROMETHEUS TARGET VALIDATION ====="

kubectl --context "$EDGE_CONTEXT" \
  exec -n "$MONITORING_NAMESPACE" \
  deployment/prometheus -- \
  wget -qO- \
  "http://127.0.0.1:$PROMETHEUS_PORT/api/v1/targets" |
python3 -c '
import json
import sys

data = json.load(sys.stdin)
assert data["status"] == "success"

expected = {
    "prometheus",
    "edge-producer",
    "cloud-processor",
    "cloud-kafka"
}

healthy = set()

for target in data["data"]["activeTargets"]:
    job = target["labels"]["job"]
    health = target["health"]

    print(job, health.upper())

    if health == "up":
        healthy.add(job)

assert expected <= healthy, "Required monitoring targets unavailable"

print("Required monitoring targets: PASS")
'

echo "===== CA4 UNIFIED SYSTEM VERIFICATION: PASS ====="
