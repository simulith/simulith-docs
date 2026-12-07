#!/usr/bin/env bash
# Terminate the sidecar instance (stops Docker container on Simulith host).
set -euo pipefail

: "${AWS_ENDPOINT:?Set AWS_ENDPOINT}"
: "${AWS_DEFAULT_REGION:=us-east-1}"
: "${INSTANCE_ID:?Set INSTANCE_ID}"

aws ec2 terminate-instances \
  --instance-ids "$INSTANCE_ID" \
  --endpoint-url "$AWS_ENDPOINT" \
  --region "$AWS_DEFAULT_REGION"

echo "TerminateInstances accepted for $INSTANCE_ID"