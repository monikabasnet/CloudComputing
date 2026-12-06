#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

EDGE_PUBLIC_IP=$(curl -4fsS --max-time 15 \
  https://checkip.amazonaws.com | tr -d '[:space:]')

python3 - "$EDGE_PUBLIC_IP" <<'PY'
import ipaddress
import sys
ipaddress.IPv4Address(sys.argv[1])
PY

EDGE_CIDR="${EDGE_PUBLIC_IP}/32"

SG=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[].Instances[].SecurityGroups[].GroupId' \
  --output text)

if [[ ! "$SG" =~ ^sg-[a-f0-9]+$ ]]; then
    echo "STOP: Expected exactly one security group."
    exit 1
fi

EXISTS=$(aws ec2 describe-security-groups \
  --group-ids "$SG" --output json |
  python3 -c '
import json, sys
rules = json.load(sys.stdin)["SecurityGroups"][0]["IpPermissions"]
port = int(sys.argv[1])
cidr = sys.argv[2]
print(any(
    r.get("IpProtocol") == "udp"
    and r.get("FromPort") == port
    and r.get("ToPort") == port
    and any(x.get("CidrIp") == cidr
            for x in r.get("IpRanges", []))
    for r in rules
))
' "$VPN_PORT" "$EDGE_CIDR")

if [ "$EXISTS" != "True" ]; then
    aws ec2 authorize-security-group-ingress \
      --group-id "$SG" \
      --protocol udp \
      --port "$VPN_PORT" \
      --cidr "$EDGE_CIDR" >/dev/null
fi

echo "===== VPN FIREWALL CONFIGURATION ====="
echo "Protocol: UDP"
echo "Port: $VPN_PORT"
echo "Source: $EDGE_CIDR"
echo "Restricted VPN ingress: PASS"
