#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "STOP: Run this script on your Mac."
    exit 1
fi

source "$ROOT/scripts/load-config.sh"

INSTANCE_ID=$(aws ec2 describe-instances \
    --filters \
    "Name=tag:Name,Values=$CLOUD_INSTANCE_NAME" \
    "Name=instance-state-name,Values=running" \
    --query 'Reservations[].Instances[].InstanceId' \
    --output text)

if [[ ! "$INSTANCE_ID" =~ ^i-[a-f0-9]+$ ]]; then
    echo "STOP: Expected exactly one running CA4 instance."
    exit 1
fi

CLOUD_IP=$(aws ec2 describe-instances \
    --instance-ids "$INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

cloud_ssh() {
    ssh -i "$SSH_KEY" \
        -o IdentitiesOnly=yes \
        -o StrictHostKeyChecking=yes \
        -o BatchMode=yes \
        -o ConnectTimeout=15 \
        "$CLOUD_SSH_USER@$CLOUD_IP" "$@"
}
