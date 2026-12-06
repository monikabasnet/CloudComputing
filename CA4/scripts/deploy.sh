#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

MODE="${1:---plan}"

STAGES=(
    preflight.sh
    render-config.sh
    setup-edge-cluster.sh
    bootstrap-cloud-ssh.sh
    setup-cloud-cluster.sh
    create-namespaces.sh
    setup-edge-gateway.sh
    generate-vpn-keys.sh
    start-vpn.sh
    deploy-vpn-probes.sh
    verify-vpn.sh
    verify-pod-routing.sh
    ensure-tls.sh
    bootstrap-secrets.sh
    bootstrap-config.sh
    build-images.sh
    import-images.sh
    deploy-cloud-data.sh
    bootstrap-kafka-topic.sh
    bootstrap-mongodb-user.sh
    deploy-applications.sh
    deploy-observability.sh
    deploy-networkpolicies.sh
    verify.sh
)

echo "===== CA4 DEPLOYMENT ORCHESTRATOR ====="

for script in "${STAGES[@]}"; do
    test -f "$ROOT/scripts/$script" || {
        echo "STOP: Missing deployment stage: $script"
        exit 1
    }

    bash -n "$ROOT/scripts/$script"
done

case "$MODE" in
    --plan)
        echo "Mode: DEPLOYMENT PREVIEW"
        echo "Prerequisite: Provisioned EC2 and independently verified host identity"

        count=0

        for script in "${STAGES[@]}"; do
            count=$((count + 1))
            printf '%02d. %s\n' "$count" "$script"
        done

        echo "Deployment stages: $count"
        echo "Infrastructure changes: NONE"
        echo "Application changes: NONE"
        echo "===== DEPLOYMENT PREVIEW: PASS ====="
        ;;

    --verify-existing)
        echo "Mode: EXISTING DEPLOYMENT VERIFICATION"

        bash "$ROOT/scripts/verify.sh" </dev/null

        echo "===== EXISTING DEPLOYMENT VERIFICATION: PASS ====="
        ;;

    --execute)
        if [ "${2:-}" != "--confirm-deployment" ]; then
            echo "STOP: Explicit deployment confirmation required."
            exit 1
        fi

        echo "Mode: FULL APPLICATION DEPLOYMENT"
        echo "Terraform infrastructure is not automatically applied."

        source "$ROOT/scripts/common.sh"

        if kubectl --context "$EDGE_CONTEXT"             get deployment producer -n "$APP_NAMESPACE"             --ignore-not-found -o name | grep -q .
        then
            echo "STOP: Existing producer deployment detected."
            echo "Use --verify-existing for the running environment."
            exit 1
        fi

        CLOUD_APP=$(cloud_ssh "sudo k3s kubectl get deployment           processor -n '$APP_NAMESPACE'           --ignore-not-found -o name" </dev/null)

        if [ -n "$CLOUD_APP" ]; then
            echo "STOP: Existing processor deployment detected."
            exit 1
        fi

        count=0

        for script in "${STAGES[@]}"; do
            count=$((count + 1))

            echo
            echo "===== STAGE $count: $script ====="

            bash "$ROOT/scripts/$script" </dev/null
        done

        echo "===== CA4 DEPLOYMENT EXECUTION: PASS ====="
        ;;

    *)
        echo "Usage: $0 --plan | --verify-existing | --execute --confirm-deployment"
        exit 1
        ;;
esac
