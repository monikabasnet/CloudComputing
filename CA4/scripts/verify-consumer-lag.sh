#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

echo "===== CA4 POST-RECOVERY CONSUMER LAG ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"
source config/ca4.env

CONTAINER="${PROJECT_NAME}-kafka-1"

sudo docker exec -i "$CONTAINER" \
  sh -s -- \
  "$KAFKA_INTERNAL_PORT" \
  "$KAFKA_CONSUMER_GROUP" \
  "$KAFKA_TOPIC" \
  "$KAFKA_PARTITIONS" <<'CONTAINER_SCRIPT'

set -eu
umask 077

PORT="$1"
GROUP="$2"
TOPIC="$3"
PARTITIONS="$4"

CLIENT_CONFIG="$(mktemp /tmp/ca4-lag.XXXXXX)"

trap 'rm -f "$CLIENT_CONFIG"' EXIT

STORE_PASSWORD="$(cat /etc/kafka/secrets/kafka.credentials)"

cat > "$CLIENT_CONFIG" <<PROPERTIES
security.protocol=SSL
ssl.truststore.type=PKCS12
ssl.truststore.location=/etc/kafka/secrets/kafka.truststore.p12
ssl.truststore.password=$STORE_PASSWORD
ssl.endpoint.identification.algorithm=https
request.timeout.ms=5000
default.api.timeout.ms=10000
PROPERTIES

unset STORE_PASSWORD

echo "===== CONSUMER GROUP STATE ====="

/opt/kafka/bin/kafka-consumer-groups.sh \
  --bootstrap-server "kafka:$PORT" \
  --command-config "$CLIENT_CONFIG" \
  --describe \
  --group "$GROUP" \
  --state

echo "===== CONSUMER PARTITION OFFSETS ====="

DESCRIPTION="$(/opt/kafka/bin/kafka-consumer-groups.sh \
  --bootstrap-server "kafka:$PORT" \
  --command-config "$CLIENT_CONFIG" \
  --describe \
  --group "$GROUP")"

printf '%s\n' "$DESCRIPTION"

echo "===== AUTOMATED LAG ANALYSIS ====="

printf '%s\n' "$DESCRIPTION" |
awk -v topic="$TOPIC" -v expected="$PARTITIONS" '
$2 == topic {
    count++

    if ($4 !~ /^[0-9]+$/ ||
        $5 !~ /^[0-9]+$/ ||
        $6 !~ /^[0-9]+$/) {
        invalid = 1
        next
    }

    if (($5 - $4) != $6) {
        invalid = 1
    }

    if (seen[$3]++) {
        invalid = 1
    }

    committed += $4
    end += $5
    lag += $6

    printf "Partition %s: committed=%s end=%s lag=%s\n",
        $3, $4, $5, $6
}

END {
    if (invalid || count != expected) {
        print "FAIL: Invalid or incomplete offset data"
        exit 1
    }

    printf "Verified partition count: %d\n", count
    printf "Total committed offsets: %.0f\n", committed
    printf "Total log end offsets: %.0f\n", end
    printf "Total consumer lag: %.0f\n", lag

    print "Offset consistency validation: PASS"

    if (lag == 0) {
        print "Consumer caught up at measurement time: PASS"
    } else {
        print "Consumer backlog present: OBSERVED"
    }
}'

echo "===== KAFKA CONSUMER LAG MEASUREMENT COMPLETE ====="

CONTAINER_SCRIPT

REMOTE
