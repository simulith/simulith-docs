# Simulith Runtime — Quickstart

Get from zero to a **working local AWS-compatible runtime** with a DynamoDB + SQS smoke test in **under five minutes**.

This guide is the **stable onboarding entry point** for evaluators and developers. **Docker** (published images) is the recommended path — no repository checkout required.

---

## What you get

Simulith runs a local HTTP server (default port **4566**) that AWS CLI and SDKs can target with `--endpoint-url`. Shipped services:

| Service | Status |
| --- | --- |
| DynamoDB | CreateTable, CRUD, Query, Scan — [dynamodb.md](dynamodb.md) |
| SQS | CreateQueue, Send/Receive/DeleteMessage — [sqs.md](sqs.md) |
| SNS | Topics, Publish, Subscribe fan-out — [sns.md](sns.md) |
| SSM | Put/GetParameter (SQLite persistence) — [ssm.md](ssm.md) |
| S3 | Bucket/object CRUD — [s3.md](s3.md) |
| Lambda | Function CRUD, sync invoke, SQS ESM — [lambda.md](lambda.md) |
| API Gateway | REST API CRUD + stage invoke — [apigateway.md](apigateway.md) |
| Secrets Manager | Secret CRUD + GetSecretValue — [secretsmanager.md](secretsmanager.md) |
| EventBridge | Schedule rules → Lambda — [eventbridge.md](eventbridge.md) |
| CloudWatch Logs | Log groups + PutLogEvents — [cloudwatch.md](cloudwatch.md) |
| CloudWatch Metrics | PutMetricData, ListMetrics — [cloudwatch-metrics.md](cloudwatch-metrics.md) |
| Cognito | User Pool + Admin* + JWKS — [cognito.md](cognito.md) |
| SES | Identity, templates, Send* (local outbox) — [ses.md](ses.md) |
| EC2 / EBS / Auto Scaling | Instances (Docker SSH sidecar), ASG, EBS metadata — **[ec2.md](ec2.md)** · [ebs.md](ebs.md) · Console **EC2** |
| VPC (networking) | VPC, subnets, SGs, routes — [vpc.md](vpc.md) |
| RDS | PostgreSQL + RDS Proxy (Docker sidecar) — [rds.md](rds.md) |
| IAM | Roles and policies (RDS Proxy) — [iam.md](iam.md) |
| KMS | Customer master keys + encrypt/decrypt — [kms.md](kms.md) |
| Route 53 | Hosted zones + DNS records — [route53.md](route53.md) |
| ACM | DNS-validated certificates — [acm.md](acm.md) |
| CloudFront | OAC + distributions (local CDN metadata) — [cloudfront.md](cloudfront.md) |
| CloudFormation | Stack lifecycle + Serverless v3 deploy — [cloudformation.md](cloudformation.md) |
| Cost Explorer (estimate) | Local `ce:GetCostAndUsage` + inventory — [cost-explorer.md](cost-explorer.md) · Console **Billing** |

State persists in SQLite. Developer commands: seed, reset, snapshot — see [persistence.md](persistence.md).

**Billing panel:** same Cost Explorer estimate — see row above and [cost-explorer.md](cost-explorer.md) (not your real AWS invoice).

**Full matrix:** all **23** areas — [compatibility-matrix.md](compatibility-matrix.md).

---

## Prerequisites

