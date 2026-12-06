#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "===== CA4 END-TO-END PIPELINE VALIDATION ====="

kubectl --context "$EDGE_CONTEXT" \
  logs deployment/producer \
  -c producer -n "$APP_NAMESPACE" \
  --tail=30 > "$TMP/producer.log"

sleep 2

cloud_ssh "sudo k3s kubectl logs \
  deployment/processor -c processor \
  -n '$APP_NAMESPACE' --tail=100" \
  </dev/null > "$TMP/processor.log"

kubectl --context "$EDGE_CONTEXT" \
  exec -n "$APP_NAMESPACE" vpn-probe -- \
  wget -T 10 -qO- \
  "http://$VPN_CLOUD_IP:$REST_API_PORT/events" \
  > "$TMP/events.json"

python3 - "$TMP" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])

def read_logs(path):
    records = []
    for line in path.read_text().splitlines():
        try:
            records.append(json.loads(line))
        except json.JSONDecodeError:
            continue
    return records

producer = {
    x["event_id"]: x
    for x in read_logs(root / "producer.log")
    if x.get("message") == "Event published successfully"
    and "event_id" in x
}

processor = {
    x["event_id"]: x
    for x in read_logs(root / "processor.log")
    if x.get("message") == "Event processed and stored"
    and "event_id" in x
}

events = json.loads((root / "events.json").read_text())

rest = {
    x["event_id"]: x
    for x in events
    if "event_id" in x
}

matches = producer.keys() & processor.keys() & rest.keys()

assert matches, "FAIL: No matching event IDs found"

event_id = max(
    matches,
    key=lambda x: producer[x]["timestamp"]
)

p = producer[event_id]
c = processor[event_id]
r = rest[event_id]

assert p["partition"] == c["partition"]
assert p["offset"] == c["offset"]
assert c["status"] == r["status"]

print("===== EDGE PRODUCER =====")
print(json.dumps(p, indent=2))

print("===== CLOUD PROCESSOR =====")
print(json.dumps(c, indent=2))

print("===== REST RESPONSE OVER VPN =====")
print(json.dumps(r, indent=2))

print("===== EVENT CORRELATION =====")
print("Event ID:", event_id)
print("Matching events:", len(matches))
print("Kafka partition:", p["partition"])
print("Kafka offset:", p["offset"])
print("MongoDB document:", c["mongodb_id"])
print("Event ID correlation: PASS")
print("Partition and offset correlation: PASS")
print("Threat classification correlation: PASS")

PY

echo "===== END-TO-END PIPELINE: PASS ====="
