#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

MODE="${1:---dry-run}"

if [ "$#" -gt 1 ]; then
  echo "ERROR: Too many arguments"
  exit 1
fi

case "$MODE" in
  --dry-run|--execute)
    ;;
  *)
    echo "Usage: $0 [--dry-run|--execute]"
    exit 1
    ;;
esac

echo "===== CA4 SAFE APPLICATION SHUTDOWN ====="

echo "Execution mode: $MODE"

echo "===== SHUTDOWN SAFETY POLICY ====="

echo "Container removal: EXCLUDED"
echo "Persistent volume deletion: EXCLUDED"
echo "Docker image deletion: EXCLUDED"
echo "Secret deletion: EXCLUDED"
echo "Certificate deletion: EXCLUDED"
echo "Evidence deletion: EXCLUDED"
echo "EC2 instance shutdown: EXCLUDED"
echo "Terraform destruction: EXCLUDED"

if [ "$MODE" = "--dry-run" ]; then

  echo "===== PLANNED SHUTDOWN SEQUENCE ====="

  echo "Stage 1/6: Stop edge producer"
  echo "Stage 2/6: Verify Kafka consumer lag"
  echo "Stage 3/6: Stop SSH tunnel"
  echo "Stage 4/6: Stop cloud processor"
  echo "Stage 5/6: Stop Kafka"
  echo "Stage 6/6: Stop MongoDB"

  echo "===== SHUTDOWN DRY-RUN SUMMARY ====="

  echo "Planned shutdown stages: 6"
  echo "Executed shutdown stages: 0"
  echo "Persistent volume deletion: NONE"
  echo "Infrastructure changes: NONE"

  echo "===== CA4 SHUTDOWN DRY-RUN: PASS ====="

  exit 0

fi

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

PRODUCER="${PROJECT_NAME}-edge-producer-1"

echo "===== SHUTDOWN CONNECTIVITY PREFLIGHT ====="

docker info >/dev/null

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" \
  'sudo -n docker info >/dev/null'

echo "Shutdown connectivity preflight: PASS"

echo "===== STAGE 1/6: STOP EDGE PRODUCER ====="

if docker inspect "$PRODUCER" >/dev/null 2>&1; then

  docker stop --time 30 "$PRODUCER"

  test "$(docker inspect \
    --format '{{.State.Status}}' \
    "$PRODUCER")" = "exited"

  echo "Edge producer stopped: PASS"

else

  echo "Edge producer container not present"

fi

echo "===== STAGE 2/6: VERIFY KAFKA CONSUMER LAG ====="

DRAINED=0

for attempt in $(seq 1 5); do

  if OUTPUT="$(bash "$ROOT/scripts/verify-consumer-lag.sh")"; then

    printf '%s\n' "$OUTPUT"

    if printf '%s\n' "$OUTPUT" |
      grep -Fx 'Total consumer lag: 0' >/dev/null; then

      DRAINED=1
      break

    fi

  fi

  echo "Consumer drain attempt $attempt/5: WAITING"

  sleep 5

done

if [ "$DRAINED" -ne 1 ]; then

  echo "ERROR: Zero consumer lag could not be verified"
  echo "Cloud services and SSH tunnel left running"
  echo "Edge producer remains stopped"

  exit 1

fi

echo "Consumer drain validation: PASS"

echo "===== STAGE 3/6: STOP SSH TUNNEL ====="

bash "$ROOT/scripts/stop-tunnel.sh"

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

cd "$HOME/ca4"

source config/ca4.env

echo "===== PERSISTENT VOLUME INVENTORY BEFORE SHUTDOWN ====="

VOLUMES_BEFORE="$(sudo docker volume ls \
  --filter "label=com.docker.compose.project=$PROJECT_NAME" \
  --format '{{.Name}}' </dev/null | sort)"

printf '%s\n' "$VOLUMES_BEFORE"

test -n "$VOLUMES_BEFORE"

stop_service() {

  local service="$1"
  local container="${PROJECT_NAME}-${service}-1"

  if sudo docker inspect "$container" \
    </dev/null >/dev/null 2>&1; then

    sudo docker stop --time 30 "$container" </dev/null

    test "$(sudo docker inspect \
      --format '{{.State.Status}}' \
      "$container" </dev/null)" = "exited"

    echo "$service stopped: PASS"

  else

    echo "$service container not present"

  fi

}

echo "===== STAGE 4/6: STOP CLOUD PROCESSOR ====="

stop_service processor

echo "===== STAGE 5/6: STOP KAFKA ====="

stop_service kafka

echo "===== STAGE 6/6: STOP MONGODB ====="

stop_service mongodb

echo "===== PERSISTENT VOLUME INVENTORY AFTER SHUTDOWN ====="

VOLUMES_AFTER="$(sudo docker volume ls \
  --filter "label=com.docker.compose.project=$PROJECT_NAME" \
  --format '{{.Name}}' </dev/null | sort)"

printf '%s\n' "$VOLUMES_AFTER"

test "$VOLUMES_BEFORE" = "$VOLUMES_AFTER"

echo "Persistent volume inventory preserved: PASS"

echo "===== FINAL CLOUD CONTAINER STATUS ====="

sudo docker ps -a \
  --filter "label=com.docker.compose.project=$PROJECT_NAME" \
  --format 'table {{.Names}}\t{{.Status}}' </dev/null

REMOTE

echo "===== ORIGINAL EXPERIMENT EVIDENCE INTEGRITY ====="

(
  cd "$ROOT/evidence/measurements/original-experiment"
  shasum -a 256 -c SHA256SUMS.txt
)

echo "===== SAFE SHUTDOWN SUMMARY ====="

echo "Executed shutdown stages: 6"
echo "Persistent volume inventory preserved: PASS"
echo "Terraform destruction: NOT EXECUTED"
echo "EC2 instance shutdown: NOT EXECUTED"

echo "===== CA4 SAFE APPLICATION SHUTDOWN: PASS ====="
