#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"

echo "===== CA4 PUBLIC NETWORK ISOLATION TEST ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

python3 - \
  "$CLOUD_IP" \
  "$SSH_PORT" \
  "$KAFKA_INTERNAL_PORT" \
  "$KAFKA_EXTERNAL_PORT" \
  "$KAFKA_CONTROLLER_PORT" \
  "$MONGODB_PORT" \
  "$REST_API_PORT" <<'PY'

import socket
import sys

host = sys.argv[1]

ssh_port = int(sys.argv[2])

services = [
    ("Kafka internal", int(sys.argv[3])),
    ("Kafka external", int(sys.argv[4])),
    ("Kafka controller", int(sys.argv[5])),
    ("MongoDB", int(sys.argv[6])),
    ("REST API", int(sys.argv[7])),
]

print("===== POSITIVE CONTROL: SSH ACCESS =====")

try:
    with socket.create_connection((host, ssh_port), timeout=5):
        print(f"SSH TCP {ssh_port}: REACHABLE - PASS")
except OSError:
    raise SystemExit("FAIL: SSH positive control unavailable")

print("===== NEGATIVE TESTS: DIRECT PUBLIC ACCESS =====")

failures = []

for service, port in services:
    try:
        with socket.create_connection((host, port), timeout=3):
            print(f"{service} TCP {port}: REACHABLE - FAIL")
            failures.append(service)

    except TimeoutError:
        print(f"{service} TCP {port}: TIMEOUT - PASS")

    except ConnectionRefusedError:
        print(f"{service} TCP {port}: REFUSED - PASS")

    except OSError as exc:
        print(f"{service} TCP {port}: INCONCLUSIVE")
        print(f"Error type: {type(exc).__name__}")
        failures.append(service)

if failures:
    raise SystemExit("FAIL: Public isolation validation incomplete")

print("All tested application ports unreachable: PASS")

PY

echo "===== AUTHORIZED TUNNELED REST ACCESS ====="

curl --fail --silent --show-error \
  --max-time 10 \
  "http://127.0.0.1:${REST_EDGE_PORT}/health" |
  python3 -c '
import json
import sys

result = json.load(sys.stdin)

print(json.dumps(result, indent=2))

assert result.get("status") == "ok"
assert result.get("mongodb") == "connected"

print("Authorized tunneled REST access: PASS")
'

echo "===== PUBLIC NETWORK ISOLATION VALIDATION: PASS ====="
