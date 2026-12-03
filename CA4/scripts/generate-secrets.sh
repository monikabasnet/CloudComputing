#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SECRET_FILE="$ROOT/config/secrets.env"

if [ -e "$SECRET_FILE" ]; then
  echo "Existing secrets preserved."
  exit 0
fi

ADMIN_PASSWORD="$(openssl rand -hex 32)"
APP_PASSWORD="$(openssl rand -hex 32)"

cat > "$SECRET_FILE" <<SECRETS
MONGO_INITDB_ROOT_USERNAME=ca4admin
MONGO_INITDB_ROOT_PASSWORD=$ADMIN_PASSWORD
MONGO_APP_USERNAME=ca4processor
MONGO_APP_PASSWORD=$APP_PASSWORD
SECRETS

chmod 600 "$SECRET_FILE"

unset ADMIN_PASSWORD APP_PASSWORD

echo "MongoDB administrator credentials: GENERATED"
echo "MongoDB application credentials: GENERATED"
echo "Secret file permissions: 600"
echo "Secret generation: COMPLETE"
