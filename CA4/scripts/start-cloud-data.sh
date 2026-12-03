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

echo "===== CA4 CLOUD DATA SERVICE STARTUP ====="

echo "===== COMPOSE CONFIGURATION CHECK ====="

compose config --quiet

echo "Cloud Compose configuration: PASS"

echo "===== STARTING KAFKA AND MONGODB ====="

compose up -d kafka mongodb

echo "===== INITIAL CONTAINER STATUS ====="

compose ps

echo "===== WAITING FOR DATA CONTAINER STATE ====="

for service in mongodb kafka; do

  CONTAINER="${PROJECT_NAME}-${service}-1"
  READY=0

  for attempt in $(seq 1 30); do

    STATE="$(sudo docker inspect \
      --format '{{.State.Status}}' \
      "$CONTAINER" </dev/null 2>/dev/null || true)"

    if [ "$STATE" = "running" ]; then
      READY=1
      echo "$service container running: PASS"
      break
    fi

    echo "$service startup attempt $attempt/30: WAITING"
    sleep 2

  done

  if [ "$READY" -ne 1 ]; then
    echo "ERROR: $service container startup failed"
    compose ps -a
    exit 1
  fi

done

echo "===== CONTAINER RUNTIME STATUS ====="

compose ps -a

echo "===== CONTAINER RESOURCE USAGE ====="

sudo docker stats --no-stream \
  --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
  $(compose ps -q kafka mongodb)

echo "===== PERSISTENT VOLUME INVENTORY ====="

sudo docker volume ls \
  --filter "label=com.docker.compose.project=$PROJECT_NAME"

echo "===== CLOUD HOST MEMORY ====="

free -h

echo "===== CLOUD DATA CONTAINER STARTUP COMPLETE ====="

REMOTE

echo "===== AUTHENTICATED MONGODB READINESS ====="

bash "$ROOT/scripts/ensure-mongodb-user.sh"

echo "===== KAFKA TLS AND TOPIC READINESS ====="

bash "$ROOT/scripts/ensure-kafka-topic.sh"

echo "===== CLOUD DATA SERVICE READINESS: PASS ====="

echo "===== CA4 CLOUD DATA DEPLOYMENT COMPLETE ====="
