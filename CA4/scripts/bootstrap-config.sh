#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

kubectl --context "$EDGE_CONTEXT" \
  create configmap producer-config \
  -n "$APP_NAMESPACE" \
  --from-literal="KAFKA_TOPIC=$KAFKA_TOPIC" \
  --from-literal="KAFKA_BROKER=$VPN_CLOUD_IP:$KAFKA_VPN_PORT" \
  --from-literal="METRICS_PORT=$PRODUCER_METRICS_PORT" \
    --from-literal="PRODUCE_INTERVAL=$PRODUCE_INTERVAL" \
  --dry-run=client -o yaml |
kubectl --context "$EDGE_CONTEXT" apply -f -

kubectl --context "$EDGE_CONTEXT" create configmap processor-config \
  -n "$APP_NAMESPACE" \
  --from-literal="API_PORT=$REST_API_PORT" \
  --from-literal="KAFKA_TOPIC=$KAFKA_TOPIC" \
  --from-literal="KAFKA_BROKER=kafka-0.kafka.${APP_NAMESPACE}.svc.cluster.local:$KAFKA_INTERNAL_PORT" \
  --from-literal="MONGODB_DATABASE=$MONGODB_DATABASE" \
  --from-literal="MONGODB_COLLECTION=$MONGODB_COLLECTION" \
  --dry-run=client -o yaml |
cloud_ssh "sudo k3s kubectl apply -f -"

echo "===== APPLICATION CONFIGURATION: PASS ====="
