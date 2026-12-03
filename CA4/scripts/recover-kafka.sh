#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

SSH_OPTIONS=(
  -i "$HOME/.ssh/ca4_ed25519"
  -o IdentitiesOnly=yes
  -o StrictHostKeyChecking=yes
  -o ConnectTimeout=15
)

echo "===== SYNCING CORRECTED KAFKA CONFIGURATION ====="

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" \
  'cat > "$HOME/ca4/sites/cloud/compose.yaml"' \
  < "$ROOT/sites/cloud/compose.yaml"

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail
umask 077

cd "$HOME/ca4"

set -a
source config/ca4.env
source config/secrets.env
source config/cluster.local.env
set +a

export KAFKA_STORE_PASSWORD="$(cat security/runtime/kafka/kafka.credentials)"

export MONGODB_URI="mongodb://${MONGO_APP_USERNAME}:${MONGO_APP_PASSWORD}@${MONGODB_HOST}:${MONGODB_PORT}/${MONGODB_DATABASE}?authSource=${MONGODB_DATABASE}&tls=true&tlsCAFile=/etc/ca4/ca.crt"

compose() {
  sudo --preserve-env=KAFKA_CLUSTER_ID,MONGODB_URI,KAFKA_STORE_PASSWORD \
    docker compose \
    --env-file config/ca4.env \
    -f sites/cloud/compose.yaml "$@"
}

echo "===== CORRECTED COMPOSE VALIDATION ====="

compose config --quiet

echo "Compose configuration: PASS"

echo "===== STARTING CORRECTED KAFKA BROKER ====="

compose up -d --no-deps kafka

echo "===== WAITING FOR KAFKA STARTUP ====="

sleep 20

CONTAINER="${PROJECT_NAME}-kafka-1"

echo "===== KAFKA RUNTIME STATE ====="

sudo docker inspect \
  --format 'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}} RestartCount={{.RestartCount}}' \
  "$CONTAINER"

echo "===== GENERATED TLS CONFIGURATION ====="

sudo docker cp \
  "$CONTAINER:/opt/kafka/config/server.properties" - |
  tar -xO |
  grep -E '^ssl\.(keystore|truststore)\.(location|type)='

echo "===== CLOUD SERVICE STATUS ====="

compose ps -a

if [ "$(sudo docker inspect --format '{{.State.Status}}' "$CONTAINER")" != "running" ]; then
  echo "ERROR: Kafka is not running."
  exit 1
fi

echo "===== KAFKA INITIAL STARTUP CHECK: PASS ====="

REMOTE
