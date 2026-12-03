#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

compose() {
  docker compose \
    --env-file "$ROOT/config/ca4.env" \
    -f "$ROOT/sites/edge/compose.yaml" "$@"
}

echo "===== CA4 EDGE PRODUCER DEPLOYMENT ====="

echo "===== CROSS-SITE CONNECTIVITY CHECK ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${REST_EDGE_PORT}/health" |
  python3 -m json.tool

echo "Cross-site REST connectivity: PASS"

echo "===== EDGE COMPOSE VALIDATION ====="

compose config --quiet

echo "Edge Compose configuration: PASS"

echo "===== BUILDING EDGE PRODUCER IMAGE ====="

compose build producer

echo "===== STARTING EDGE PRODUCER ====="

compose up -d producer

echo "===== WAITING FOR PRODUCER METRICS ====="

READY=0

for attempt in $(seq 1 30); do
  if curl --fail --silent \
    --max-time 3 \
    "http://127.0.0.1:${PRODUCER_METRICS_PORT}/metrics" \
    >/dev/null; then

    READY=1
    echo "Producer metrics endpoint: PASS"
    break
  fi

  sleep 2
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: Producer metrics readiness failed"
  compose ps -a
  compose logs --tail 30 producer
  exit 1
fi

echo "===== PRODUCER RUNTIME STATE ====="

CONTAINER="$(compose ps -q producer)"

test -n "$CONTAINER"

docker inspect \
  --format 'Status={{.State.Status}} OOMKilled={{.State.OOMKilled}} RestartCount={{.RestartCount}}' \
  "$CONTAINER"

test "$(docker inspect \
  --format '{{.State.Status}}' "$CONTAINER")" = "running"

echo "===== PRODUCER NON-ROOT VALIDATION ====="

PRODUCER_UID="$(docker exec "$CONTAINER" id -u </dev/null)"

echo "Producer UID: $PRODUCER_UID"

test "$PRODUCER_UID" = "10001"

echo "Producer non-root execution: PASS"

echo "===== PRODUCER SOURCE FILE ACCESS ====="

docker exec "$CONTAINER" \
  stat -c '%a %u:%g %n' /app/producer.py </dev/null

docker exec "$CONTAINER" \
  sh -c 'test -r /app/producer.py && test ! -w /app/producer.py' \
  </dev/null

echo "Producer source access: PASS"

echo "===== COLLECTING INITIAL PRODUCER ACTIVITY ====="

sleep 15

echo "===== PRODUCER APPLICATION LOGS ====="

compose logs --tail 20 producer

echo "===== PRODUCER METRICS ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${PRODUCER_METRICS_PORT}/metrics" |
  grep -Ei 'producer|kafka|events' || true

echo "===== EDGE CONTAINER STATUS ====="

compose ps -a

echo "===== EDGE RESOURCE USAGE ====="

docker stats --no-stream \
  --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
  "$CONTAINER"

echo "===== EDGE PRODUCER STARTUP CHECK COMPLETE ====="
