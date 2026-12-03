#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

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

MESSAGING="${PROJECT_NAME}_messaging"
DATABASE="${PROJECT_NAME}_database"

KAFKA="${PROJECT_NAME}-kafka-1"
MONGODB="${PROJECT_NAME}-mongodb-1"
PROCESSOR="${PROJECT_NAME}-processor-1"

echo "===== CA4 DOCKER NETWORK ISOLATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== NETWORK CONFIGURATION ====="

sudo docker network inspect \
  "$MESSAGING" "$DATABASE" \
  --format 'Network={{.Name}} Driver={{.Driver}} Internal={{.Internal}}'

test "$(sudo docker network inspect \
  --format '{{.Internal}}' "$DATABASE")" = "true"

echo "Database internal network: PASS"

echo "===== CONTAINER NETWORK MEMBERSHIP ====="

for container in "$KAFKA" "$MONGODB" "$PROCESSOR"; do
  sudo docker inspect \
    --format '{{.Name}}: {{range $name, $network := .NetworkSettings.Networks}}{{$name}} {{end}}' \
    "$container"
done

sudo docker inspect "$KAFKA" "$MONGODB" "$PROCESSOR" |
python3 -c '
import json
import sys

containers = json.load(sys.stdin)
messaging, database = sys.argv[1:3]

expected = [
    {messaging},
    {database},
    {messaging, database}
]

for container, networks in zip(containers, expected):
    actual = set(container["NetworkSettings"]["Networks"])
    if actual != networks:
        raise SystemExit("FAIL: Unexpected network membership")
    print(container["Name"].lstrip("/") + ": PASS")
' "$MESSAGING" "$DATABASE"

KAFKA_IP="$(sudo docker inspect \
  --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' \
  "$KAFKA")"

MONGODB_IP="$(sudo docker inspect \
  --format '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' \
  "$MONGODB")"

echo "===== POSITIVE CONTROL: PROCESSOR CONNECTIVITY ====="

sudo docker exec "$PROCESSOR" python -c '
import socket
import sys

for host, port in [
    ("kafka", int(sys.argv[1])),
    ("mongodb", int(sys.argv[2]))
]:
    with socket.create_connection((host, port), timeout=5):
        print(f"Processor -> {host}:{port}: PASS")
' "$KAFKA_INTERNAL_PORT" "$MONGODB_PORT" </dev/null

echo "===== NEGATIVE CROSS-NETWORK TESTS ====="

PROBE_IMAGE="$(sudo docker inspect \
  --format '{{.Image}}' "$PROCESSOR")"

probe() {
  local network="$1"
  local target="$2"
  local port="$3"
  local label="$4"

  sudo docker run --rm \
    --network "$network" \
    --user 10001:10001 \
    --cap-drop ALL \
    --security-opt no-new-privileges \
    --entrypoint python \
    "$PROBE_IMAGE" -c '
import socket
import sys

host, port, label = sys.argv[1:4]

try:
    with socket.create_connection(
        (host, int(port)), timeout=5
    ):
        raise SystemExit(label + ": REACHABLE - FAIL")

except (TimeoutError, ConnectionRefusedError) as exc:
    print(label + ": " + type(exc).__name__)
    print(label + ": BLOCKED - PASS")

except OSError as exc:
    import errno

    if exc.errno == errno.ENETUNREACH:
        print(label + ": Network is unreachable")
        print(label + ": BLOCKED - PASS")
    else:
        raise SystemExit(
            label + ": INCONCLUSIVE - " + str(exc)
        )
' "$target" "$port" "$label" </dev/null
}

probe "$MESSAGING" "$MONGODB_IP" "$MONGODB_PORT" \
  "Messaging network -> MongoDB"

probe "$DATABASE" "$KAFKA_IP" "$KAFKA_INTERNAL_PORT" \
  "Database network -> Kafka"

echo "===== POST-TEST APPLICATION HEALTH ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${REST_API_PORT}/health" |
python3 -c '
import json
import sys

result = json.load(sys.stdin)

print(json.dumps(result, indent=2))

assert result["status"] == "ok"
assert result["mongodb"] == "connected"

print("Post-test application health: PASS")
'

echo "===== DOCKER NETWORK ISOLATION VALIDATION: PASS ====="

REMOTE
