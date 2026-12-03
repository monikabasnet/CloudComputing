#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

SSH_OPTIONS=(
  -i "$HOME/.ssh/ca4_ed25519"
  -o IdentitiesOnly=yes
  -o StrictHostKeyChecking=yes
  -o ConnectTimeout=15
)

BASE_URL="http://127.0.0.1:${REST_EDGE_PORT}"

PRODUCER="${PROJECT_NAME}-edge-producer-1"
PROCESSOR="${PROJECT_NAME}-processor-1"
MONGODB="${PROJECT_NAME}-mongodb-1"

echo "===== CA4 END-TO-END EVENT CORRELATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== EDGE PRODUCER ACKNOWLEDGMENT ====="

EVENT_JSON="$(
  docker logs --tail 100 "$PRODUCER" 2>&1 |
  python3 -c '
import json
import sys

matches = []

for line in sys.stdin:
    try:
        record = json.loads(line)
    except ValueError:
        continue

    if record.get("message") == "Event published successfully":
        matches.append(record)

if not matches:
    raise SystemExit("FAIL: No acknowledged event found")

print(json.dumps(matches[-1]))
'
)"

EVENT_ID="$(
  printf '%s\n' "$EVENT_JSON" |
  python3 -c '
import json
import sys
import uuid

record = json.load(sys.stdin)
print(uuid.UUID(record["event_id"]))
'
)"

printf '%s\n' "$EVENT_JSON" | python3 -m json.tool

echo "Selected event ID: $EVENT_ID"
echo "Producer Kafka acknowledgment: PASS"

echo "===== CLOUD PROCESSOR EVENT CORRELATION ====="

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" \
  bash -s -- "$EVENT_ID" "$PROCESSOR" "$MONGODB" <<'REMOTE'

set -euo pipefail

EVENT_ID="$1"
PROCESSOR="$2"
MONGODB="$3"

FOUND=0

for attempt in $(seq 1 10); do
  MATCH="$(
    sudo docker logs --tail 500 "$PROCESSOR" 2>&1 |
    grep -F "$EVENT_ID" || true
  )"

  if [ -n "$MATCH" ]; then
    printf '%s\n' "$MATCH"
    FOUND=1
    break
  fi

  sleep 2
done

test "$FOUND" = "1" || {
  echo "FAIL: Event ID not found in processor logs"
  exit 1
}

echo "Processor event ID correlation: PASS"

echo "===== DIRECT MONGODB RECORD VALIDATION ====="

sudo docker exec \
  -e CA4_VERIFY_EVENT_ID="$EVENT_ID" \
  "$MONGODB" sh -c '
    mongosh --quiet \
      --host mongodb \
      --tls \
      --tlsCAFile /etc/mongodb-tls/ca.crt \
      --username "$MONGO_APP_USERNAME" \
      --password "$MONGO_APP_PASSWORD" \
      --authenticationDatabase "$MONGO_INITDB_DATABASE" \
      "$MONGO_INITDB_DATABASE" \
      --eval "
        const record = db.security_events.findOne({
          event_id: process.env.CA4_VERIFY_EVENT_ID
        });

        if (!record) {
          print(\"FAIL: Event not found in MongoDB\");
          quit(1);
        }

        printjson(record);
        print(\"MongoDB event persistence: PASS\");
      "
  ' </dev/null

REMOTE

echo "===== CROSS-SITE REST EVENT CORRELATION ====="

curl --fail --silent --show-error \
  --max-time 10 "$BASE_URL/events" |
  python3 -c '
import json
import sys

event_id = sys.argv[1]
events = json.load(sys.stdin)

matches = [
    event for event in events
    if event.get("event_id") == event_id
]

if not matches:
    raise SystemExit("FAIL: Selected event missing from REST response")

print(json.dumps(matches[0], indent=2))
print("REST event ID correlation: PASS")
' "$EVENT_ID"

echo "===== END-TO-END VALIDATION SUMMARY ====="
echo "Event ID: $EVENT_ID"
echo "Producer acknowledgment: PASS"
echo "Processor event correlation: PASS"
echo "MongoDB persistence: PASS"
echo "Cross-site REST retrieval: PASS"
echo "===== CA4 END-TO-END VALIDATION: PASS ====="
