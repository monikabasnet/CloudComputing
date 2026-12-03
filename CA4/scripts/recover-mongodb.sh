#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

SSH_OPTIONS=(
  -i "$HOME/.ssh/ca4_ed25519"
  -o IdentitiesOnly=yes
  -o StrictHostKeyChecking=yes
  -o ConnectTimeout=15
)

echo "===== SYNCING UPDATED CONFIGURATION ====="

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" \
  'umask 077; cat > "$HOME/ca4/config/ca4.env"' \
  < "$ROOT/config/ca4.env"

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"

set -a
source config/ca4.env
source config/secrets.env
source config/cluster.local.env
set +a

export MONGODB_URI="mongodb://${MONGO_APP_USERNAME}:${MONGO_APP_PASSWORD}@${MONGODB_HOST}:${MONGODB_PORT}/${MONGODB_DATABASE}?authSource=${MONGODB_DATABASE}&tls=true&tlsCAFile=/etc/ca4/ca.crt"

compose() {
  sudo --preserve-env=KAFKA_CLUSTER_ID,MONGODB_URI \
    docker compose \
    --env-file config/ca4.env \
    -f sites/cloud/compose.yaml "$@"
}

echo "===== MONGODB RECOVERY ====="

echo "===== STOPPING FAILED KAFKA SERVICE ====="
compose stop kafka

echo "===== PINNED MONGODB IMAGE ====="
echo "$MONGODB_IMAGE"

echo "===== CHECKING MONGODB STORAGE ====="

sudo docker run --rm \
  --network none \
  --entrypoint sh \
  -v "${PROJECT_NAME}_mongodb-data:/check:ro" \
  "$MONGODB_IMAGE" \
  -c '
    if [ -n "$(ls -A /check)" ]; then
      echo "ERROR: Existing database files detected."
      echo "Inspect storage before changing MongoDB major version."
      exit 1
    fi
    echo "Database volume is empty: PASS"
  '

echo "===== STARTING COMPATIBLE MONGODB ====="

compose up -d --no-deps mongodb

echo "===== WAITING FOR MONGODB READINESS ====="

READY=0

for attempt in $(seq 1 30); do

  if compose exec -T mongodb sh -c '
    mongosh --quiet \
      --host mongodb \
      --port "$1" \
      --tls \
      --tlsCAFile /etc/mongodb-tls/ca.crt \
      --username "$MONGO_APP_USERNAME" \
      --password "$MONGO_APP_PASSWORD" \
      --authenticationDatabase "$MONGO_INITDB_DATABASE" \
      "$MONGO_INITDB_DATABASE" \
      --eval "
        const result = db.runCommand({connectionStatus: 1});
        if (result.authInfo.authenticatedUsers.length !== 1) quit(1);
        print(\"Authenticated MongoDB TLS connection: PASS\");
      "
  ' sh "$MONGODB_PORT" 2>/dev/null; then
    READY=1
    break
  fi

  sleep 3
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: MongoDB readiness check failed."
  compose ps -a
  exit 1
fi

echo "===== MONGODB RUNTIME STATUS ====="
compose ps mongodb

echo "===== MONGODB VERSION ====="
compose exec -T mongodb mongod --version | head -n 1

echo "===== MONGODB PERSISTENT VOLUME ====="

sudo docker volume ls \
  --filter "name=${PROJECT_NAME}_mongodb-data"

echo "===== MONGODB RECOVERY COMPLETE ====="

REMOTE
