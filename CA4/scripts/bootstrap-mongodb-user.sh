#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CREATING RESTRICTED MONGODB USER ====="

python3 - "$ROOT/security/generated" "$MONGODB_DATABASE" <<'PY' |
import json
import sys
from pathlib import Path

password = (
    Path(sys.argv[1]) / "mongo-app-password.txt"
).read_text().strip()

print("""
const database = %s;
const appdb = db.getSiblingDB(database);
const password = %s;

if (appdb.getUser("ca4app") === null) {
    appdb.createUser({
        user: "ca4app",
        pwd: password,
        roles: [
            {role: "readWrite", db: database}
        ]
    });
} else {
    appdb.updateUser("ca4app", {
        pwd: password,
        roles: [
            {role: "readWrite", db: database}
        ]
    });
}

printjson(appdb.getUser("ca4app").roles);
""" % (json.dumps(sys.argv[2]), json.dumps(password)))
PY
cloud_ssh "sudo k3s kubectl exec -i \
  -n '$APP_NAMESPACE' mongodb-0 -c mongodb -- sh -ec '
    mongosh --quiet \
      --host localhost \
      --tls \
      --tlsCAFile /etc/mongodb-tls/ca.crt \
      --username \"\$MONGO_INITDB_ROOT_USERNAME\" \
      --password \"\$MONGO_INITDB_ROOT_PASSWORD\" \
      --authenticationDatabase admin \
      --file /dev/stdin
'"

echo "===== MONGODB APPLICATION USER: PASS ====="
