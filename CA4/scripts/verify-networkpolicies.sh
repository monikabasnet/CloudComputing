#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CA4 NETWORK ISOLATION TESTS ====="

MONGO_IP=$(cloud_ssh "sudo k3s kubectl get pod mongodb-0 \
  -n '$APP_NAMESPACE' \
  -o jsonpath='{.status.podIP}'" </dev/null)

test -n "$MONGO_IP"

echo "===== AUTHORIZED PROCESSOR CONNECTIONS ====="

cloud_ssh "sudo k3s kubectl exec \
  deployment/processor -c processor \
  -n '$APP_NAMESPACE' -- python -c '
import socket

for host, port in [
    (\"mongodb\", 27017),
    (\"kafka-0.kafka.ca4.svc.cluster.local\", 9094)
]:
    with socket.create_connection((host, port), timeout=5):
        print(f\"Processor to {host}:{port}: ALLOWED\")
'" </dev/null

echo "===== UNAUTHORIZED CLOUD DATABASE ACCESS ====="

if cloud_ssh "sudo k3s kubectl exec \
  vpn-probe -n '$APP_NAMESPACE' -- \
  nc -z -w 5 '$MONGO_IP' 27017" </dev/null
then
    echo "FAIL: Unauthorized cloud database access"
    exit 1
else
    echo "Cloud probe to MongoDB: connection unsuccessful"
fi

echo "===== UNAUTHORIZED EDGE DATABASE ACCESS ====="

if kubectl --context "$EDGE_CONTEXT" \
    exec vpn-probe -n "$APP_NAMESPACE" -- \
    nc -z -w 5 "$MONGO_IP" 27017
then
    echo "FAIL: Unauthorized edge database access"
    exit 1
else
    echo "Edge probe to MongoDB: connection unsuccessful"
fi

echo "===== UNAUTHORIZED PRODUCER METRICS ACCESS ====="

if kubectl --context "$EDGE_CONTEXT" \
    exec vpn-probe -n "$APP_NAMESPACE" -- \
    wget -T 5 -qO- \
    "http://producer-metrics:$PRODUCER_METRICS_PORT/metrics" \
    >/dev/null
then
    echo "FAIL: Unauthorized producer metrics access"
    exit 1
else
    echo "Edge probe to producer metrics: connection unsuccessful"
fi

echo "===== NETWORK ISOLATION PROBES COMPLETE ====="
