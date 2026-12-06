#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== TERRAFORM VPN IMPORT PREFLIGHT ====="

SG=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[].Instances[].SecurityGroups[].GroupId' \
  --output text)

if [[ ! "$SG" =~ ^sg-[a-f0-9]+$ ]]; then
    echo "STOP: Expected exactly one security group."
    exit 1
fi

aws ec2 describe-security-group-rules \
  --filters "Name=group-id,Values=$SG" \
  --output json |
python3 -c '
import json
import sys
import ipaddress

port = int(sys.argv[1])
rules = json.load(sys.stdin)["SecurityGroupRules"]

inbound = [r for r in rules if not r["IsEgress"]]

ssh = [
    r for r in inbound
    if r["IpProtocol"] == "tcp"
    and r.get("FromPort") == 22
    and r.get("ToPort") == 22
]

vpn = [
    r for r in inbound
    if r["IpProtocol"] == "udp"
    and r.get("FromPort") == port
    and r.get("ToPort") == port
]

assert len(ssh) == 1, "Unexpected SSH rule count"
assert len(vpn) == 1, "Unexpected VPN rule count"
assert len(inbound) == 2, "Unexpected inbound rules"

for rule in ssh + vpn:
    network = ipaddress.ip_network(rule["CidrIpv4"])
    assert network.version == 4
    assert network.prefixlen == 32

assert ssh[0]["CidrIpv4"] == vpn[0]["CidrIpv4"], (
    "SSH and VPN source addresses differ"
)

print("Existing SSH rules: 1")
print("Existing WireGuard rules: 1")
print("SSH source restriction: IPv4 /32")
print("WireGuard source restriction: IPv4 /32")
print("SSH and VPN authorized source: MATCH")
print("Unexpected inbound rules: NONE")
print("Existing WireGuard rule eligible for import: PASS")
' "$VPN_PORT"

echo "===== VPN FIREWALL IMPORT PREFLIGHT: PASS ====="
