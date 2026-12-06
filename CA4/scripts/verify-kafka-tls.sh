#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== KAFKA TLS SECURITY ENFORCEMENT ====="

kubectl --context "$EDGE_CONTEXT" \
  exec -i deployment/producer \
  -n "$APP_NAMESPACE" -c producer -- \
  python -u - "$VPN_CLOUD_IP" "$KAFKA_VPN_PORT" <<'PY'
import ssl
import socket
import sys
from pathlib import Path

host = sys.argv[1]
port = int(sys.argv[2])

ca = Path("/etc/kafka-ca/ca.crt")
assert ca.is_file(), "Kafka CA certificate not found"

def connect(context, hostname):
    with socket.create_connection((host, port), timeout=5) as raw:
        with context.wrap_socket(
            raw, server_hostname=hostname
        ) as secured:
            return secured.version()

print("===== TRUSTED CA TEST =====")

trusted = ssl.create_default_context(cafile=str(ca))

version = connect(trusted, host)

print("Negotiated TLS version:", version)
print("Trusted CA and correct identity: PASS")

print("===== UNTRUSTED CA TEST =====")

untrusted = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)

try:
    connect(untrusted, host)
except ssl.SSLCertVerificationError:
    print("Untrusted certificate rejected: PASS")
else:
    raise AssertionError("Untrusted certificate accepted")

print("===== INCORRECT HOSTNAME TEST =====")

try:
    connect(trusted, "invalid-ca4.example")
except ssl.SSLCertVerificationError:
    print("Incorrect hostname rejected: PASS")
else:
    raise AssertionError("Incorrect hostname accepted")

print("===== KAFKA TLS TRUST ENFORCEMENT: PASS =====")

print("===== KAFKA PLAINTEXT REJECTION TEST =====")

import struct

client_id = b"ca4-security-probe"

request = (
    struct.pack(">hhih", 18, 0, 1, len(client_id))
    + client_id
)

packet = struct.pack(">i", len(request)) + request

with socket.create_connection((host, port), timeout=5) as sock:
    sock.settimeout(5)

    print("TCP connection established: PASS")

    try:
        sock.sendall(packet)

        response = b""

        while len(response) < 7:
            chunk = sock.recv(7 - len(response))

            if not chunk:
                break

            response += chunk

    except (ConnectionResetError, BrokenPipeError):
        print("Plaintext connection rejected by peer: PASS")

    except socket.timeout:
        raise AssertionError(
            "Plaintext rejection inconclusive: timeout"
        )

    else:
        if not response:
            print("Plaintext connection closed by peer: PASS")

        elif (
            len(response) == 7
            and response[0] == 21
            and response[1] == 3
            and response[2] <= 4
            and response[3:5] == b"\x00\x02"
            and response[5] == 2
        ):
            print("Response protocol: TLS fatal alert")
            print("TLS alert description:", response[6])
            print("Plaintext Kafka request rejected: PASS")

        else:
            raise AssertionError(
                "Unexpected plaintext response: "
                + response.hex()
            )

print("===== KAFKA PLAINTEXT REJECTION: PASS =====")

PY
