#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

GENERATED="$ROOT/security/generated"
RUNTIME="$ROOT/security/runtime"

echo "===== PREPARING CA4 RUNTIME MATERIAL ====="

mkdir -p \
  "$RUNTIME/kafka" \
  "$RUNTIME/mongodb" \
  "$RUNTIME/client"

chmod 700 \
  "$RUNTIME" \
  "$RUNTIME/kafka" \
  "$RUNTIME/mongodb" \
  "$RUNTIME/client"

install -m 600 \
  "$GENERATED/kafka.keystore.p12" \
  "$RUNTIME/kafka/kafka.keystore.p12"

install -m 600 \
  "$GENERATED/kafka.truststore.p12" \
  "$RUNTIME/kafka/kafka.truststore.p12"

install -m 600 \
  "$GENERATED/kafka.credentials" \
  "$RUNTIME/kafka/kafka.credentials"

install -m 600 \
  "$GENERATED/mongodb.pem" \
  "$RUNTIME/mongodb/mongodb.pem"

install -m 644 \
  "$GENERATED/ca.crt" \
  "$RUNTIME/mongodb/ca.crt"

install -m 644 \
  "$GENERATED/ca.crt" \
  "$RUNTIME/client/ca.crt"

echo "Kafka runtime material: READY"
echo "MongoDB runtime material: READY"
echo "Client CA certificate: READY"

if find "$RUNTIME" -type f -name 'ca.key' | grep -q .; then
  echo "ERROR: CA private key found in runtime directory."
  exit 1
fi

echo "CA private key exclusion: PASS"

# Generate a stable Kafka cluster ID.
CLUSTER_FILE="$ROOT/config/cluster.local.env"

if [ ! -f "$CLUSTER_FILE" ]; then
  python3 - <<'PY' > "$CLUSTER_FILE"
import base64
import uuid

cluster_id = base64.urlsafe_b64encode(
    uuid.uuid4().bytes
).decode().rstrip("=")

print(f"KAFKA_CLUSTER_ID={cluster_id}")
PY

  chmod 600 "$CLUSTER_FILE"
  echo "Kafka cluster ID: GENERATED"
else
  echo "Kafka cluster ID: PRESERVED"
fi

echo "===== RUNTIME PREPARATION COMPLETE ====="
