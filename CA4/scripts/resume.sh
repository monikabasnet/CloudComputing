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

echo "===== CA4 CLOUD RESUME ====="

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

if [ "$MODE" = "--plan" ]; then
    echo "01. Start existing EC2 instance"
    echo "02. Wait for EC2 health checks"
    echo "03. Verify trusted SSH host identity"
    echo "04. Restore Kubernetes readiness"
    echo "05. Restore WireGuard connectivity"
    echo "06. Wait for application and monitoring readiness"
        echo "07. Recover centralized logging if necessary"
        echo "08. Verify existing system"
    echo "New EC2 instances: NONE"
    echo "Infrastructure changes: NONE"
    echo "===== CLOUD RESUME PREVIEW: PASS ====="
    exit 0
fi

aws ec2 start-instances \
  --instance-ids "$INSTANCE_ID" >/dev/null

aws ec2 wait instance-running \
  --instance-ids "$INSTANCE_ID"

aws ec2 wait instance-status-ok \
  --instance-ids "$INSTANCE_ID"

echo "Cloud instance: RUNNING"

echo "===== SSH IDENTITY CHECK ====="

bash "$ROOT/scripts/verify-cloud-host.sh" </dev/null

bash "$ROOT/scripts/setup-edge-cluster.sh" </dev/null
bash "$ROOT/scripts/setup-cloud-cluster.sh" </dev/null
bash "$ROOT/scripts/setup-edge-gateway.sh" </dev/null
bash "$ROOT/scripts/start-vpn.sh" </dev/null

echo "===== POST-RESUME WORKLOAD READINESS ====="

source "$ROOT/scripts/common.sh"

for workload in statefulset/kafka statefulset/mongodb deployment/processor; do
    cloud_ssh "sudo k3s kubectl rollout status       '$workload' -n '$APP_NAMESPACE'       --timeout=300s" </dev/null
done

for workload in deployment/alloy deployment/kafka-exporter; do
    cloud_ssh "sudo k3s kubectl rollout status       '$workload' -n '$MONITORING_NAMESPACE'       --timeout=180s" </dev/null
done

kubectl --context "$EDGE_CONTEXT"   rollout status deployment/producer   -n "$APP_NAMESPACE" --timeout=180s

echo "===== POST-RESUME APPLICATION CHECK ====="

bash "$ROOT/scripts/recover-pipeline.sh" </dev/null

bash "$ROOT/scripts/recover-logging.sh" </dev/null

echo "Allowing monitoring targets to refresh"
sleep 30

bash "$ROOT/scripts/verify.sh" </dev/null

echo "===== CA4 CLOUD RESUME: PASS ====="
