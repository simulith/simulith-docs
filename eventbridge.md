# EventBridge — Simulith

Local Amazon EventBridge / CloudWatch Events **schedule rules** that invoke Lambda.

## Overview

Simulith emulates EventBridge schedule APIs on the same port as other services (default `:4566`).

- **SigV4 service names:** `events` (rules, buses, archives) · `schemas` (schema registry REST under `/v1/…`)
- **Protocol:** AWS JSON 1.1 (`X-Amz-Target: AWSEvents.<Operation>`)
- **Bus:** default bus + custom event buses (`CreateEventBus`)
- **Delivery:** schedule poller invokes Lambda targets via `InvokeSync` (no real EventBridge bus)

Compatible with AWS CLI (`aws events`) and SDKs when using `--endpoint-url http://localhost:4566`.

## What you can do

| Operation | Status |
| --- | --- |
| PutRule / DeleteRule / DescribeRule / ListRules | ✓ (schedule or event pattern) |
| EnableRule / DisableRule | ✓ |
| PutTargets / RemoveTargets / ListTargetsByRule | ✓ (Lambda ARNs) |
| PutEvents → pattern rules → Lambda Invoke | ✓ default + custom buses |
| CreateEventBus / DeleteEventBus / DescribeEventBus / ListEventBuses | ✓ |
| CreateArchive / DescribeArchive / ListArchives / UpdateArchive / DeleteArchive | ✓ |
| StartReplay / DescribeReplay / ListReplays / CancelReplay | ✓ |
| EventBridge Schemas (registry + discoverer) | ✓ subset |
| Schedule poller → Lambda Invoke | ✓ `rate(...)`; `cron(...)` ≈ every minute |

## What Simulith does not do

These AWS operations are **not available** locally. Use real AWS if you need them.

| Operation | Notes |
| --- | --- |
| Archive retention enforcement (exact AWS) | Subset — best-effort purge on capture |
| Async replay throttling / destinations | Subset — in-process replay to source or optional destination bus |
| EventBridge Pipes | Not implemented |
| Full Schemas API (code bindings, export, search) | Subset — CRUD + discoverers only |
| Non-Lambda targets (SQS, SNS, Step Functions) | Lambda targets only |

## Limits

- Custom buses cannot be deleted while they contain rules
- Default bus cannot be deleted
- Event pattern matching is a documented subset (exact `source`, `detail-type`, `detail` fields)
- Cron is a local approximation (≈1 minute), not full AWS cron semantics
- Non-Lambda targets are skipped

## Verify

```bash
simulith verify eventbridge --skip-aws          # Simulith-only smoke (5 scenarios)
simulith verify eventbridge                     # AWS parity (rule CRUD; schedule fire is Simulith smoke)
simulith verify eventbridge --filter schedule   # subset by scenario name prefix
```

Scenarios: `rule-target-lifecycle`, `schedule-lambda-invoke` (needs `node` on PATH), `custom-bus-lifecycle`, `archive-replay-lifecycle`, `schema-registry-discovery`.

## Console

Panel **EventBridge** (`/eventbridge`) — list rules and targets, **PutRule** / delete rule + targets, **PutEvents**, **ListEventBuses**, **CreateEventBus** / **DeleteEventBus**; last invoke via admin peek (`GET /_simulith/v1/eventbridge/rules`). See [console.md](console.md).

Default **Seed** includes schedule rule **`demo-rule`** (`rate(5 minutes)`) targeting **`demo-fn`**.

## Example (AWS CLI)

```bash
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
EP=http://localhost:4566

aws events put-rule --endpoint-url "$EP" \
  --name tick --schedule-expression "rate(1 minute)"

aws events put-targets --endpoint-url "$EP" \
  --rule tick \
  --targets "Id"="1","Arn"="arn:aws:lambda:us-east-1:000000000000:function:demo"
```

Scheduled event payload shape: `source=aws.events`, `detail-type=Scheduled Event`.

### Schema registry (Schemas API)

Uses the **`schemas`** SigV4 service and REST paths under `/v1/` on the same endpoint URL.

```bash
aws schemas create-discoverer --endpoint-url "$EP" \
  --source-arn "arn:aws:events:us-east-1:000000000000:event-bus/default"

aws events put-events --endpoint-url "$EP" \
  --entries Source=my.app,DetailType=OrderCreated,Detail='{"orderId":"42"}'

aws schemas list-schemas --endpoint-url "$EP" --registry-name aws.events
```

Discovered schemas are named `{source}@{detail-type}` in the **`aws.events`** registry (JSON Schema Draft 4, best-effort inference).

### PutEvents (event-pattern rules)

```bash
aws events put-rule --endpoint-url "$EP" \
  --name orders \
  --event-pattern '{"source":["my.app"],"detail-type":["OrderCreated"]}'

aws events put-targets --endpoint-url "$EP" \
  --rule orders \
  --targets "Id"="1","Arn"="arn:aws:lambda:us-east-1:000000000000:function:demo"

aws events put-events --endpoint-url "$EP" \
  --entries Source=my.app,DetailType=OrderCreated,Detail='{"orderId":"42"}'
```

### Custom event bus

```bash
aws events create-event-bus --endpoint-url "$EP" --name orders-bus

aws events put-rule --endpoint-url "$EP" \
  --name orders --event-bus-name orders-bus \
  --event-pattern '{"source":["my.app"],"detail-type":["OrderCreated"]}'

aws events put-events --endpoint-url "$EP" \
  --entries Source=my.app,DetailType=OrderCreated,Detail='{"orderId":"1"}',EventBusName=orders-bus
```

## Terraform

Green path: [`examples/terraform/eventbridge/`](examples/terraform/eventbridge/) — Lambda + `aws_cloudwatch_event_rule` + target.

```hcl
endpoints {
  events = var.simulith_endpoint
  lambda = var.simulith_endpoint
}
```

## Related
