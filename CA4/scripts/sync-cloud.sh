#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

SSH_OPTIONS=(
  -i "$HOME/.ssh/ca4_ed25519"
  -o IdentitiesOnly=yes
  -o StrictHostKeyChecking=yes
  -o ConnectTimeout=15
)

echo "===== CA4 SECURE CLOUD TRANSFER ====="

FILES=(
  config/ca4.env
  config/secrets.env
  config/cluster.local.env
  apps/processor/processor.py
  apps/processor/Dockerfile
  apps/processor/requirements.txt
  sites/cloud/compose.yaml
  sites/cloud/mongo-init.js
  security/runtime/kafka/kafka.keystore.p12
  security/runtime/kafka/kafka.truststore.p12
  security/runtime/kafka/kafka.credentials
  security/runtime/mongodb/mongodb.pem
  security/runtime/mongodb/ca.crt
  security/runtime/client/ca.crt
)

for file in "${FILES[@]}"; do
  if [ ! -f "$ROOT/$file" ]; then
    echo "ERROR: Required file missing: $file"
    exit 1
  fi
done

echo "Required local files: PASS"
echo "Transfer allowlist: ${#FILES[@]} files"

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" \
  'umask 077; mkdir -p "$HOME/ca4"; chmod 700 "$HOME/ca4"' </dev/null

echo "Protected remote directory: READY"

echo "===== PROTECTED STAGED FILE TRANSFER ====="

COPYFILE_DISABLE=1 tar --no-xattrs -C "$ROOT" -cf - "${FILES[@]}" |
  ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" '
    set -euo pipefail
    umask 077

    ROOT="$HOME/ca4"
    STAGING="$(mktemp -d "$HOME/.ca4-sync.XXXXXXXX")"

    trap "rm -rf -- \"$STAGING\"" EXIT

    chmod 700 "$STAGING"

    tar -xf - -C "$STAGING"

    echo "Protected staging directory: READY"

    FILES=(
      config/ca4.env
      config/secrets.env
      config/cluster.local.env
      apps/processor/processor.py
      apps/processor/Dockerfile
      apps/processor/requirements.txt
      sites/cloud/compose.yaml
      sites/cloud/mongo-init.js
      security/runtime/kafka/kafka.keystore.p12
      security/runtime/kafka/kafka.truststore.p12
      security/runtime/kafka/kafka.credentials
      security/runtime/mongodb/mongodb.pem
      security/runtime/mongodb/ca.crt
      security/runtime/client/ca.crt
    )

    echo "===== STAGED FILE VALIDATION ====="

    for file in "${FILES[@]}"; do
      test -s "$STAGING/$file"
    done

    echo "Staged allowlist validation: PASS"

    echo "===== EXISTING SECURITY MATERIAL VALIDATION ====="

    for file in "${FILES[@]}"; do

      case "$file" in
        config/secrets.env|config/cluster.local.env|security/runtime/*)

          if sudo test -e "$ROOT/$file"; then

            if ! sudo cmp -s "$STAGING/$file" "$ROOT/$file"; then
              echo "ERROR: Existing security material differs: $file"
              echo "Explicit credential rotation required"
              exit 1
            fi

          fi
          ;;
      esac

    done

    echo "Existing security material consistency: PASS"

    echo "===== SECURE FILE INSTALLATION ====="

    UNCHANGED=0
    UPDATED=0
    CREATED=0

    for file in "${FILES[@]}"; do

      SOURCE="$STAGING/$file"
      DEST="$ROOT/$file"

      if sudo test -f "$DEST"; then

        if sudo cmp -s "$SOURCE" "$DEST"; then

          echo "$file: UNCHANGED"
          UNCHANGED=$((UNCHANGED + 1))
          continue

        fi

        MODE="$(sudo stat -c "%a" "$DEST")"
        OWNER="$(sudo stat -c "%u" "$DEST")"
        GROUP="$(sudo stat -c "%g" "$DEST")"

        sudo install \
          -m "$MODE" \
          -o "$OWNER" \
          -g "$GROUP" \
          "$SOURCE" "$DEST"

        echo "$file: UPDATED"
        UPDATED=$((UPDATED + 1))

      else

        sudo mkdir -p "$(dirname "$DEST")"

        sudo install \
          -m 600 \
          -o "$(id -u)" \
          -g "$(id -g)" \
          "$SOURCE" "$DEST"

        echo "$file: CREATED"
        CREATED=$((CREATED + 1))

      fi

      sudo cmp -s "$SOURCE" "$DEST"

    done

    echo "===== SYNCHRONIZATION SUMMARY ====="

    echo "Unchanged files: $UNCHANGED"
    echo "Updated files: $UPDATED"
    echo "Created files: $CREATED"

    TOTAL=$((UNCHANGED + UPDATED + CREATED))

    test "$TOTAL" -eq "${#FILES[@]}"

    echo "Verified synchronized files: $TOTAL"

    rm -rf -- "$STAGING"
    trap - EXIT

    echo "Temporary staging cleanup: PASS"
  '

echo "Encrypted file transfer: COMPLETE"

ssh "${SSH_OPTIONS[@]}" "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'
set -euo pipefail

cd "$HOME/ca4"

chmod 600 config/secrets.env
chmod 600 config/cluster.local.env

echo "===== REMOTE FILE INVENTORY ====="
sudo find . -type f | sort

echo "===== REMOTE SECRET PERMISSIONS ====="

sudo stat -c '%a %n' \
  config/secrets.env \
  config/cluster.local.env \
  security/runtime/kafka/kafka.credentials \
  security/runtime/kafka/kafka.keystore.p12 \
  security/runtime/mongodb/mongodb.pem

echo "===== CA PRIVATE KEY EXCLUSION ====="

if [ -n "$(sudo find . -name ca.key)" ]; then
  echo "FAIL: CA private key detected"
  exit 1
fi

echo "PASS: CA private key not present"

echo "===== TERRAFORM STATE EXCLUSION ====="

if [ -n "$(sudo find . -name '*.tfstate*')" ]; then
  echo "FAIL: Terraform state detected"
  exit 1
fi

echo "PASS: Terraform state not present"

echo "===== REMOTE FILE COUNT ====="
sudo find . -type f | wc -l

echo "===== CLOUD FILE TRANSFER COMPLETE ====="
REMOTE
