#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

probe_manifest() {
    cat <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: vpn-probe
  namespace: $APP_NAMESPACE
  labels:
    app: vpn-probe
spec:
  automountServiceAccountToken: false
  containers:
    - name: probe
      image: $VPN_PROBE_IMAGE
      command:
        - sh
        - -c
        - |
          mkdir -p /www
          echo "CA4 VPN connectivity successful" > /www/index.html
          exec httpd -f -p $REST_API_PORT -h /www
      resources:
        requests:
          cpu: 10m
          memory: 16Mi
        limits:
          cpu: 100m
          memory: 64Mi
YAML
}

echo "===== EDGE VPN PROBE ====="

if kubectl --context "$EDGE_CONTEXT" \
    get pod vpn-probe -n "$APP_NAMESPACE" \
    --ignore-not-found -o name | grep -q .
then
    echo "Existing edge probe preserved"
else
    probe_manifest |
      kubectl --context "$EDGE_CONTEXT" apply -f -
fi

echo "===== CLOUD VPN PROBE ====="

CLOUD_PROBE=$(cloud_ssh "sudo k3s kubectl get pod vpn-probe \
  -n '$APP_NAMESPACE' --ignore-not-found -o name" </dev/null)

if [ -n "$CLOUD_PROBE" ]; then
    echo "Existing cloud probe preserved"
else
    probe_manifest |
      cloud_ssh "sudo k3s kubectl apply -f -"
fi

kubectl --context "$EDGE_CONTEXT" \
  wait --for=condition=Ready pod/vpn-probe \
  -n "$APP_NAMESPACE" --timeout=120s

cloud_ssh "sudo k3s kubectl wait \
  --for=condition=Ready pod/vpn-probe \
  -n '$APP_NAMESPACE' --timeout=120s" </dev/null

echo "===== CROSS-SITE VPN PROBE DEPLOYMENT: PASS ====="
