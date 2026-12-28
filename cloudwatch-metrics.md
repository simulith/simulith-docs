# CloudWatch Metrics — Simulith

Local **CloudWatch Metrics** emulation (custom metrics only — not Logs or Alarms). Dashboards: [cloudwatch-dashboards.md](cloudwatch-dashboards.md).

## Overview

- **SigV4 service name:** `monitoring`
- **Protocol:** AWS Query (`application/x-www-form-urlencoded`)
- **API version:** `2010-08-01`
- **Same port** as other services (default `:4566`)

Compatible with AWS CLI (`aws cloudwatch`) when using `--endpoint-url http://localhost:4566`.

## What you can do

| Operation | Notes |
| --- | --- |
| `PutMetricData` | Custom metric datapoints |
| `ListMetrics` | Filter by namespace / metric name |
| `GetMetricStatistics` | Average, Sum, SampleCount over a time range |
| `GetMetricData` | Batch metric queries via `MetricDataQueries` |

### GetMetricData

- **`MetricDataQueries`** with `MetricStat` (`Namespace`, `MetricName`, `Period`, `Stat`)
- Stats: `Average`, `Sum`, `SampleCount`, `Minimum`, `Maximum`
- Returns aligned `Timestamps` / `Values` per query id

## What Simulith does not do

| Area | Notes |
| --- | --- |
| Metric math expressions | SEARCH, anomaly detectors |
| Alarms | Partial — see [cloudwatch-alarms.md](cloudwatch-alarms.md) (scaffold) |
| Dashboard rendering | See [cloudwatch-dashboards.md](cloudwatch-dashboards.md) — CRUD only |
| Metric streams, anomaly detectors | Not emulated |
| Cross-account / cross-region | Single local account/region |

## Verify

```bash
simulith verify cloudwatch-metrics --skip-aws   # CI smoke (Simulith-only)
simulith verify cloudwatch-metrics              # full parity vs AWS sandbox (P-dev)
```

Scenarios: `put-list-metrics`, `get-metric-statistics`, `get-metric-data`.

Matrix: [compatibility-matrix.md](compatibility-matrix.md#cloudwatch-metrics) · Parity summary: aws-parity-overview.md · Console: [console.md](console.md) (**CloudWatch** → **Metrics** tab).

## Terraform

Green path: [`examples/terraform/cloudwatch-metrics/`](examples/terraform/cloudwatch-metrics/) — publishes a custom metric on apply via `PutMetricData` (`endpoints { cloudwatch }`; AWS CLI on apply). See [terraform-integration.md](terraform-integration.md).

## Persistence

Datapoints stored in SQLite (`cloudwatch_metric_datapoints`). Cleared on `simulith reset`.

## Example (AWS CLI)

```bash
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_DEFAULT_REGION=us-east-1
EP=http://localhost:4566

aws cloudwatch put-metric-data --namespace Simulith/Demo --metric-name Latency \
  --value 120 --unit Milliseconds --endpoint-url "$EP"

aws cloudwatch list-metrics --namespace Simulith/Demo --endpoint-url "$EP"

aws cloudwatch get-metric-statistics --namespace Simulith/Demo --metric-name Latency \
  --start-time $(date -u -d '5 minutes ago' +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ) --period 60 --statistics Average \
  --endpoint-url "$EP"
```

## Console

Open **CloudWatch → Metrics** — **ListMetrics**, **Put metric data**, and **GetMetricData**.

See also [cloudwatch.md](cloudwatch.md) (Logs).
