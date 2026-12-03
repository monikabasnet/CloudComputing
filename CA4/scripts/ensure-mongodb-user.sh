#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"
source config/ca4.env

CONTAINER="${PROJECT_NAME}-mongodb-1"

echo "===== MONGODB ADMIN TLS READINESS ====="

READY=0

for attempt in $(seq 1 20); do

  if sudo timeout 10s docker exec "$CONTAINER" sh -c '
    mongosh --quiet \
      --host mongodb \
      --port "$1" \
      --tls \
      --tlsCAFile /etc/mongodb-tls/ca.crt \
      --username "$MONGO_INITDB_ROOT_USERNAME" \
      --password "$MONGO_INITDB_ROOT_PASSWORD" \
      --authenticationDatabase admin \
      admin \
      --eval "
        const status = db.runCommand({connectionStatus: 1});

        if (!status.authInfo.authenticatedUsers.some(
          u => u.user === process.env.MONGO_INITDB_ROOT_USERNAME &&
               u.db === \"admin\"
        )) quit(1);

        const ping = db.adminCommand({ping: 1});
        if (ping.ok !== 1) quit(1);
      "
  ' sh "$MONGODB_PORT" </dev/null >/dev/null 2>&1; then

    READY=1
    echo "Administrator TLS authentication: PASS"
    echo "MongoDB authenticated readiness: PASS"
    break
  fi

  echo "MongoDB readiness attempt $attempt/20: WAITING"
  sleep 3
done

if [ "$READY" -ne 1 ]; then
  echo "ERROR: MongoDB authenticated readiness failed"

  sudo docker inspect \
    --format 'Status={{.State.Status}} RestartCount={{.RestartCount}}' \
    "$CONTAINER" </dev/null || true

  exit 1
fi

echo "===== ENSURING APPLICATION DATABASE USER ====="

sudo docker exec "$CONTAINER" sh -c '
  mongosh --quiet \
    --host mongodb \
    --port "$1" \
    --tls \
    --tlsCAFile /etc/mongodb-tls/ca.crt \
    --username "$MONGO_INITDB_ROOT_USERNAME" \
    --password "$MONGO_INITDB_ROOT_PASSWORD" \
    --authenticationDatabase admin \
    admin \
    --eval "
      const databaseName = process.env.MONGO_INITDB_DATABASE;
      const username = process.env.MONGO_APP_USERNAME;
      const password = process.env.MONGO_APP_PASSWORD;

      if (!databaseName || !username || !password) quit(1);

      const appDB = db.getSiblingDB(databaseName);

      if (!appDB.getUser(username)) {
        appDB.createUser({
          user: username,
          pwd: password,
          roles: [
            {role: \"readWrite\", db: databaseName}
          ]
        });

        print(\"Application user: CREATED\");
      } else {
        print(\"Application user: ALREADY EXISTS\");
      }

      const user = appDB.getUser(username);

      if (user.roles.length !== 1 ||
          user.roles[0].role !== \"readWrite\" ||
          user.roles[0].db !== databaseName) quit(1);

      printjson({
        user: user.user,
        database: databaseName,
        roles: user.roles
      });

      print(\"Application user role validation: PASS\");
    "
' sh "$MONGODB_PORT" </dev/null

echo "===== APPLICATION TLS AUTHENTICATION ====="

sudo docker exec "$CONTAINER" sh -c '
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
      const status = db.runCommand({connectionStatus: 1});

      if (!status.authInfo.authenticatedUsers.some(
        u => u.user === process.env.MONGO_APP_USERNAME &&
             u.db === process.env.MONGO_INITDB_DATABASE
      )) quit(1);

      print(\"Application TLS authentication: PASS\");
    "
' sh "$MONGODB_PORT" </dev/null

echo "===== MONGODB RUNTIME STATUS ====="

sudo docker inspect \
  --format 'Status={{.State.Status}} OOMKilled={{.State.OOMKilled}}' \
  "$CONTAINER"

sudo docker exec "$CONTAINER" mongod --version </dev/null |
  sed -n '1p'

echo "===== MONGODB USER REPAIR COMPLETE ====="

REMOTE
