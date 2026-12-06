#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

bash "$ROOT/scripts/render-config.sh"

MANIFESTS="$ROOT/config/generated/manifests/sites/cloud/kubernetes"

echo "===== DEPLOYING RBAC FIRST ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/processor-rbac.yaml"

echo "===== DEPLOYING CLOUD SERVICES ====="

for file in kafka-service.yaml vpn-services.yaml; do
    cloud_ssh "sudo k3s kubectl apply -f -" \
      < "$MANIFESTS/$file"
done

echo "===== DEPLOYING KAFKA ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/kafka-statefulset.yaml"

echo "===== DEPLOYING MONGODB ====="

cloud_ssh "sudo k3s kubectl apply -f -" \
  < "$MANIFESTS/mongodb-statefulset.yaml"

echo "===== WAITING FOR KAFKA ====="

cloud_ssh "sudo k3s kubectl rollout status \
  statefulset/kafka -n '$APP_NAMESPACE' \
  --timeout=300s" </dev/null

echo "===== WAITING FOR MONGODB ====="

cloud_ssh "sudo k3s kubectl rollout status \
  statefulset/mongodb -n '$APP_NAMESPACE' \
  --timeout=300s" </dev/null

echo "===== CLOUD DATA WORKLOAD STATUS ====="

cloud_ssh "sudo k3s kubectl get pods,svc,pvc \
  -n '$APP_NAMESPACE'" </dev/null

echo "===== CLOUD DATA DEPLOYMENT COMPLETE ====="
