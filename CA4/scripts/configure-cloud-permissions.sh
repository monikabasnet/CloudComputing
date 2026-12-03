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

echo "===== CONFIGURING TLS FILE OWNERSHIP ====="

KAFKA_UID="$(sudo docker run --rm --entrypoint id "$KAFKA_IMAGE" -u)"
KAFKA_GID="$(sudo docker run --rm --entrypoint id "$KAFKA_IMAGE" -g)"

MONGO_UID="$(sudo docker run --rm --entrypoint id "$MONGODB_IMAGE" -u mongodb)"
MONGO_GID="$(sudo docker run --rm --entrypoint id "$MONGODB_IMAGE" -g mongodb)"

sudo chown -R "$KAFKA_UID:$KAFKA_GID" \
  security/runtime/kafka

sudo chmod 700 security/runtime/kafka
sudo find security/runtime/kafka -type f -exec chmod 600 {} \;

sudo chown -R "$MONGO_UID:$MONGO_GID" \
  security/runtime/mongodb

sudo chmod 700 security/runtime/mongodb
sudo chmod 600 security/runtime/mongodb/mongodb.pem
sudo chmod 644 security/runtime/mongodb/ca.crt

chmod 644 security/runtime/client/ca.crt

chmod 600 config/secrets.env
chmod 600 config/cluster.local.env

echo "===== FINAL TLS FILE PERMISSIONS ====="

sudo find security/runtime -type f \
  -exec stat -c '%a %u:%g %n' {} \;

echo "===== KAFKA CERTIFICATE ACCESS TEST ====="

sudo docker run --rm \
  --network none \
  --entrypoint sh \
  -v "$PWD/security/runtime/kafka:/tls:ro" \
  "$KAFKA_IMAGE" \
  -c 'test -r /tls/kafka.keystore.p12 &&
      test -r /tls/kafka.truststore.p12 &&
      test -r /tls/kafka.credentials &&
      echo "Kafka TLS file access: PASS"'

echo "===== MONGODB CERTIFICATE ACCESS TEST ====="

sudo docker run --rm \
  --network none \
  --user "$MONGO_UID:$MONGO_GID" \
  --entrypoint sh \
  -v "$PWD/security/runtime/mongodb:/tls:ro" \
  "$MONGODB_IMAGE" \
  -c 'test -r /tls/mongodb.pem &&
      test -r /tls/ca.crt &&
      echo "MongoDB TLS file access: PASS"'

echo "===== PROCESSOR CA ACCESS TEST ====="

sudo docker run --rm \
  --network none \
  --user 10001:10001 \
  --entrypoint sh \
  -v "$PWD/security/runtime/client/ca.crt:/ca.crt:ro" \
  "$MONGODB_IMAGE" \
  -c 'test -r /ca.crt &&
      echo "Processor UID CA access: PASS"'

echo "===== CLOUD TLS PERMISSION VALIDATION COMPLETE ====="

REMOTE
