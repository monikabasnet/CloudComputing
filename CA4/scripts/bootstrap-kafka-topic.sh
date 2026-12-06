#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

cloud_ssh "sudo k3s kubectl exec \
  -n '$APP_NAMESPACE' kafka-0 -- sh -ec '
    umask 077

    CONFIG=\$(mktemp)
    trap \"rm -f \$CONFIG\" EXIT

    printf \"security.protocol=SSL\n\" > \"\$CONFIG\"
    printf \"ssl.truststore.type=PKCS12\n\" >> \"\$CONFIG\"
    printf \"ssl.truststore.location=/etc/kafka/secrets/kafka.truststore.p12\n\" >> \"\$CONFIG\"
    printf \"ssl.truststore.password=%s\n\" \"\$KAFKA_SSL_TRUSTSTORE_PASSWORD\" >> \"\$CONFIG\"

    /opt/kafka/bin/kafka-topics.sh \
      --bootstrap-server kafka-0.kafka.${APP_NAMESPACE}.svc.cluster.local:${KAFKA_INTERNAL_PORT} \
      --command-config \"\$CONFIG\" \
      --create --if-not-exists \
      --topic ${KAFKA_TOPIC} \
      --partitions ${KAFKA_PARTITIONS} \
      --replication-factor ${KAFKA_REPLICATION_FACTOR}

    /opt/kafka/bin/kafka-topics.sh \
      --bootstrap-server kafka-0.kafka.${APP_NAMESPACE}.svc.cluster.local:${KAFKA_INTERNAL_PORT} \
      --command-config \"\$CONFIG\" \
      --describe --topic ${KAFKA_TOPIC}
'" </dev/null

echo "===== KAFKA TOPIC VALIDATION: PASS ====="
