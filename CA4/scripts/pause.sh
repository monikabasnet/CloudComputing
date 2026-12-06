#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

MODE="${1:---plan}"

case "$MODE" in
    --plan|--execute) ;;
    *)
        echo "Usage: $0 --plan | --execute"
        exit 1
        ;;
esac

echo "===== CA4 CLOUD PAUSE ====="

INSTANCE_ID=$(aws ec2 describe-instances \
  --filters \
    "Name=tag:Name,Values=$CLOUD_INSTANCE_NAME" \
    "Name=instance-state-name,Values=running,stopped" \
  --query 'Reservations[].Instances[].InstanceId' \
  --output text)

if [[ ! "$INSTANCE_ID" =~ ^i-[a-f0-9]+$ ]]; then
    echo "STOP: Expected exactly one CA4 instance."
    exit 1
fi

STATE=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].State.Name' \
  --output text)

echo "Current cloud state: $STATE"

if [ "$MODE" = "--plan" ]; then
    echo "Planned action: Stop CA4 cloud instance"
    echo "EC2 termination: NO"
    echo "Volume deletion: NO"
    echo "Edge cluster deletion: NO"
    echo "Infrastructure changes: NONE"
    echo "===== CLOUD PAUSE PREVIEW: PASS ====="
    exit 0
fi

if [ "$STATE" = "running" ]; then
    aws ec2 stop-instances \
      --instance-ids "$INSTANCE_ID" >/dev/null

    aws ec2 wait instance-stopped \
      --instance-ids "$INSTANCE_ID"
fi

echo "Cloud instance: STOPPED"
echo "===== CA4 CLOUD PAUSE: PASS ====="
