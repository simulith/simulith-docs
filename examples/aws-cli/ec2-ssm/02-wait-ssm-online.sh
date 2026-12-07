#!/usr/bin/env bash
# Wait until the instance appears in DescribeInstanceInformation as Online.
set -euo pipefail

: "${AWS_ENDPOINT:?Set AWS_ENDPOINT}"
: "${AWS_DEFAULT_REGION:=us-east-1}"
: "${INSTANCE_ID:?Set INSTANCE_ID (e.g. from terraform output -raw instance_id)}"

echo "Waiting for SSM managed instance $INSTANCE_ID (PingStatus=Online)..."
for _ in $(seq 1 60); do
  status="$(aws ssm describe-instance-information \
    --filters "Key=InstanceIds,Values=$INSTANCE_ID" \
    --endpoint-url "$AWS_ENDPOINT" \
    --region "$AWS_DEFAULT_REGION" \
    --query 'InstanceInformationList[0].PingStatus' \
    --output text 2>/dev/null || true)"
  if [ "$status" = "Online" ]; then
    echo "Instance is Online in Session Manager."
    exit 0
  fi
  sleep 2
done
echo "Timed out waiting for PingStatus Online (got: ${status:-none})" >&2
exit 1