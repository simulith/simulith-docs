# Amazon SNS — Simulith

**SNS topics + publish** for local alarm notifications, CLI/Terraform `aws_sns_topic`, and message inspection.

## Overview

- **SigV4 service name:** `sns`
- **Protocol:** AWS Query (`application/x-www-form-urlencoded`)
- **API version:** `2010-03-31`
- **Same port** as other services (default `:4566`)

## Operations

| Operation | Notes |
| --- | --- |
| `CreateTopic` | Standard topics, or FIFO when the name ends in `.fifo` and `FifoTopic` is `true` |
| `Subscribe` / `Unsubscribe` / `ListSubscriptionsByTopic` | Protocols **`lambda`**, **`sqs`**. `FilterPolicy` on Subscribe is an exact string match on message attributes |
| `Publish` | Local delivery log + fan-out. FIFO requires `MessageGroupId` and `MessageDeduplicationId` (or content-based dedup). A repeated deduplication id returns the original message id and does not fan out again |
| `ListTopics` | List topic ARNs |
| `GetTopicAttributes` | Basic attributes |
| `SetTopicAttributes` | Accept provider tuning attrs (Terraform) |
| `GetSubscriptionAttributes` | SQS/Lambda subscriptions confirmed; verify **`subscribe-sqs-fanout`** |
| `DeleteTopic` | Remove topic, subscriptions, and messages |

## Primary use cases

- **CloudWatch alarms** — metric alarms publish JSON to SNS topics in `AlarmActions` / `OKActions` / `InsufficientDataActions`. See [cloudwatch-alarms.md](cloudwatch-alarms.md).
- **CLI / Terraform** — create topics and publish test messages locally.

## Limits

- **Fan-out:** `Publish` invokes Lambda asynchronously (SNS event shape) and enqueues SQS notification JSON; no email/SMS/mobile
- **FIFO:** name must end with `.fifo` and `Attributes.FifoTopic=true`. `ContentBasedDeduplication` is optional. Dedup is kept for the life of the stored message log (not a 5-minute window). High-throughput FIFO is not implemented.
- **Filter policy:** `Subscribe` attribute `FilterPolicy` is a JSON object of string arrays, matched against `Publish` message attributes (`{"event":["created"]}`). `anything-but`, `prefix`, numeric ranges, `exists`, and `FilterPolicyScope=MessageBody` are rejected. `SetSubscriptionAttributes` is not implemented.
- S3 → SNS: `TopicConfiguration` on bucket notifications; example [`examples/aws-cli/s3-sns/`](examples/aws-cli/s3-sns/)
- **`simulith verify sns`** — 3 scenarios (topic lifecycle, SQS fan-out smoke, DisplayName)
- Topics must exist before `Publish` (including alarm dispatch)

## Console

Panel **SNS** (`/sns`) — list topics, subscriptions (read-only), and recent publishes from `GET /_simulith/v1/sns/messages`.

## Seed

Default `simulith seed` includes topic **`demo-alarm`** (`arn:aws:sns:us-east-1:000000000000:demo-alarm`).

## Example (AWS CLI)

```bash
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
EP=http://localhost:4566

aws sns create-topic --name my-topic --endpoint-url "$EP"
aws sns publish --topic-arn arn:aws:sns:us-east-1:000000000000:my-topic \
  --message '{"hello":"world"}' --endpoint-url "$EP"
aws sns list-topics --endpoint-url "$EP"

# Subscribe Lambda or SQS, then publish (fan-out)
aws sns subscribe --topic-arn arn:aws:sns:us-east-1:000000000000:my-topic \
  --protocol sqs --notification-endpoint arn:aws:sqs:us-east-1:000000000000:my-queue --endpoint-url "$EP"
```

## Terraform

Green-path module: [`examples/terraform/sns/`](examples/terraform/sns/) — `aws_sns_topic` + `aws_sqs_queue` + `aws_sns_topic_subscription` (protocol **sqs**). Provider `endpoints { sns = … sqs = … }` on `:4566`. See [terraform-integration.md](terraform-integration.md).

```bash
cd runtime/examples/terraform/sns
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform apply -var-file=terraform.tfvars -auto-approve
```

## Persistence

Topics, subscriptions, and published messages are stored in SQLite (`sns_topics`, `sns_subscriptions`, `sns_messages`). Cleared on `simulith reset`.

## Verify

```bash
simulith verify sns --skip-aws          # Simulith-only (3 scenarios)
simulith verify sns                     # AWS parity on topic/publish subset
simulith verify sns --filter topic      # prefix filter
```

## Matrix

See [compatibility-matrix.md](compatibility-matrix.md) · Backlog:
