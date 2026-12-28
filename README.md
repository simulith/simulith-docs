# Simulith Documentation

Public mirror of Simulith **user documentation** and **runnable examples**.

| Resource | Link |
| --- | --- |
| Product site | [simulith.dev](https://simulith.dev) |
| Source code | [simulith/simulith](https://github.com/simulith/simulith) (Apache-2.0) |
| License | [LICENSE](LICENSE) in this mirror · full text in the [product repo](https://github.com/simulith/simulith/blob/main/LICENSE) |
| Contributing | [CONTRIBUTING.md](https://github.com/simulith/simulith/blob/main/CONTRIBUTING.md) in the product repo (not mirrored here) |
| Docker Hub | [simulith/simulith](https://hub.docker.com/r/simulith/simulith) · [simulith/console](https://hub.docker.com/r/simulith/console) |
| This repo | `simulith/simulith-docs` — read-only mirror |

> **Source of truth:** [`simulith/simulith`](https://github.com/simulith/simulith) (`runtime/docs/`, `runtime/examples/`). This repository is a **read-only mirror** — do not edit here; changes are synced from release tags.

Generated from commit `41f564d` on 2026-12-28.

## Start here

| Guide | Purpose |
| --- | --- |
| [Quickstart](quickstart.md) | Run Simulith in under 5 minutes |
| [Using Simulith (local vs AWS)](using-simulith.md) | After Docker is up — workflows and endpoints |
| [Service depth tiers](service-depth-tiers.md) | Runnable vs IaC vs sidecar — all **24** matrix areas |
| [Docker](docker.md) | Images, volumes, health checks |
| [Console](console.md) | Web GUI at `:9080` |
| [Console workshop](console-workshop.md) | Per-service manual tutorial (all panels) |

## Tools & IaC

| Guide | Purpose |
| --- | --- |
| [AWS CLI examples](aws-cli-examples.md) | Copy-paste CLI cookbook |
| [SDK examples](sdk-examples.md) | Go, Node.js, Python (boto3) |
| [Terraform integration](terraform-integration.md) | Green-path apply/destroy |
| [Examples](examples/terraform/) | Runnable Terraform modules |

## Services

Each service page lists **what you can do** and **what Simulith does not do**.

| Guide | Purpose |
| --- | --- |
| [DynamoDB](dynamodb.md) | Tables and items |
| [SQS](sqs.md) | Queues and messages |
| [SSM](ssm.md) | Parameter Store |
| [S3](s3.md) | Buckets and objects |
| [Lambda](lambda.md) | Functions, invoke, SQS ESM; seeded demo-fn |
| [API Gateway](apigateway.md) | REST API CRUD (management API) |
| [Secrets Manager](secretsmanager.md) | Secret CRUD |
| [EventBridge](eventbridge.md) | Schedule rules → Lambda; seeded demo-rule |
| [Cognito](cognito.md) | User Pool + Admin* + JWKS; seeded demo-pool |
| [SES](ses.md) | Identity, templates, Send* (local outbox); seeded demo-template |
| [SNS](sns.md) | Topics, Publish; seeded demo-alarm (alarms + CLI) |
| [EC2](ec2.md) | **Entry** — compute, Auto Scaling, EBS (honest sidecar); not a 25th matrix area |
| [VPC](vpc.md) | VPC, subnets, security groups, routes (networking) |
| [EBS](ebs.md) | EBS volume metadata (detail — see also [ec2.md](ec2.md)) |
| [RDS](rds.md) | PostgreSQL + RDS Proxy (Docker sidecar) |
| [IAM](iam.md) | Roles and policies (RDS Proxy) |
| [KMS](kms.md) | Customer master keys + encrypt/decrypt |
| [Route 53](route53.md) | Hosted zones + DNS records |
| [ACM](acm.md) | DNS-validated certificates |
| [CloudFront](cloudfront.md) | OAC + distributions (local CDN metadata) |
| [CloudFormation](cloudformation.md) | Stack control plane subset (Serverless path) |
| [CloudWatch Logs](cloudwatch.md) | Log groups, streams, PutLogEvents, GetLogEvents, FilterLogEvents |
| [CloudWatch Metrics](cloudwatch-metrics.md) | PutMetricData, ListMetrics, GetMetricStatistics |
| [CloudWatch Alarms](cloudwatch-alarms.md) | PutMetricAlarm, DescribeAlarms, DeleteAlarms |
| [CloudWatch Dashboards](cloudwatch-dashboards.md) | PutDashboard, ListDashboards |
| [Cost Explorer (estimate)](cost-explorer.md) | Local billing estimate — Console **Billing** |

## Compatibility

| Guide | Purpose |
| --- | --- |
| [Compatibility matrix](compatibility-matrix.md) | Operation × verify coverage — **start here** for limits |
| [Compatibility / verify](compatibility.md) | How to run `simulith verify` |

## Platform

| Guide | Purpose |
| --- | --- |
| [Admin API](admin-api.md) | `/_simulith/v1/*` routes |
| [Persistence](persistence.md) | SQLite state |
| [Seed](seed.md) | Demo fixtures |
| [Snapshot](snapshot.md) | Save/restore state |
