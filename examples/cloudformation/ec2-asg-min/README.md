# CloudFormation ec2-asg-min — Simulith

Green path for **`AWS::EC2::LaunchTemplate`** + **`AWS::AutoScaling::AutoScalingGroup`** on the Simulith CloudFormation endpoint.

`DesiredCapacity` is **0** so apply/destroy works without Docker (same idea as `simulith verify cloudformation --filter ec2-launch-template-asg-stack`).

## Prerequisites

- Simulith runtime listening on `:4566` (or `AWS_ENDPOINT_URL_CLOUDFORMATION`)
- AWS CLI v2 with profile pointing at Simulith, e.g. `AWS_PROFILE=simulith`

## Create / delete

```bash
export AWS_PROFILE=simulith AWS_DEFAULT_REGION=us-east-1
STACK=simulith-ec2-asg-min

aws cloudformation create-stack \
  --stack-name "$STACK" \
  --template-body file://template.json \
  --endpoint-url http://127.0.0.1:4566

aws cloudformation wait stack-create-complete \
  --stack-name "$STACK" \
  --endpoint-url http://127.0.0.1:4566

aws cloudformation describe-stack-resources \
  --stack-name "$STACK" \
  --endpoint-url http://127.0.0.1:4566

aws cloudformation delete-stack \
  --stack-name "$STACK" \
  --endpoint-url http://127.0.0.1:4566
```

On Simulith, create/delete are **synchronous**; `wait` may return immediately after `CREATE_COMPLETE`.

## Verify

```bash
simulith verify cloudformation --filter ec2-launch-template-asg-stack --skip-aws
```

Terraform equivalent: [`../../terraform/ec2/asg-min/`](../../terraform/ec2/asg-min/README.md).