| Path | You need |
| --- | --- |
| **Docker** (recommended) | Docker Desktop or Engine |
| **Native (from source)** | Go 1.25+ ([go.dev/dl](https://go.dev/dl/)) and a clone of [simulith/simulith](https://github.com/simulith/simulith) — see [Appendix: native](#appendix-native-from-source) |

For the **smoke test** below:

- [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) (any credentials work against the local endpoint; region `us-east-1` is used in examples)

**Windows:** Examples use Bash-style lines (`\`). Git Bash or WSL works best. In **PowerShell**, use backticks for line breaks or single-line commands; for AWS CLI JSON use `file://C:/path/to/file.json` (forward slashes). SSM paths like `/app/demo/...` work in PowerShell without Git Bash’s MSYS path rewriting — see [aws-cli-examples.md](aws-cli-examples.md).

---

## Five-minute path (overview)

1. Pull and run Simulith (Docker)
2. Load demo data (Console **Seed** button or CLI)
3. Verify `/health`
4. Smoke-test DynamoDB, SQS, and SSM with AWS CLI

---

## 1. Run Simulith (Docker)

### Option A — Runtime + Console (recommended)

One entry URL at **http://localhost:9080**. The runtime container must be named **`simulith`** on the same Docker network.

```bash
docker network create simulith-net 2>/dev/null || true

docker run -d --name simulith --network simulith-net \
  -v simulith-data:/app/.simulith \
  simulith/simulith:latest

docker run -d --name simulith-console --network simulith-net \
  -p 9080:8080 \
  simulith/console:latest
```

Open **http://localhost:9080** — use **Seed demo data** on the Dashboard, then explore service panels.

Health via Console proxy:

```bash
curl http://localhost:9080/runtime/health
```

Expected: `{"status":"ok"}`. Optional direct runtime port: add `-p 4566:4566` to the `simulith` container.

**Stop:** `docker rm -f simulith-console simulith && docker network rm simulith-net`

More layouts (Compose, volumes, troubleshooting): [docker.md](docker.md) · [console.md](console.md).

### Option B — Runtime only (CLI / SDK)

```bash
docker run --rm -p 4566:4566 \
  -v simulith-data:/app/.simulith \
  simulith/simulith:latest
```

In another terminal:

```bash
curl http://127.0.0.1:4566/health
```

Expected: `{"status":"ok"}`.

**GitHub Actions:** pin [`simulith/setup-action`](https://github.com/simulith/setup-action) to a release tag. See [github-actions.md](github-actions.md).

---

## 2. Demo data

The built-in seed profile creates a DynamoDB table `Demo`, SQS queue `demo-queue`, SSM parameters under `/app/demo/*`, S3 bucket `demo-bucket`, Lambda function `demo-fn` (SQS ESM to `demo-queue`, disabled until you enable it), API Gateway REST API `demo-api`, Secrets Manager secret `demo-secret`, EventBridge rule `demo-rule` (`rate(5 minutes)` → `demo-fn`), SNS topic **`demo-alarm`**, CloudWatch Logs group `/aws/lambda/demo-fn` with sample events, Cognito User Pool `demo-pool` (client `demo-client`, group `admin`), SES identity `demo@simulith.local` with template `demo-template`, VPC **`demo-vpc`** with database subnet and **`demo-postgres-sg`**, and RDS Postgres instance `demo-db` (Docker required on runtime host). Details: [seed.md](seed.md).

**Console (Option A):** Dashboard → **Seed demo data** (runtime must be healthy).

**CLI (runtime container):** stop conflicting writers first (SQLite lock), then:

```bash
docker exec simulith simulith seed
```

For native installs from source, see [Appendix: native](#appendix-native-from-source).

---

## 3. Smoke test (AWS CLI)

With the server running, use the endpoint that matches your layout:

| Layout | `--endpoint-url` |
| --- | --- |
| Runtime + Console | `http://127.0.0.1:9080/runtime` |
| Runtime only | `http://127.0.0.1:4566` |

**DynamoDB — describe seeded table:**

```bash
aws dynamodb describe-table \
  --table-name Demo \
  --endpoint-url http://127.0.0.1:4566 \
  --region us-east-1
```

**SQS — receive seeded message:**

```bash
aws sqs receive-message \
  --queue-url http://127.0.0.1:4566/000000000000/demo-queue \
  --endpoint-url http://127.0.0.1:4566 \
  --region us-east-1
```

Expected: table metadata for `Demo`; message body `hello from seed`; SSM parameter `/app/demo/api-url` value `http://localhost:8080`; Lambda `demo-fn`, EventBridge `demo-rule`, Cognito `demo-pool`, SES `demo-template`, VPC `demo-vpc`, and RDS `demo-db` listed after seed.

```bash
aws ssm get-parameter --name /app/demo/api-url \
  --endpoint-url http://127.0.0.1:4566 --region us-east-1

aws lambda list-functions --endpoint-url http://127.0.0.1:4566 --region us-east-1
```

For more CLI operations, see **[AWS CLI examples](aws-cli-examples.md)**. This quickstart only proves the endpoint works.

---

## CLI commands at a glance

| Command | Purpose | Doc |
| --- | --- | --- |
| `simulith start` | Run HTTP runtime | this guide |
| `simulith seed` | Load demo fixture | [seed.md](seed.md) |
| `simulith reset` | Clear DynamoDB + SQS + SSM + S3 + Lambda state | [persistence.md](persistence.md) |
| `simulith snapshot save\|restore` | Export/import full state (DDB/SQS/SSM only in v1) | [snapshot.md](snapshot.md) |
| `simulith verify <service>` | AWS parity smoke — `dynamodb`, `sqs`, `ssm`, `s3`, `lambda`, `apigateway`, `secretsmanager`, `cognito`, `ses`, `eventbridge`, `rds`, `vpc` (add `--skip-aws` for CI-style) | [compatibility.md](compatibility.md) |
| `simulith report` | HTML report from verify JSON | [compatibility.md](compatibility.md) |

---

## Configuration (optional)

When running from source, copy the example config:

```bash
cp config.example.yaml config.yaml
```

Auto-loads `./config.yaml` when present. Precedence: **flags > env > file > defaults**.

| Variable | Default (native) | Notes |
| --- | --- | --- |
| `SIMULITH_HOST` | `127.0.0.1` | Use `0.0.0.0` in Docker |
| `SIMULITH_PORT` | `4566` | |
| `SIMULITH_STATE_PATH` | `./.simulith/state.db` | See [persistence.md](persistence.md) |
| `SIMULITH_LOG_LEVEL` | `info` | |

Flags: `--config`, `--host`, `--port`

Container-specific config: [docker.md](docker.md).

---

## Health contract

| Method | Path | Body |
| --- | --- | --- |
| `GET` | `/health` | `{"status":"ok"}` |

---

## Next steps

| Topic | Guide |
| --- | --- |
| **Using Simulith (local vs AWS)** | [using-simulith.md](using-simulith.md) — **read this after Docker is running** |
| DynamoDB operations | [dynamodb.md](dynamodb.md) |
| SQS operations | [sqs.md](sqs.md) |
| Persistence, reset, state path | [persistence.md](persistence.md) |
| Compatibility testing | [compatibility.md](compatibility.md) |
| Compatibility matrix (API + verify) | [compatibility-matrix.md](compatibility-matrix.md) |
| What each service can / cannot do | Service guides — **What you can do** and **What Simulith does not do** |
| AWS CLI examples | [aws-cli-examples.md](aws-cli-examples.md) |
| SDK examples | [sdk-examples.md](sdk-examples.md) |
| Terraform integration | [terraform-integration.md](terraform-integration.md) — start with [Green path IaC](terraform-integration.md#green-path-iac) |
| Simulith Console (GUI) | [console.md](console.md) |

---

## Troubleshooting

| Issue | Fix |
| --- | --- |
| Port **4566** already in use | Another process may still answer `/health` — your CLI and `simulith verify` can hit the **wrong instance** with no clear error. **Check:** PowerShell `Get-NetTCPConnection -LocalPort 4566 -State Listen -ErrorAction SilentlyContinue | Select-Object -Property OwningProcess,LocalAddress` then `Get-Process -Id <pid>`; or run `netstat -ano` and find the line for `:4566`. **Fix:** stop the other listener, map Docker to another **host** port (`-p 8787:4566`), or run native with `$env:SIMULITH_PORT='8787'` and use matching `--endpoint-url http://127.0.0.1:8787` on every AWS call. **`SIMULITH_PORT` does not change `simulith verify`’s default** — pass `--endpoint http://127.0.0.1:<port>` or set `SIMULITH_ENDPOINT`. Confirm with `Invoke-WebRequest http://127.0.0.1:<port>/health` or `simulith verify dynamodb --skip-aws --endpoint http://127.0.0.1:<port>`. |
| **Windows:** `bind: access forbidden` on `:4566` | Hyper-V reserves **4486–4585**. Admin PowerShell: `net stop winnat` → `netsh int ipv4 set dynamicport tcp start=49152 num=16384` → `net start winnat` → restart Docker Desktop; then `docker run` per [docker.md](docker.md) |
| `simulith seed` / `reset` fails with DB locked | Stop the running server first |
| Console shows **Unavailable** | Ensure runtime is healthy; container must be named `simulith` on the same network |
| AWS CLI errors | Install AWS CLI v2; set `--region us-east-1` and `--endpoint-url` on every command |
| SSM `ValidationException` … must begin with a forward slash` (Git Bash) | MSYS rewrites `/app/...` to `C:/Program Files/Git/app/...`. Before AWS CLI: `export MSYS2_ARG_CONV_EXCL="*"` or `export MSYS_NO_PATHCONV=1` |
| Docker health check fails | See [docker.md](docker.md) |
| `go: command not found` (native path only) | Install Go 1.25+, reopen terminal |

---

## Appendix: native from source

For **contributors** building from the public repository ([simulith/simulith](https://github.com/simulith/simulith), Apache-2.0 — see [LICENSE](https://github.com/simulith/simulith/blob/main/LICENSE) and [CONTRIBUTING](https://github.com/simulith/simulith/blob/main/CONTRIBUTING.md)):

```bash
git clone https://github.com/simulith/simulith.git
cd simulith/runtime
go run ./cmd/simulith seed    # server must be stopped
go run ./cmd/simulith start
```

Workshop Compose (build from a clone): `docker compose -f docker-compose.all-in-one.yml up --build` — see [console.md](console.md).

---

## Related

- Full doc index: [README.md](README.md)
- Product site: [simulith.dev](https://simulith.dev)
