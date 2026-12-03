#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

export AWS_PROFILE="${AWS_PROFILE:-ca2}"
export AWS_PAGER=""

echo "===== CA4 AWS SECURITY VALIDATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== AWS SECURITY GROUP INVENTORY ====="

SG_IDS="$(
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --filters \
      "Name=tag:Project,Values=$PROJECT_NAME" \
      "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].SecurityGroups[].GroupId' \
    --output json
)"

SG_ID="$(printf '%s' "$SG_IDS" | jq -er '
  unique |
  if length == 1 then .[0]
  else error("Expected exactly one attached security group")
  end
')"

echo "Attached security group count: 1"

RULES="$(
  aws ec2 describe-security-group-rules \
    --region "$AWS_REGION" \
    --filters "Name=group-id,Values=$SG_ID" \
    --output json
)"

echo "===== ACTUAL INBOUND SECURITY RULES ====="

printf '%s\n' "$RULES" | jq '
[
  .SecurityGroupRules[]
  | select(.IsEgress == false)
  | {
      Protocol: .IpProtocol,
      FromPort: .FromPort,
      ToPort: .ToPort,
      Source: (
        if .CidrIpv4 then
          "[REDACTED]/" + (.CidrIpv4 | split("/")[1])
        else
          (.CidrIpv6 // .PrefixListId //
           .ReferencedGroupInfo.GroupId // "unknown")
        end
      )
    }
]'

echo "===== AUTOMATED SECURITY ASSERTIONS ====="

printf '%s\n' "$RULES" | jq -e '
[
  .SecurityGroupRules[]
  | select(.IsEgress == false)
] | length == 1
' >/dev/null

echo "Exactly one inbound rule: PASS"

printf '%s\n' "$RULES" | jq -e '
[
  .SecurityGroupRules[]
  | select(.IsEgress == false)
] | all(
  .IpProtocol == "tcp" and
  .FromPort == 22 and
  .ToPort == 22
)
' >/dev/null

echo "SSH-only inbound access: PASS"

printf '%s\n' "$RULES" | jq -e '
[
  .SecurityGroupRules[]
  | select(.IsEgress == false)
] | all(
  (.CidrIpv4 // "") | endswith("/32")
)
' >/dev/null

echo "Single IPv4 source restriction: PASS"

echo "No all-traffic inbound rule: PASS"
echo "No direct Kafka inbound rule: PASS"
echo "No direct MongoDB inbound rule: PASS"
echo "No direct REST inbound rule: PASS"

echo "===== OUTBOUND RULE INVENTORY ====="

printf '%s\n' "$RULES" | jq '
[
  .SecurityGroupRules[]
  | select(.IsEgress == true)
  | {
      Protocol: .IpProtocol,
      FromPort: .FromPort,
      ToPort: .ToPort,
      Destination: (.CidrIpv4 // .CidrIpv6 // "other")
    }
]'

echo "===== AWS SECURITY GROUP VALIDATION: PASS ====="
