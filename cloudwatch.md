# CloudWatch Logs — Simulith

Local AWS CloudWatch **Logs** emulation for development and testing (includes Logs Insights subset).

## Overview

Simulith emulates the CloudWatch Logs **JSON 1.1** API on the same port as other services (default `:4566`).

- **SigV4 service name:** `logs`
- **Content-Type:** `application/x-amz-json-1.1`
- **Header:** `X-Amz-Target: Logs_20140328.<Operation>`

Compatible with AWS CLI (`aws logs`) and AWS SDKs when using `--endpoint-url http://localhost:4566`.

## What you can do

| Operation | X-Amz-Target | Status |
| --- | --- | --- |
| CreateLogGroup | `Logs_20140328.CreateLogGroup` | ✓ |
| DeleteLogGroup | `Logs_20140328.DeleteLogGroup` | ✓ |
| DescribeLogGroups | `Logs_20140328.DescribeLogGroups` | ✓ |
| CreateLogStream | `Logs_20140328.CreateLogStream` | ✓ |
| DeleteLogStream | `Logs_20140328.DeleteLogStream` | ✓ |
| DescribeLogStreams | `Logs_20140328.DescribeLogStreams` | ✓ |
| PutLogEvents | `Logs_20140328.PutLogEvents` | ✓ |
| GetLogEvents | `Logs_20140328.GetLogEvents` | ✓ |
| FilterLogEvents | `Logs_20140328.FilterLogEvents` | ✓ |
| StartQuery | `Logs_20140328.StartQuery` | ✓ |
| GetQueryResults | `Logs_20140328.GetQueryResults` | ✓ |
| StopQuery | `Logs_20140328.StopQuery` | ✓ |

CloudFormation `AWS::Logs::LogGroup` provisions a real log group when the Logs API is available.

**Lambda invoke** automatically writes to **`/aws/lambda/<function-name>`** on each invoke (stderr + START/END/REPORT). See [`lambda.md`](lambda.md) (InvokeFunction).

### Logs Insights depth

Extended CWLI subset on **StartQuery** / **GetQueryResults**:

- **`fields`** — return only selected columns (e.g. `fields @message`)
- **`filter @message not like`** — negated substring filter
- **`sort @timestamp desc`** — explicit descending sort (default)
- **`stats count()`** and **`stats count() by @logStream`** / **`@logGroup`**
- **`logGroupNames`** — query multiple groups (include `@logGroup` in `fields` when needed)

### Logs Insights parse

- **`parse @message /…(?<field>…)/`** — named capture groups exposed as query result fields (use in `fields`)

### Logs Insights bin + async

- **`stats count() by bin(@timestamp, Nm|Nh|Nd)`** — histogram buckets by timestamp
- **Async queries** — **StartQuery** returns immediately with `Running`; **GetQueryResults** polls until `Complete`

### Logs Insights pipeline parser

Pipe-delimited CWLI stages execute **in order** (regex-safe `|` splitting):

- **`parse`** → **`filter`** on any field (`=`, `!=`, `like`, `not like`, wildcards `*`/`?`)
- **`sort`** on any field (`asc`/`desc`)
- **`dedup`** by field
- **`fields`**, **`stats`**, **`limit`** — same subset as prior stories

Example: `parse @message /level=(?<level>\w+)/ | filter level = 'ERROR' | fields @message, level`

## What Simulith does not do

| Area | Notes |
| --- | --- |
| Logs Insights (full CWLI) | Partial — pipe parser + subset; not full AWS grammar |
| CloudWatch Metrics | Available — see [cloudwatch-metrics.md](cloudwatch-metrics.md) |
| Alarms | Partial — see [cloudwatch-alarms.md](cloudwatch-alarms.md) |
| Dashboards | Partial — see [cloudwatch-dashboards.md](cloudwatch-dashboards.md) |
| Subscription filters, metric filters | Not emulated |
| Cross-account / cross-region | Single local account/region |

## Persistence

Log groups, streams, and events are stored in SQLite (`cloudwatch_log_*` tables). `simulith reset` clears them.

## Console

Open **CloudWatch → Logs** in the local Console ([console.md](console.md)) — **DescribeLogGroups**, **DescribeLogStreams**, **GetLogEvents**, **FilterLogEvents**, **CreateLogGroup**, **PutLogEvents**, **DeleteLogGroup**, and **DeleteLogStream**. Metrics, Alarms, Dashboards, and Insights live on sibling tabs (see [cloudwatch-metrics.md](cloudwatch-metrics.md), [cloudwatch-alarms.md](cloudwatch-alarms.md), [cloudwatch-dashboards.md](cloudwatch-dashboards.md)).

## Seed

Default **Seed** includes log group **`/aws/lambda/demo-fn`** with a sample stream and three events (`hello from seed` in the middle line). See [seed.md](seed.md).

## Verify

```bash
simulith verify cloudwatch --skip-aws   # CI smoke (Simulith-only)
simulith verify cloudwatch              # full parity vs AWS sandbox (P-dev)
```

Scenarios: `log-group-lifecycle`, `put-log-events`, `get-log-events`, `filter-log-events`, `logs-insights`, `logs-insights-depth`. See [compatibility.md](compatibility.md).

## Terraform

Green path: [`examples/terraform/cloudwatch/`](examples/terraform/cloudwatch/) — `aws_cloudwatch_log_group` apply + destroy with `endpoints { logs }`. See [terraform-integration.md](terraform-integration.md).

## Example (AWS CLI)

```bash
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
EP=http://localhost:4566

aws logs create-log-group --log-group-name /aws/lambda/demo --endpoint-url "$EP"
aws logs create-log-stream --log-group-name /aws/lambda/demo --log-stream-name stream1 --endpoint-url "$EP"
aws logs put-log-events --log-group-name /aws/lambda/demo --log-stream-name stream1 \
  --log-events timestamp=1726339200000,message=hello --endpoint-url "$EP"
aws logs describe-log-groups --log-group-name-prefix /aws/lambda/ --endpoint-url "$EP"
aws logs get-log-events --log-group-name /aws/lambda/demo --log-stream-name stream1 \
  --start-from-head --limit 10 --endpoint-url "$EP"
```
