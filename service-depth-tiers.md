# Service depth tiers — using all twenty-four matrix areas

Simulith ships **twenty-four** service areas on port **4566**. They do not all behave like AWS at the **same depth**. This page is the map for **“works like AWS”** without claiming hypervisor or global edge parity.

> **Operations detail:** [compatibility-matrix.md](compatibility-matrix.md) · **Percentages:** aws-parity-overview.md · **Day-to-day workflows:** [using-simulith.md](using-simulith.md)

---

## Three tiers (product bar)

| Tier | Meaning | “Like AWS” for… |
| --- | --- | --- |
| **1 — Runnable** | Requests change **real local state** your app can use (SQLite, subprocess Lambda, Docker sidecar, disk-backed S3, local crypto, SES outbox, …). | App code, workers, integration tests, most Console flows. |
| **2 — Contract / IaC** | API + persisted **metadata** so **Terraform / CLI / Serverless** apply and destroy without overlays; **no** matching data plane (no packets, no VM, no public DNS). | Unmodified modules, remote state, CI green paths. |
| **3 — Engine-faithful (target)** | Sidecar or host process where AWS would run compute, storage, or networking (Postgres today; **EC2 SSH Docker sidecar** + Session Manager bridge). | Bastion/EC2 apps, real block storage, resolver at edge — phased per service. |

**North star** : same CLI, SDK, and **unmodified IaC** locally and in AWS. Tier **2** is enough for most serverless + RDS stacks. Tier **3** is phased per service, not a big-bang clone of AWS.

```text
Goal                             Typical tier needed today
─────────────────────────────────────────────────────────
Multi-root infra Terraform       Tier 2 (+ RDS Tier 3 sidecar)
Serverless app on that infra     Tier 1 app APIs + Tier 2 VPC metadata
EC2 bastion / SSH / SSM session    Tier 3 (Docker sidecar + plugin; CLI example)
```

---

## Matrix — depth by service

| Service | Tier today | How to exercise it | Notes / backlog |
| --- | --- | --- | --- |
| **DynamoDB** | 1 | `simulith verify dynamodb` · Console **DynamoDB** · [dynamodb.md](dynamodb.md) | Full item/table lifecycle on SQLite. |
| **SQS** | 1 | `simulith verify sqs` · Console **SQS** | |
| **SSM** | 1 (+ EC2 sessions **3**) | `simulith verify ssm` · `simulith verify ec2` (`ec2-ssm-*`) · Console **SSM** | Parameter Store on SQLite; **Session Manager** — specialized guide [ssm.md](ssm.md#session-manager-ec2-bridge) (SSH sidecar on [ec2.md](ec2.md)) |
| **S3** | 1 | `simulith verify s3` · Console **S3** | Objects on local disk under runtime state. |
| **Lambda** | 1 | `simulith verify lambda` · Console invoke | Subprocess/runtime; **VpcConfig** reaches RDS Proxy when wired (). |
| **API Gateway** | 1 | `simulith verify apigateway` · Console | Includes authorizer subset. |
| **Secrets Manager** | 1 | `simulith verify secretsmanager` | |
| **Cognito** | 1 (subset) | `simulith verify cognito` | No full hosted UI / some MFA paths — see [cognito.md](cognito.md). |
| **SES** | 1 | `simulith verify ses` · Console outbox | Local email capture, not SMTP to the internet. |
| **SNS** | 1 | `simulith verify sns` | |
| **EventBridge** | 1 | `simulith verify eventbridge` | Schedule + PutEvents. |
| **CloudWatch Logs** | 1 | `simulith verify cloudwatch` | |
| **CloudWatch Metrics** | 1 | `simulith verify cloudwatch` (metrics scenarios) | |
| **IAM** | 2 | `simulith verify iam` · Console **IAM** | Roles/policies for local evaluation; not full AWS account model. |
| **KMS** | 1 (local CMK) | `simulith verify kms` | Local encrypt/decrypt — [kms.md](kms.md). |
| **VPC** | 2 | `simulith verify vpc` · Console **VPC** | Subnets, SG, routes, endpoints — **metadata**; no packet NAT/PrivateLink — [vpc.md](vpc.md). |
| **RDS** | **3** (Postgres) | `simulith verify rds` · Console **RDS** | **Docker Postgres sidecar** + **Proxy TCP relay** — mount Docker socket — [rds.md](rds.md). |
| **Route 53** | 2 | `simulith verify route53` | Zones/records in SQLite; **no** public DNS resolution — [route53.md](route53.md). |
| **ACM** | 2 | `simulith verify acm` | DNS validation metadata — [acm.md](acm.md). |
| **CloudFront** | 2 | `simulith verify cloudfront` | Distribution/OAC metadata; local CDN patterns in green paths — [cloudfront.md](cloudfront.md). |
| **CloudFormation** | 1–2 (subset) | `simulith verify cloudformation` · Console | **Serverless v3 resource subset** — not full AWS CFN — [cloudformation.md](cloudformation.md). |
| **EC2 / Auto Scaling / EBS** | **3** (SSH + SSM) + 2 (EBS metadata) | `simulith verify ec2` · Console **EC2** | Honest entry **[ec2.md](ec2.md)**; **VPC** networking [vpc.md](vpc.md); **Session Manager** [ssm.md](ssm.md). |
| **Cost Explorer** | 1 (local) | `simulith verify cost` · Console **Billing** | Local estimate only — [cost-explorer.md](cost-explorer.md). |

---

## Example — serverless app with RDS

A typical serverless application with RDS behind RDS Proxy runs on Simulith with **Tier 1** app services, **Tier 2** network/edge metadata, and **Tier 3 RDS**.

| Need | Simulith tier | Status |
| --- | --- | --- |
| App (DDB, Cognito, SES, EB, APIGW, Lambda, …) | 1 | ✅ Shipped B5–B6 |
| RDS + Proxy + Lambda → DB | 3 + 1 | ✅  (Docker socket) |
| VPC / VpcConfig | 2 + reachability | ✅  |
| IAM / KMS for secrets & proxy | 1–2 | ✅  |
| Route 53 / ACM / CloudFront | 2 | ✅  |
| **EC2** | — | **Not required** — metadata EC2 is enough for modules that only reference instances indirectly |

---

## Checklist — use every shipped area locally

1. **Health** — [using-simulith.md — Verify](using-simulith.md#verify-simulith-is-running).
2. **Seed** — `simulith seed` or Console **Seed demo data** ([seed.md](seed.md)).
3. **Console tour** — one panel per matrix area ([console.md](console.md)).
4. **Verify all** — `simulith verify` (or per-service) from a host with **Docker** for RDS scenarios ([compatibility.md](compatibility.md)).
5. **Terraform** — green paths under [`runtime/examples/terraform/`](examples/terraform/).
6. **RDS / Lambda VPC** — `docker run` with `-v //var/run/docker.sock:/var/run/docker.sock` ([docker.md](docker.md)).

---

## Roadmap — depth → “more like AWS”

Prioritized when **customer apply** or **app runtime** blocks — not cosmetic parity.

| Priority | Item | Delivers |
| --- | --- | --- |
| P0 | Stay on **unmodified IaC** bar |  ✅ |
| P1 | **EC2 SSH + Session Manager** (shipped) | 623 · verify + [`aws-cli/ec2-ssm`](examples/aws-cli/ec2-ssm/) |
| P3 | VPC packet plane (NAT, NACL) | Out of scope unless blocked — [vpc.md](vpc.md) |

---

Last updated: 2026-12-07 (EC2/SSM depth).
