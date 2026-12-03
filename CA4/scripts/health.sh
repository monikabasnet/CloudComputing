#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

PRODUCER="${PROJECT_NAME}-edge-producer-1"
SOCKET="$ROOT/.runtime/tunnel.sock"
TARGET="$CLOUD_USER@$CLOUD_IP"

echo "===== CA4 CENTRALIZED SYSTEM HEALTH ====="

echo "===== VALIDATION TIMESTAMP UTC ====="

date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== EDGE PRODUCER RUNTIME ====="

docker inspect \
  --format 'Status={{.State.Status}} OOMKilled={{.State.OOMKilled}} RestartCount={{.RestartCount}}' \
  "$PRODUCER"

test "$(docker inspect \
  --format '{{.State.Status}}' "$PRODUCER")" = "running"

test "$(docker inspect \
  --format '{{.State.OOMKilled}}' "$PRODUCER")" = "false"

echo "Edge producer running state: PASS"

PRODUCER_UID="$(docker exec "$PRODUCER" id -u </dev/null)"

echo "Producer UID: $PRODUCER_UID"

test "$PRODUCER_UID" = "10001"

echo "Producer non-root execution: PASS"

echo "===== PRODUCER METRICS VALIDATION ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${PRODUCER_METRICS_PORT}/metrics" |
python3 -c '
import math
import sys

metrics = sys.stdin.read().splitlines()

def counter(name, required=True):
    values = []

    for line in metrics:
        if line.startswith(name + "{"):
            values.append(float(line.split()[-1]))

    if required and not values:
        raise SystemExit("Missing required metric: " + name)

    assert all(
        math.isfinite(value) and value >= 0
        for value in values
    )

    return sum(values)

published = counter("events_produced_total")
errors = counter("producer_errors_total", False)

print("Successful publication counter:", int(published))
print("Historical producer error counter:", int(errors))

assert published > 0

print("Producer metrics validation: PASS")
'

echo "===== SSH TUNNEL HEALTH ====="

test -S "$SOCKET"

ssh -S "$SOCKET" -O check "$TARGET"

echo "SSH control connection: PASS"

for port in "$KAFKA_EDGE_PORT" "$REST_EDGE_PORT"; do

  lsof -nP -iTCP:"$port" \
    -sTCP:LISTEN

  echo "Local forwarding port $port: PASS"

done

echo "===== CLOUD SERVICE HEALTH ====="

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -o ConnectTimeout=15 \
  "$TARGET" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"

source config/ca4.env

for service in kafka mongodb processor; do

  CONTAINER="${PROJECT_NAME}-${service}-1"

  echo "--- $service ---"

  sudo docker inspect \
    --format 'Status={{.State.Status}} OOMKilled={{.State.OOMKilled}} RestartCount={{.RestartCount}}' \
    "$CONTAINER" </dev/null

  test "$(sudo docker inspect \
    --format '{{.State.Status}}' \
    "$CONTAINER" </dev/null)" = "running"

  test "$(sudo docker inspect \
    --format '{{.State.OOMKilled}}' \
    "$CONTAINER" </dev/null)" = "false"

  echo "$service runtime state: PASS"

done

echo "===== CLOUD PROCESSOR NON-ROOT VALIDATION ====="

PROCESSOR_UID="$(sudo docker exec \
  "${PROJECT_NAME}-processor-1" id -u </dev/null)"

echo "Processor UID: $PROCESSOR_UID"

test "$PROCESSOR_UID" = "10001"

echo "Processor non-root execution: PASS"

echo "===== CLOUD RESOURCE USAGE ====="

sudo docker stats --no-stream \
  --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
  "${PROJECT_NAME}-kafka-1" \
  "${PROJECT_NAME}-mongodb-1" \
  "${PROJECT_NAME}-processor-1" </dev/null

echo "Cloud runtime validation: PASS"

REMOTE

echo "===== CROSS-SITE REST APPLICATION HEALTH ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${REST_EDGE_PORT}/health" |
python3 -c '
import json
import sys

result = json.load(sys.stdin)

print(json.dumps(result, indent=2))

assert result["status"] == "ok"
assert result["mongodb"] == "connected"
assert result["kafka_topic"] == sys.argv[1]

print("Cross-site REST application health: PASS")
' "$KAFKA_TOPIC"

echo "===== EDGE RESOURCE USAGE ====="

docker stats --no-stream \
  --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}' \
  "$PRODUCER"

echo "===== CA4 CENTRALIZED SYSTEM HEALTH: PASS ====="
