#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

for site in edge cloud; do
    if [ "$site" = edge ]; then
        APP=producer
    else
        APP=processor
    fi

    QUERY=$(python3 - "$site" "$APP" <<'PY'
import sys
from urllib.parse import quote
print(quote('{site="%s",app="%s"}' % tuple(sys.argv[1:])))
PY
)

    kubectl --context "$EDGE_CONTEXT" \
      exec -n "$MONITORING_NAMESPACE" deployment/grafana -- \
      wget -T 20 -qO- \
      "http://loki.monitoring.svc.cluster.local:3100/loki/api/v1/query_range?query=$QUERY&limit=500" \
      > "$TMP/$site.json"
done

python3 - "$TMP" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])

def events(site, message):
    data = json.loads((root / f"{site}.json").read_text())
    assert data["status"] == "success"

    records = {}

    for stream in data["data"]["result"]:
        for timestamp, line in stream["values"]:
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue

            if event.get("message") == message and event.get("event_id"):
                records[event["event_id"]] = event

    return records

edge = events("edge", "Event published successfully")
cloud = events("cloud", "Event processed and stored")

matches = edge.keys() & cloud.keys()

print("===== CENTRALIZED LOG CORRELATION =====")
print("Edge producer events found:", len(edge))
print("Cloud processor events found:", len(cloud))
print("Matching event IDs:", len(matches))

assert matches, "No matching events found"

event_id = max(matches, key=lambda x: edge[x]["timestamp"])

print("Selected event ID:", event_id)
print("Edge publication timestamp:", edge[event_id]["timestamp"])
print("Cloud processing timestamp:", cloud[event_id]["timestamp"])

assert edge[event_id]["partition"] == cloud[event_id]["partition"]
assert edge[event_id]["offset"] == cloud[event_id]["offset"]

print("Event ID correlation: PASS")
print("Kafka partition correlation: PASS")
print("Kafka offset correlation: PASS")
print("===== CROSS-SITE LOG CORRELATION: PASS =====")
PY
