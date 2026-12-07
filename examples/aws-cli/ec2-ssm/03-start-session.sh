#!/usr/bin/env bash
# Interactive Session Manager shell (requires session-manager-plugin).
set -euo pipefail

: "${AWS_ENDPOINT:?Set AWS_ENDPOINT}"
: "${AWS_DEFAULT_REGION:=us-east-1}"
: "${INSTANCE_ID:?Set INSTANCE_ID}"

if ! command -v session-manager-plugin >/dev/null 2>&1; then
  echo "session-manager-plugin not found in PATH." >&2
  echo "Install: https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html" >&2
  exit 1
fi

conn="$(aws ssm get-connection-status \
  --target "$INSTANCE_ID" \
  --endpoint-url "$AWS_ENDPOINT" \
  --region "$AWS_DEFAULT_REGION" \
  --query 'Status' \
  --output text 2>/dev/null || true)"
echo "Connection status: ${conn:-unknown}"

exec aws ssm start-session \
  --target "$INSTANCE_ID" \
  --endpoint-url "$AWS_ENDPOINT" \
  --region "$AWS_DEFAULT_REGION"