#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== MONGODB TLS AND AUTHENTICATION ENFORCEMENT ====="

cloud_ssh "sudo k3s kubectl exec -i \
  deployment/processor \
  -n '$APP_NAMESPACE' -c processor -- python -" <<'PY'
import os
import ssl
import socket
from pathlib import Path
from pymongo import MongoClient
from pymongo.errors import OperationFailure, PyMongoError

uri = os.environ["MONGODB_URI"]
database = os.environ["MONGODB_DATABASE"]

host = "mongodb.ca4.svc.cluster.local"
port = 27017
ca = Path("/etc/mongodb-ca/ca.crt")

assert ca.is_file(), "MongoDB CA certificate missing"

print("===== TRUSTED TLS AND AUTHENTICATION =====")

with MongoClient(
    uri,
    tls=True,
    tlsCAFile=str(ca),
    tlsAllowInvalidCertificates=False,
    tlsAllowInvalidHostnames=False,
    serverSelectionTimeoutMS=5000
) as client:
    assert client.admin.command("ping")["ok"] == 1

    client[database].list_collection_names()

print("Trusted TLS and authorized database access: PASS")

print("===== UNTRUSTED CERTIFICATE TEST =====")

context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)

try:
    with socket.create_connection((host, port), timeout=5) as raw:
        with context.wrap_socket(raw, server_hostname=host):
            pass
except ssl.SSLCertVerificationError:
    print("Untrusted MongoDB certificate rejected: PASS")
else:
    raise AssertionError("Untrusted certificate accepted")

print("===== PLAINTEXT CONNECTION TEST =====")

try:
    with MongoClient(
        host=host,
        port=port,
        tls=False,
        serverSelectionTimeoutMS=5000
    ) as client:
        client.admin.command("ping")
except PyMongoError as exc:
    print("Plaintext connection unsuccessful:", type(exc).__name__)
else:
    raise AssertionError("Plaintext MongoDB connection accepted")

print("===== INVALID AUTHENTICATION TEST =====")

try:
    with MongoClient(
        host=host,
        port=port,
        username="ca4app",
        password="deliberately-invalid-test-password",
        authSource=database,
        tls=True,
        tlsCAFile=str(ca),
        serverSelectionTimeoutMS=5000
    ) as client:
        client[database].list_collection_names()
except OperationFailure as exc:
    assert exc.code == 18, "Unexpected authentication error"
    print("Invalid database credentials rejected: PASS")
else:
    raise AssertionError("Invalid credentials accepted")

print("===== MONGODB TLS AND AUTHENTICATION: PASS =====")
PY
