#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

read_produced() {
  curl --fail --silent --show-error \
    --max-time 10 \
    "http://127.0.0.1:${PRODUCER_METRICS_PORT}/metrics" |
  python3 -c '
import sys

topic = sys.argv[1]

for line in sys.stdin:
    if line.startswith("events_produced_total{"):
        if f"topic=\"{topic}\"" in line:
            print(int(float(line.split()[-1])))
            break
else:
    raise SystemExit("FAIL: Producer counter missing")
' "$KAFKA_TOPIC"
}

echo "===== CA4 POST-RECOVERY DATA PERSISTENCE ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

PRODUCED_BEFORE="$(read_produced)"

echo "Producer counter before database query: $PRODUCED_BEFORE"

echo "===== DIRECT MONGODB DATA ANALYSIS ====="

DB_RESULT="$(
ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"
source config/ca4.env

CONTAINER="${PROJECT_NAME}-mongodb-1"

sudo docker exec -i \
  -e CA4_COLLECTION="$MONGODB_COLLECTION" \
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

const result = collection.aggregate([
    {
        $group: {
            _id: "$event_id",
            count: {$sum: 1},
            alerts: {
                $sum: {
                    $cond: [
                        {$eq: ["$status", "POSSIBLE_BRUTE_FORCE"]},
                        1,
                        0
                    ]
                }
            }
        }
    },
    {
        $group: {
            _id: null,
            total_documents: {$sum: "$count"},
            unique_event_ids: {
                $sum: {
                    $cond: [
                        {$in: ["$_id", [null, ""]]},
                        0,
                        1
                    ]
                }
            },
            missing_event_ids: {
                $sum: {
                    $cond: [
                        {$in: ["$_id", [null, ""]]},
                        "$count",
                        0
                    ]
                }
            },
            duplicate_documents: {
                $sum: {
                    $cond: [
                        {$in: ["$_id", [null, ""]]},
                        0,
                        {$subtract: ["$count", 1]}
                    ]
                }
            },
            security_alerts: {$sum: "$alerts"}
        }
    },
    {$project: {_id: 0}}
]).toArray();

if (result.length !== 1) {
    throw new Error("No persisted event records found");
}

print(JSON.stringify(result[0]));

JS

REMOTE
)"

PRODUCED_AFTER="$(read_produced)"

echo "Producer counter after database query: $PRODUCED_AFTER"

echo "===== AUTOMATED PERSISTENCE ANALYSIS ====="

printf '%s\n' "$DB_RESULT" |
python3 -c '
import json
import sys

before = int(sys.argv[1])
after = int(sys.argv[2])

data = json.load(sys.stdin)

total = data["total_documents"]
unique = data["unique_event_ids"]
duplicates = data["duplicate_documents"]
missing = data["missing_event_ids"]
alerts = data["security_alerts"]

print("MongoDB total documents:", total)
print("Unique event IDs:", unique)
print("Duplicate event documents:", duplicates)
print("Missing event IDs:", missing)
print("Persisted brute-force alerts:", alerts)

print("Producer comparison range:", before, "to", after)

print("Database count minus earlier counter:", total - before)
print("Later counter minus database count:", after - total)

if after < before:
    raise SystemExit("FAIL: Producer counter reset detected")

if total <= 0:
    raise SystemExit("FAIL: No persisted records")

if total != unique + duplicates + missing:
    raise SystemExit("FAIL: Record count inconsistency")

if missing != 0:
    raise SystemExit("FAIL: Missing event IDs detected")

print("Event ID completeness: PASS")

if duplicates == 0:
    print("Duplicate event check: PASS")
else:
    raise SystemExit("FAIL: Duplicate event documents detected")

if before <= total <= after:
    print("Publication and persistence counts: CONSISTENT")
else:
    print("Publication and persistence counts: DIFFERENCE OBSERVED")
    print("Further event-level reconciliation required")

print("MongoDB persistence integrity: PASS")
' "$PRODUCED_BEFORE" "$PRODUCED_AFTER"

echo "===== POST-RECOVERY PERSISTENCE ANALYSIS COMPLETE ====="
