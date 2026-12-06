#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/common.sh"

OUT="$ROOT/security/generated"

edge_kubectl() {
    kubectl --context "$EDGE_CONTEXT" "$@"
}

cloud_apply() {
    cloud_ssh "sudo k3s kubectl apply -f -"
}

echo "===== EDGE TLS SECRET ====="

edge_kubectl create secret generic kafka-client-ca \
  -n "$APP_NAMESPACE" \
  --from-file="ca.crt=$OUT/ca.crt" \
  --dry-run=client -o yaml |
edge_kubectl apply -f -

echo "===== CLOUD KAFKA SECRETS ====="

kubectl create secret generic kafka-keystore \
  -n "$APP_NAMESPACE" \
  --from-file="$OUT/kafka.keystore.p12" \
  --from-file="$OUT/kafka.truststore.p12" \
  --from-file="$OUT/key-password.txt" \
  --from-file="$OUT/keystore-password.txt" \
  --from-file="$OUT/truststore-password.txt" \
  --dry-run=client -o yaml |
cloud_apply

kubectl create secret generic kafka-client-ca \
  -n "$APP_NAMESPACE" \
  --from-file="ca.crt=$OUT/ca.crt" \
  --dry-run=client -o yaml |
cloud_apply

kubectl create secret generic kafka-exporter-ca \
  -n "$MONITORING_NAMESPACE" \
  --from-file="ca.crt=$OUT/ca.crt" \
  --dry-run=client -o yaml |
cloud_apply

echo "===== CLOUD MONGODB SECRETS ====="

kubectl create secret generic mongodb-client-ca \
  -n "$APP_NAMESPACE" \
  --from-file="ca.crt=$OUT/ca.crt" \
  --dry-run=client -o yaml |
cloud_apply

kubectl create secret generic mongodb-server-tls \
  -n "$APP_NAMESPACE" \
  --from-file="ca.crt=$OUT/ca.crt" \
  --from-file="mongodb.pem=$OUT/mongodb.pem" \
  --dry-run=client -o yaml |
cloud_apply

printf 'ca4admin' > "$OUT/mongo-username.txt"

kubectl create secret generic mongodb-secret \
  -n "$APP_NAMESPACE" \
  --from-file="MONGO_INITDB_ROOT_USERNAME=$OUT/mongo-username.txt" \
  --from-file="MONGO_INITDB_ROOT_PASSWORD=$OUT/mongo-password.txt" \
  --dry-run=client -o yaml |
cloud_apply

python3 - "$OUT" "$MONGODB_PORT" "$MONGODB_DATABASE" <<'PY'
import sys
from pathlib import Path
from urllib.parse import quote

out = Path(sys.argv[1])
port = sys.argv[2]
database = quote(sys.argv[3], safe="")

password = quote(
    (out / "mongo-app-password.txt").read_text(),
    safe=""
)

uri = (
    f"mongodb://ca4app:{password}@mongodb:{port}/"
    f"?authSource={database}"
    "&tls=true"
    "&tlsCAFile=/etc/mongodb-ca/ca.crt"
)

(out / "mongodb-uri.txt").write_text(uri)
PY

kubectl create secret generic processor-secret \
  -n "$APP_NAMESPACE" \
  --from-file="MONGODB_URI=$OUT/mongodb-uri.txt" \
  --dry-run=client -o yaml |
cloud_apply

echo "===== SECRET PROVISIONING: PASS ====="
