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

echo "===== CA4 PROCESSOR DEPLOYMENT ====="

echo "===== DEPENDENCY STATE CHECK ====="

for service in kafka mongodb; do
  CONTAINER="${PROJECT_NAME}-${service}-1"

  STATE="$(sudo docker inspect \
    --format '{{.State.Status}}' "$CONTAINER")"

  if [ "$STATE" != "running" ]; then
    echo "ERROR: $service is not running"
    exit 1
  fi

  echo "$service running state: PASS"
done

echo "===== BUILDING PROCESSOR IMAGE ====="

compose build processor

echo "===== STARTING PROCESSOR ====="

compose up -d --no-deps processor

echo "===== WAITING FOR REST API ====="

READY=0

for attempt in $(seq 1 30); do
  if curl --fail --silent \
    --max-time 3 \
    "http://127.0.0.1:${REST_API_PORT}/health" |
    python3 -c '
import json
import sys

result = json.load(sys.stdin)

if (
    result.get("status") != "ok"
    or result.get("mongodb") != "connected"
):
    sys.exit(1)
'; then

    READY=1
    echo "REST health endpoint reachable: PASS"
    break
  fi

  sleep 3
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: REST API readiness failed"
  compose ps -a
  exit 1
fi

echo "===== PROCESSOR NON-ROOT VALIDATION ====="

PROCESSOR_UID="$(compose exec -T processor id -u </dev/null)"

echo "Processor UID: $PROCESSOR_UID"

if [ "$PROCESSOR_UID" != "10001" ]; then
  echo "ERROR: Unexpected processor UID"
  exit 1
fi

echo "Processor non-root execution: PASS"

echo "===== REST ENDPOINT VALIDATION ====="

for endpoint in health events alerts; do

  echo "--- GET /$endpoint ---"

  curl --fail --silent --show-error \
    --max-time 10 \
    "http://127.0.0.1:${REST_API_PORT}/${endpoint}" |
    python3 -m json.tool

  echo "/$endpoint HTTP and JSON validation: PASS"
done

echo "===== CLOUD SERVICE STATUS ====="

compose ps -a

echo "===== CONTAINER RESOURCE USAGE ====="

sudo docker stats --no-stream \
  --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
  $(compose ps -q)

echo "===== PROCESSOR DEPLOYMENT VALIDATION COMPLETE ====="

REMOTE
