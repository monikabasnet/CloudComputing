#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"
source config/ca4.env

CONTAINER="${PROJECT_NAME}-kafka-1"

echo "===== KAFKA SECURE CLIENT VALIDATION ====="

sudo docker exec -i "$CONTAINER" \
  sh -s -- \
  "$KAFKA_INTERNAL_PORT" \
  "$KAFKA_TOPIC" \
  "$KAFKA_PARTITIONS" \
  "$KAFKA_REPLICATION_FACTOR" <<'CONTAINER_SCRIPT'

set -eu
umask 077

PORT="$1"
TOPIC="$2"
PARTITIONS="$3"
REPLICATION="$4"

CLIENT_CONFIG="$(mktemp /tmp/ca4-client.XXXXXX)"

trap 'rm -f "$CLIENT_CONFIG"' EXIT

STORE_PASSWORD="$(cat /etc/kafka/secrets/kafka.credentials)"

cat > "$CLIENT_CONFIG" <<PROPERTIES
security.protocol=SSL
ssl.truststore.type=PKCS12
ssl.truststore.location=/etc/kafka/secrets/kafka.truststore.p12
ssl.truststore.password=$STORE_PASSWORD
ssl.endpoint.identification.algorithm=https
request.timeout.ms=5000
default.api.timeout.ms=10000
PROPERTIES

unset STORE_PASSWORD

echo "===== KAFKA TLS BROKER READINESS ====="

READY=0

for attempt in $(seq 1 15); do

  if timeout 15s \
    /opt/kafka/bin/kafka-broker-api-versions.sh \
    --bootstrap-server "kafka:$PORT" \
    --command-config "$CLIENT_CONFIG" \
    >/dev/null 2>&1; then

    READY=1

    echo "Kafka TLS broker connectivity: PASS"
    echo "Kafka authenticated transport readiness: PASS"

    break
  fi

  echo "Kafka readiness attempt $attempt/15: WAITING"

  sleep 3
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: Kafka TLS readiness failed"
  exit 1
fi

echo "===== ENSURING KAFKA TOPIC ====="

/opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server "kafka:$PORT" \
  --command-config "$CLIENT_CONFIG" \
  --create \
  --if-not-exists \
  --topic "$TOPIC" \
  --partitions "$PARTITIONS" \
  --replication-factor "$REPLICATION"

echo "===== KAFKA TOPIC DESCRIPTION ====="

DESCRIPTION="$(/opt/kafka/bin/kafka-topics.sh \
  --bootstrap-server "kafka:$PORT" \
  --command-config "$CLIENT_CONFIG" \
  --describe \
  --topic "$TOPIC")"

printf '%s\n' "$DESCRIPTION"

printf '%s\n' "$DESCRIPTION" |
  grep -Eq "PartitionCount:[[:space:]]*${PARTITIONS}([[:space:]]|$)"

printf '%s\n' "$DESCRIPTION" |
  grep -Eq "ReplicationFactor:[[:space:]]*${REPLICATION}([[:space:]]|$)"

echo "Topic partition count: PASS"
echo "Topic replication factor: PASS"

echo "===== KAFKA TLS AND TOPIC VALIDATION COMPLETE ====="

CONTAINER_SCRIPT
REMOTE
