#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

ARCHIVE="${1:?Provide improved experiment evidence directory}"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

CONTAINER="${PROJECT_NAME}-mongodb-1"

echo "===== CA4 TIMED-OUT EVENT RECONCILIATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== VALIDATING FAILED EVENT INVENTORY ====="

EVENT_IDS="$(python3 - "$ARCHIVE" <<'PY'
import json
import sys
import uuid
from pathlib import Path

archive = Path(sys.argv[1])

ids = json.loads(
    (archive / "failed-event-ids.json").read_text()
)

errors = json.loads(
    (archive / "publication-errors.json").read_text()
)

assert isinstance(ids, list)
assert ids, "No failed event IDs available"

validated = [str(uuid.UUID(value)) for value in ids]

assert len(validated) == len(set(validated))

error_ids = {
    str(uuid.UUID(record["event_id"]))
    for record in errors
}

assert set(validated) == error_ids

print(",".join(validated))
PY
)"

echo "Failed event inventory validation: PASS"

echo "===== DIRECT MONGODB EVENT LOOKUP ====="

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" \
  bash -s -- "$CONTAINER" "$EVENT_IDS" "$MONGODB_COLLECTION" \
  <<'REMOTE' > "$ARCHIVE/reconciliation-results.json"

set -euo pipefail

CONTAINER="$1"
EVENT_IDS="$2"
COLLECTION="$3"

sudo docker exec -i \
  -e CA4_FAILED_EVENT_IDS="$EVENT_IDS" \
  -e CA4_COLLECTION="$COLLECTION" \
  "$CONTAINER" \
  mongosh --quiet --nodb --file /dev/stdin <<'JS'

const databaseName = process.env.MONGO_INITDB_DATABASE;
const username = process.env.MONGO_APP_USERNAME;
const password = process.env.MONGO_APP_PASSWORD;

const uri =
    "mongodb://" +
    encodeURIComponent(username) + ":" +
    encodeURIComponent(password) +
    "@mongodb:27017/" +
    encodeURIComponent(databaseName) +
    "?authSource=" +
    encodeURIComponent(databaseName) +
    "&tls=true&tlsCAFile=/etc/mongodb-tls/ca.crt";

const connection = new Mongo(uri);

const collection = connection
    .getDB(databaseName)
    .getCollection(process.env.CA4_COLLECTION);

const ids = process.env.CA4_FAILED_EVENT_IDS.split(",");

const results = [];

for (const eventId of ids) {

    const records = collection.find(
        {event_id: eventId},
        {
            _id: 1,
            event_id: 1,
            timestamp: 1,
            status: 1
        }
    ).toArray();

    results.push({
        event_id: eventId,
        document_count: records.length,
        records: records
    });
}

print(JSON.stringify(results));

JS

REMOTE

echo "===== INDIVIDUAL EVENT DELIVERY OUTCOMES ====="

python3 - "$ARCHIVE" <<'PY'
import json
import sys
from pathlib import Path

archive = Path(sys.argv[1])

expected = json.loads(
    (archive / "failed-event-ids.json").read_text()
)

results = json.loads(
    (archive / "reconciliation-results.json").read_text()
)

assert len(results) == len(expected)

assert {r["event_id"] for r in results} == set(expected)

persisted = 0
missing = 0
duplicates = 0

for index, result in enumerate(results, 1):

    count = result["document_count"]

    print(f"--- Timed-out event {index} ---")
    print("Event ID:", result["event_id"])
    print("MongoDB document count:", count)

    assert count == len(result["records"])

    for record in result["records"]:
        assert record["event_id"] == result["event_id"]

    if count == 1:
        persisted += 1
        print("Delivery outcome: PERSISTED ONCE")

    elif count == 0:
        missing += 1
        print("Delivery outcome: NOT FOUND")

    else:
        duplicates += 1
        print("Delivery outcome: DUPLICATE RECORDS")

    for record in result["records"]:
        print(json.dumps(record, indent=2))

total = len(expected)

print("===== EVENT RECONCILIATION SUMMARY =====")
print("Timed-out events investigated:", total)
print("Events persisted exactly once:", persisted)
print("Events not found:", missing)
print("Events with duplicate records:", duplicates)
print(f"Single-record persistence rate: {persisted / total * 100:.2f}%")

assert persisted + missing + duplicates == total

print("Event ID reconciliation completeness: PASS")

if persisted == total:
    print("All investigated timed-out events persisted once: PASS")
else:
    print("Delivery discrepancies: OBSERVED")

print("===== EVENT RECONCILIATION COMPLETE =====")
PY

echo "===== ORIGINAL EXPERIMENT EVIDENCE INTEGRITY ====="

(
  cd "$ROOT/evidence/measurements/original-experiment"
  shasum -a 256 -c SHA256SUMS.txt
)

echo "===== RECONCILIATION EVIDENCE SAVED ====="
echo "$ARCHIVE/reconciliation-results.json"

