# Terraform integration — Simulith runtime

Use the **`hashicorp/aws` provider** to provision **DynamoDB**, **SQS**, **SNS**, **SSM Parameter Store**, **S3**, and **Lambda** resources against Simulith locally.

> **New to Simulith?** Complete the [Quickstart](quickstart.md) first (run server on port **4566**).

This guide is the **canonical IaC reference**. Examples live under [`examples/terraform/`](examples/terraform/), organized by service:

| Service | Path | Apply on Simulith |
| --- | --- | --- |
| DynamoDB (demo) | [`dynamodb/music/`](examples/terraform/dynamodb/music/) | Yes |
| DynamoDB (user table) | [`dynamodb/user-table/`](examples/terraform/dynamodb/user-table/) | Yes (PK only) |
| SQS | [`sqs/`](examples/terraform/sqs/) | Yes |
| SSM Parameter Store | [`ssm/`](examples/terraform/ssm/) | Yes |
| S3 | [`s3/`](examples/terraform/s3/) · [`s3/terraform-state-min/`](examples/terraform/s3/terraform-state-min/) · [`s3/multi-root-min/`](examples/terraform/s3/multi-root-min/) | Yes — bucket + objects; remote-state bootstrap; multi-root `terraform_remote_state` |
| Lambda | [`lambda/`](examples/terraform/lambda/) | Yes — function + SQS ESM; env vars + config update on re-apply |
| API Gateway | [`apigateway/`](examples/terraform/apigateway/) | Yes — REST API + Lambda proxy + stage |
| Secrets Manager | [`secretsmanager/`](examples/terraform/secretsmanager/) · [`secrets/`](examples/terraform/secrets/) | Yes — secret + version; production secrets/ root twin |
| Cognito | [`cognito/`](examples/terraform/cognito/) | Yes — user pool + client + group + OPTIONAL software-token MFA |
| SES | [`ses/`](examples/terraform/ses/) | Yes — email identity + template |
| SNS | [`sns/`](examples/terraform/sns/) | Yes — topic + SQS subscription |
| EventBridge | [`eventbridge/`](examples/terraform/eventbridge/) | Yes — rate rule + Lambda target |
| CloudWatch Logs | [`cloudwatch/`](examples/terraform/cloudwatch/) | Yes — log group apply + destroy |
| CloudWatch Metrics | [`cloudwatch-metrics/`](examples/terraform/cloudwatch-metrics/) | Yes — custom metric apply + destroy |
| CloudWatch Alarms | [`cloudwatch-alarms/`](examples/terraform/cloudwatch-alarms/) | Yes — metric alarm apply + destroy |
| CloudWatch Dashboards | [`cloudwatch-dashboards/`](examples/terraform/cloudwatch-dashboards/) | Yes — dashboard apply + destroy |

For imperative examples see [AWS CLI examples](aws-cli-examples.md) and [SDK examples](sdk-examples.md). **Honest integration examples** (AWS-derived Terraform + CLI): [below](#honest-integration-examples).

**What works vs what does not:** each service guide (for example [dynamodb.md](dynamodb.md)) plus the [compatibility matrix](compatibility-matrix.md).

---

## Prerequisites

- Simulith running ([quickstart](quickstart.md) — native `:4566`, Docker, or **all-in-one Console** on `:9080`)
- [Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.6
- Optional: [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) to verify resources after apply

Simulith accepts dummy credentials when SigV4 validation is off (default).

---

## Endpoint matrix

Terraform, the AWS CLI, and the **Simulith Console** must target the **same** runtime. Mixed endpoints create tables in one SQLite DB while the Console lists another.

| How you run Simulith | Terraform / CLI endpoint | Console |
| --- | --- | --- |
| **Docker all-in-one** (`docker-compose.all-in-one.yml`) | `http://127.0.0.1:9080/runtime` | http://localhost:9080/dynamodb |
| Native (`go run ./cmd/simulith start`) | `http://127.0.0.1:4566` | N/A (or dev overlay on `:9080` + `:4566`) |
| Docker + published `:4566` (`docker-compose.yml` or `all-in-one.runtime-port.yml`) | `http://127.0.0.1:4566` | `:9080` Console proxies same container if all-in-one |

**User-table defaults:** [`terraform.tfvars.example`](examples/terraform/dynamodb/user-table/terraform.tfvars.example) uses `:9080/runtime` (all-in-one). For native / host `:4566`, use [`terraform.tfvars.native.example`](examples/terraform/dynamodb/user-table/terraform.tfvars.native.example).

Quick check — list tables on both URLs; only one should show your Terraform table if endpoints were mismatched:

```bash
aws dynamodb list-tables --endpoint-url http://127.0.0.1:4566 --region us-east-1
aws dynamodb list-tables --endpoint-url http://127.0.0.1:9080/runtime --region us-east-1
```

See [console.md](console.md) for the all-in-one Compose command.

### Workspaces and `-var-file` (Simulith vs real AWS)

Modules [`user-table`](examples/terraform/dynamodb/user-table/), [`sqs`](examples/terraform/sqs/), and [`ssm/parameters`](examples/terraform/ssm/parameters/) use the **same** `.tf` for Simulith and AWS. Separate **targets** with:

1. **Terraform workspace** — isolates state (`default` = local, `aws` = real AWS).
2. **`-var-file`** — picks Simulith vs AWS credentials/endpoints.

Create the AWS workspace once with **`terraform workspace new aws`** (there is no `workspace create` subcommand), or use **`terraform workspace select -or-create aws`**.

Terraform **auto-loads only** `terraform.tfvars` and `*.auto.tfvars`. Named files require **`-var-file=...`**.

| Target | Workspace | Var file (examples) |
| --- | --- | --- |
| Simulith (Docker all-in-one) | `default` | `terraform.tfvars` or `dev.tfvars` |
| Simulith (`:4566`) | `default` | `*.native.example` → local tfvars |
| AWS dev | `aws` | `terraform.aws-dev.tfvars` (DDB, SQS) · `dev.aws.tfvars` (SSM parameters) |
| AWS prod (SSM parameters) | `aws` | `prod.tfvars` (SSM parameters) |

> **Pitfall:** `terraform workspace select aws` + bare `terraform apply` still loads **`terraform.tfvars`** if present — usually Simulith settings. Always pass the AWS `-var-file`.

Module READMEs: [`user-table`](examples/terraform/dynamodb/user-table/README.md) · [`sqs`](examples/terraform/sqs/README.md) · [`ssm/parameters`](examples/terraform/ssm/parameters/README.md).

---

## Provider configuration

Point the AWS provider at Simulith with **custom endpoints** and **skip** flags so Terraform does not call real AWS metadata services.

```hcl
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "secret"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    dynamodb = "http://127.0.0.1:4566"
    sqs      = "http://127.0.0.1:4566"
    ssm      = "http://127.0.0.1:4566"
    s3       = "http://127.0.0.1:4566"
    lambda   = "http://127.0.0.1:4566"
  }
}
```

| Setting | Value |
| --- | --- |
| Endpoint (native / `:4566` published) | `http://127.0.0.1:4566` |
| Endpoint (Docker all-in-one) | `http://127.0.0.1:9080/runtime` |
| Region | `us-east-1` |
| Credentials | `test` / `secret` |

See [Endpoint matrix](#endpoint-matrix) above. Docker **all-in-one** does not publish `:4566` on the host by default — use the Console proxy URL for Terraform so resources appear in the Console DynamoDB panel.

There is **no Simulith-specific Terraform provider** — use `hashicorp/aws` with endpoints, the same pattern LocalStack and similar tools use.

### AWS shared config profile (recommended for validator checkouts)

With **`hashicorp/aws` ≥ 5.65**, Terraform reads **`endpoint_url`** from a named profile in `~/.aws/config` — no duplicate `provider "aws"` overlay file required.

```ini
# ~/.aws/config
[profile simulith]
region = us-east-1
endpoint_url = http://127.0.0.1.sslip.io:4566
s3 =
    endpoint_url = http://127.0.0.1.sslip.io:4566
    use_path_style = true
```

```powershell
$env:AWS_PROFILE = "simulith"
$env:AWS_SDK_LOAD_CONFIG = "1"
terraform init -backend-config=backend.simulith.hcl -reconfigure
terraform plan -var-file=dev.tfvars -parallelism=1
```

Legacy per-module `simulith_override.tf` overlays are optional.

### S3 remote state backend (`backend.simulith.hcl`)

Modules written for **real AWS** often declare `backend "s3"` in `state.tf` (bucket + lock table only — no Simulith endpoint). The **AWS provider** and the **Terraform backend** are configured separately:

| Layer | Purpose | Simulith setup |
| --- | --- | --- |
| **Provider** | Create/update AWS resources (VPC, RDS, …) | `[profile simulith]` in `~/.aws/config` or project `.aws/config` + `AWS_PROFILE=simulith` |
| **Backend S3** | Store `.tfstate` + DynamoDB lock | `terraform init -backend-config=backend.simulith.hcl -reconfigure` |

**Canonical file:** [`examples/terraform/multi-root-green-path/backend.simulith.hcl`](examples/terraform/multi-root-green-path/backend.simulith.hcl)

It points the S3 backend at Simulith (`127.0.0.1.sslip.io:4566`), enables path-style S3, and uses dummy credentials. **Do not commit this file into customer `.tf` modules** — pass it only at `init` time (same pattern as LocalStack / other emulators).

**In this repo** (green-path roots under `multi-root-green-path/`):

```bash
terraform init -backend-config=backend.simulith.hcl -reconfigure
```

**External checkout** (your own multi-root IaC — **recommended**):

1. Copy `backend.simulith.hcl` once into your infrastructure tree, e.g. `infrastructure/backend.simulith.hcl`.
2. Bootstrap state bucket locally (`terraformState/` with **local** backend) if your project uses that pattern.
3. From each module with `backend "s3"`:

```bash
cd infrastructure/vpc   # example
terraform init -backend-config=../backend.simulith.hcl -reconfigure
terraform plan -var-file=dev.tfvars -parallelism=1
```

**Windows paths:** use `C:/Projects/.../backend.simulith.hcl` (forward slashes), not `/c/Projects/...`, when `-backend-config` fails to read the file.

**All-in-one Console (`:9080/runtime`):** copy the file and change both `endpoints` values to `http://127.0.0.1:9080/runtime`.

**Not needed for:** modules without `backend "s3"`, or the first `terraformState/` bootstrap apply (local backend until the Simulith bucket exists).

See also [Multi-root apply (S3 backend + remote state)](#multi-root-apply-s3-backend--remote-state).

---

## DynamoDB — `aws_dynamodb_table`

Hash key only, on-demand billing. Mirrors the Music table from [AWS CLI examples](aws-cli-examples.md#dynamodb).

```hcl
resource "aws_dynamodb_table" "music" {
  name         = "Music-tf"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "Artist"

  attribute {
    name = "Artist"
    type = "S"
  }
}
```

**GSI / LSI:** supported when defined at **CreateTable** — Query with `IndexName` (supported subset). **User table green path:** [`dynamodb/user-table/`](examples/terraform/dynamodb/user-table/) — GSIs, tags, SSE, PITR metadata, deletion protection (`environment=prod`). **Not supported:** streams, TTL, real PITR restore.

See [dynamodb.md](dynamodb.md) for expression limits and AWS deviations.

---

## SQS — `aws_sqs_queue`

Standard queue only (no FIFO):

```hcl
resource "aws_sqs_queue" "app" {
  name = "app-queue-tf"
}
```

Queue URLs follow: `http://{host}/000000000000/{queueName}` (e.g. `http://127.0.0.1:9080/runtime/...` via all-in-one proxy, or `:4566` native).

Runnable module: [`examples/terraform/sqs/`](examples/terraform/sqs/) — `use_simulith_endpoint`, workspaces (`default` / `aws`), `terraform.aws-dev.tfvars` for real AWS.

**GetQueueAttributes** is implemented, so `terraform apply` succeeds. **`terraform destroy`**: **DeleteQueue** tombstones the queue (~60s grace); the provider polls until **GetQueueAttributes** returns **`QueueDoesNotExist`**. On Simulith expect **~60–90 seconds** (provider timeout default: 3m). JSON responses map tombstone expiry to shape **`QueueDoesNotExist`** for the HashiCorp waiter.

Use `-parallelism=1` if applying DynamoDB and SQS in one run (SQLite).

See [sqs.md](sqs.md) for protocol notes and error codes.

---

## SSM — `aws_ssm_parameter`

String parameters under a path prefix (twelve-factor style `/app/<env>/...`):

```hcl
resource "aws_ssm_parameter" "log_level" {
  name  = "/app/tf-demo/log-level"
  type  = "String"
  value = "debug"
}
```

Read existing parameters by path prefix (after [`simulith seed`](seed.md)):

```hcl
data "aws_ssm_parameters_by_path" "demo" {
  path      = "/app/demo"
  recursive = true
}
```

Runnable modules: [`examples/terraform/ssm/`](examples/terraform/ssm/) (minimal `/app/tf-demo/*`) · [`examples/terraform/ssm/parameters/`](examples/terraform/ssm/parameters/) (26× `/SIMULITH/DEV/*` locally). **DeleteParameter** is implemented — `terraform destroy` removes managed parameters. Use **`-parallelism=1`** on apply and destroy (SQLite). Console SSM browse paginates `GetParametersByPath` (10 per page).

See [ssm.md](ssm.md) and [aws-cli-examples.md — SSM](aws-cli-examples.md#ssm-parameter-store) for CLI equivalents and Git Bash path notes (`MSYS2_ARG_CONV_EXCL="*"`).

---

## S3 — `aws_s3_bucket` + `aws_s3_object`

Bucket creation, object upload, and clean destroy:

```hcl
resource "aws_s3_bucket" "app" {
  bucket        = "app-assets-tf"
  force_destroy = true  # delete objects before bucket on terraform destroy
}

resource "aws_s3_object" "config" {
  bucket       = aws_s3_bucket.app.id
  key          = "config/app.json"
  content      = jsonencode({ environment = "local" })
  content_type = "application/json"
}
```

> **Required:** `s3_use_path_style = true` in the provider when pointing at Simulith. The provider's post-create read cycle calls `HeadBucket`, `GetBucketLocation`, `GetBucketVersioning`, and several other configuration reads — all handled by Simulith with sensible empty stubs.

Runnable module: [`examples/terraform/s3/`](examples/terraform/s3/) — 1 bucket + 2 objects, workspace isolation (`default` / `aws`).

```bash
cd runtime/examples/terraform/s3
cp terraform.tfvars.example terraform.tfvars   # once; set simulith_endpoint
terraform init && terraform apply
terraform destroy
```

See [s3.md](s3.md) for API coverage and [examples/terraform/s3/README.md](examples/terraform/s3/README.md) for full walkthrough.

---

## Green path IaC

**Green path** = `terraform init` → `apply` → optional CLI verify → **`terraform destroy`** completes without `simulith reset` + `terraform state rm` workarounds. Simulith implements the delete APIs Terraform expects locally.

### Module matrix

| Module | Apply | Destroy | Simulith APIs used |
| --- | --- | --- | --- |
| [`dynamodb/music/`](examples/terraform/dynamodb/music/) | Green | Green | CreateTable, DescribeTable, DeleteTable |
| [`dynamodb/user-table/`](examples/terraform/dynamodb/user-table/) | Green | Green | CreateTable + GSIs, UpdateTable (SSE/deletion protection), UpdateContinuousBackups (PITR metadata), tags |
| [`sqs/`](examples/terraform/sqs/) | Green | Green | CreateQueue, GetQueueAttributes, DeleteQueue — destroy ~60–90s on Simulith |
| [`ssm/`](examples/terraform/ssm/) | Green | Green | PutParameter, GetParameter, DescribeParameters, DeleteParameter — `-parallelism=1` |
| [`ssm/parameters/`](examples/terraform/ssm/parameters/) | Green | Green | 26 params; `dev.tfvars` / `dev.aws.tfvars`; `-parallelism=1` |
| [`s3/`](examples/terraform/s3/) | Green | Green | CreateBucket, HeadBucket, GetBucketLocation, GetBucketVersioning, PutObject, HeadObject, DeleteObject, DeleteBucket — `s3_use_path_style = true` |
| [`lambda/`](examples/terraform/lambda/) | Green | Green | CreateFunction, GetFunction, DeleteFunction, CreateQueue, GetQueueAttributes, DeleteQueue, Create/List/Get/DeleteEventSourceMapping |
| [`apigateway/`](examples/terraform/apigateway/) | Green | Green | RestApi CRUD reads/deletes, resource/method/integration, deployment/stage, Lambda AddPermission/RemovePermission/GetPolicy — `-parallelism=1` |
| [`secretsmanager/`](examples/terraform/secretsmanager/) | Green | Green | CreateSecret, DescribeSecret, PutSecretValue, GetSecretValue, DeleteSecret — `-parallelism=1` |
| [`secrets/`](examples/terraform/secrets/) | Green | Green | KMS + SM secret + SM VPC endpoint; outputs `secret_name` / `secrets_manager_sg` |
| [`cognito/`](examples/terraform/cognito/) | Green | Green | User pool + client + group; Set/Get UserPoolMfaConfig; JWKS at `/{poolId}/.well-known/jwks.json` |
| [`ses/`](examples/terraform/ses/) | Green | Green | Identity + OTP template; outputs `from_email` / `otp_template_name` |
| [`sns/`](examples/terraform/sns/) | Green | Green | CreateTopic, SetTopicAttributes, GetTopicAttributes, Subscribe, GetSubscriptionAttributes, Unsubscribe, DeleteTopic; SQS CreateQueue + DeleteQueue |
| [`eventbridge/`](examples/terraform/eventbridge/) | Green | Green | PutRule rate + PutTargets Lambda; schedule poller InvokeSync |
| [`vpc/network-min/`](examples/terraform/vpc/network-min/) | Green | Green | VPC, IGW, route tables, gateway endpoints, subnet, SG — `-parallelism=1` |
| [`ec2/instance-min/`](examples/terraform/ec2/instance-min/) | Green | Green | VPC, subnet, SG, `aws_instance` metadata — `-parallelism=1` |
| [`ec2/asg-min/`](examples/terraform/ec2/asg-min/) | Green | Green | Launch template + ASG — `ec2` + `autoscaling` endpoints — `-parallelism=1` |
| [`multi-root-green-path/`](examples/terraform/multi-root-green-path/) | Green | Green | Production chain: bootstrap → **01-vpc** → **02-subnets** → **03-secrets** → **04-postgresdb** → **05-proxydb** → **06-ses** → **07-cognito** → **08-parameters** → **09-dynamodb** → **10-web** via S3 remote state — `-parallelism=1` |
| [`vpc-root/`](examples/terraform/vpc-root/) | Green | Green | Production **vpc/** root: VPC + IGW + RTs + S3/DDB gateway endpoints; outputs `vpc_id` / `vpc_cidr_block` / route table IDs — `-parallelism=1` |
| [`subnets/`](examples/terraform/subnets/) | Green | Green | 6 database subnets + RT associations; outputs `database_subnet_*_id` / `vpc_id` |
| [`postgresdb/`](examples/terraform/postgresdb/) | Green | Green | RDS Postgres + subnet/param groups + DB SG; outputs `postgres_db_*` — `-parallelism=1`; **Docker required** |
| [`proxydb/`](examples/terraform/proxydb/) | Green | Green | RDS Proxy + IAM; outputs `rds_proxy_*` — `-parallelism=1`; **Docker required** |
| [`vpc/interface-endpoint-min/`](examples/terraform/vpc/interface-endpoint-min/) | Green | Green | Interface Secrets Manager endpoint (stub ENI/DNS) — `-parallelism=1` |
| [`vpc/nat-gateway-min/`](examples/terraform/vpc/nat-gateway-min/) | Green | Green | EIP + NAT Gateway + private default route — `-parallelism=1` |
| [`vpc/network-acl-min/`](examples/terraform/vpc/network-acl-min/) | Green | Green | Custom Network ACL + subnet association — `-parallelism=1` |
| [`rds/postgres-min/`](examples/terraform/rds/postgres-min/) | Green | Green | Embedded VPC + DB subnet group, parameter group, Postgres sidecar instance — `-parallelism=1`; **Docker required** |
| [`rds/vpc-rds-proxy-min/`](examples/terraform/rds/vpc-rds-proxy-min/) | Green | Green | Single-root VPC + KMS + SM + RDS + Proxy — `-parallelism=1`; **Docker required** |
| [`kms/cmk-min/`](examples/terraform/kms/cmk-min/) | Green | Green | CMK + alias + secret + `enable_key_rotation` — `-parallelism=1` |
| [`route53/zone-min/`](examples/terraform/route53/zone-min/) | Green | Green | Hosted zone + A/CNAME records — `-parallelism=1`; `endpoints { route53 }` |
| [`acm/cert-min/`](examples/terraform/acm/cert-min/) | Green | Green | ACM cert + Route 53 DNS validation — `-parallelism=1`; `endpoints { acm, route53 }` |
| [`cloudfront/cdn-min/`](examples/terraform/cloudfront/cdn-min/) | Green | Green | S3 + OAC + distribution + Route 53 CNAME — `-parallelism=1`; `endpoints { s3, cloudfront, route53 }` |
| [`cloudfront/web-prod-min/`](examples/terraform/cloudfront/web-prod-min/) | Green | Green | S3 + PAB + bucket policy + OAC + ACM viewer cert + `Managed-CachingOptimized` + IPv6 + SPA errors + tags + Route 53 — `-parallelism=1`; `endpoints { s3, cloudfront, route53, acm }` |
| [`cloudwatch/`](examples/terraform/cloudwatch/) | Green | Green | `aws_cloudwatch_log_group` — `-parallelism=1`; `endpoints { logs }` |
| [`cloudwatch-metrics/`](examples/terraform/cloudwatch-metrics/) | Green | Green* | `PutMetricData` via `terraform_data` + AWS CLI — `-parallelism=1`; `endpoints { cloudwatch }`; destroy leaves datapoints |
| [`cloudwatch-alarms/`](examples/terraform/cloudwatch-alarms/) | Green | Green | `aws_cloudwatch_metric_alarm` — `-parallelism=1`; `endpoints { cloudwatch }` |
| [`lambda-vpc-rds/transaction-min/`](examples/terraform/lambda-vpc-rds/transaction-min/) | Green | Green | Composes `rds/vpc-rds-proxy-min` + Lambda VpcConfig probe — `-parallelism=1`; **Docker required** |

### + modules (apply local — formal green path pending)

| Module | Apply | Destroy | Simulith APIs used |
| --- | --- | --- | --- |
| [`rds/proxy-min/`](examples/terraform/rds/proxy-min/) | Local | TBD | DB proxy + target registration |
| [`iam/proxy-roles-min/`](examples/terraform/iam/proxy-roles-min/) | Local | TBD | Role, policy, attach |
| [`iam/lambda-roles-min/`](examples/terraform/iam/lambda-roles-min/) | Green | Green | Lambda trust + inline `aws_iam_role_policy` |
| [`lambda-vpc-rds/full-stack-min/`](examples/terraform/lambda-vpc-rds/full-stack-min/) | Local | TBD | Legacy self-contained stack; prefer **`transaction-min/`** |

Index: [`examples/terraform/README.md`](examples/terraform/README.md).

### Walkthrough (any module)

1. Start Simulith — [quickstart](quickstart.md) or [console.md](console.md) (all-in-one: `http://127.0.0.1:9080/runtime` for Terraform).
2. `cd` into a module directory (e.g. `runtime/examples/terraform/dynamodb/music`).
3. `terraform init && terraform apply` — type `yes`.
4. Optional: verify with AWS CLI (see [Verify resources](#verify-resources) below).
5. **`terraform destroy`** — type `yes`. Resource removed from Simulith; Terraform state empty. For the SSM module, use **`terraform destroy -parallelism=1`** (same as apply).

Use **`-parallelism=1`** for the SSM example (apply and destroy), the **API Gateway** example (SQLite contention), and when applying multiple services in one run.

---

## Honest integration examples

Examples derived from AWS documentation, trimmed to Simulith's **documented subset**. Each README cites the AWS source and lists limits.

| Pattern | Terraform | AWS CLI | Notes |
| --- | --- | --- | --- |
| Lambda create + config patch + invoke | [`lambda/`](examples/terraform/lambda/) | [`aws-cli/lambda/`](examples/aws-cli/lambda/) | Re-apply after changing `environment_variables` → `UpdateFunctionConfiguration` |
| Lambda Go (`provided.al2023`) | — | [`aws-cli/lambda-go/`](examples/aws-cli/lambda-go/) | Build `bootstrap` with `go`; invoke without Node |
| Lambda Java (`java17`) | — | [`aws-cli/lambda-java/`](examples/aws-cli/lambda-java/) | Compile `App.class` with `javac`; handler `App::handleRequest` |
| API Gateway → Lambda HTTP | [`apigateway/`](examples/terraform/apigateway/) | — | `curl $(terraform output -raw invoke_url)` after apply |
| Secrets Manager → Lambda env | [`secretsmanager-lambda/`](examples/terraform/secretsmanager-lambda/) | [`aws-cli/secretsmanager/`](examples/aws-cli/secretsmanager/) | `aws_secretsmanager_secret_version` data source → `environment.variables`; re-apply after secret rotation |
| DynamoDB + SQS fan-out | [`dynamodb-sqs/`](examples/terraform/dynamodb-sqs/) | [`aws-cli/dynamodb-sqs/`](examples/aws-cli/dynamodb-sqs/) | PutItem + SendMessage dual-write; no DynamoDB Streams |
| S3 object lifecycle | [`s3/`](examples/terraform/s3/) | [`aws-cli/s3/`](examples/aws-cli/s3/) | put/head/get/list/copy/delete-objects via `s3api` |
| S3 multi-root remote state | [`s3/multi-root-min/`](examples/terraform/s3/multi-root-min/) | — | Bootstrap → `backend "s3"` apply → `terraform_remote_state` |
| S3 → Lambda notification | [`s3-lambda/`](examples/terraform/s3-lambda/) | [`aws-cli/s3-lambda/`](examples/aws-cli/s3-lambda/) | Bucket notification + PutObject → async Lambda |
| SSM parameters path | [`ssm/parameters/`](examples/terraform/ssm/parameters/) | [`aws-cli/ssm/`](examples/aws-cli/ssm/) | `aws_ssm_parameters_by_path` refresh + GetParametersByPath CLI |

**Smoke (local CI / validation):**

```bash
# Simulith must be on :4566, or use --managed
node runtime/scripts/run-terraform-examples-smoke.mjs --managed
node runtime/scripts/run-terraform-examples-smoke.mjs --module lambda
node runtime/scripts/run-terraform-examples-smoke.mjs --module secretsmanager-lambda
node runtime/scripts/run-terraform-examples-smoke.mjs --module dynamodb-sqs
node runtime/scripts/run-terraform-examples-smoke.mjs --module s3
node runtime/scripts/run-terraform-examples-smoke.mjs --module s3-lambda
node runtime/scripts/run-terraform-examples-smoke.mjs --module ssm-path
node runtime/scripts/run-terraform-examples-smoke.mjs --module iam-lambda-roles-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module kms-cmk-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module route53-zone-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module acm-cert-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module cloudfront-cdn-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module s3-terraform-state-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module s3-multi-root-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module rds-vpc-rds-proxy-min
node runtime/scripts/run-terraform-examples-smoke.mjs --module lambda-transaction-min
```

`s3-terraform-state-min` apply waits ~55s on `aws_s3_bucket_lifecycle_configuration` (provider v5 polls 10 matching GETs). That is expected, not a hang. `s3-multi-root-min` includes that bootstrap plus two downstream roots.

### Multi-root apply (S3 backend + remote state)

[`s3/multi-root-min/`](examples/terraform/s3/multi-root-min/) applies a **network** root whose state lives in the bootstrap bucket, then a **dependent** root that reads `vpc_id` via `data.terraform_remote_state` with **no in-file endpoints** (env only).

Allowed delta vs AWS (endpoint / creds only):

| Surface | How |
| --- | --- |
| `backend "s3"` | `terraform init -backend-config=endpoints=…` (no endpoints in `.tf`) |
| AWS provider | `use_simulith_endpoint` in first-party examples, or a gitignored `*_override.tf` on unmodified roots |
| `data.terraform_remote_state` | Env: `AWS_ENDPOINT_URL` / `AWS_ENDPOINT_URL_S3` / `AWS_ENDPOINT_URL_DYNAMODB` (+ creds). **No `endpoints`, skip_*, or `use_path_style` in `.tf`.** STS `GetCallerIdentity` is stubbed (account `000000000000`). Use a **hostname** that wildcard-resolves to loopback (`localhost` on macOS/Linux; `127.0.0.1.sslip.io` on Windows). A raw IP makes Terraform request `http://<bucket>.<ip>/`, which does not resolve. **`-backend-config` does not apply** to this data source. |

Do not copy a customer Terraform tree into this repo. Remaining AWS gaps from that discovery: packet NAT/IGW/NACL data plane (product out of scope). Interface endpoints, NAT Gateway, and Network ACL **metadata** shipped. KMS `enable_key_rotation` shipped. RDS `ModifyDBParameterGroup` shipped. RDS `ModifyDBInstance` backup/maintenance metadata shipped. RDS `ModifyDBProxy` idle/pool metadata shipped. IAM inline role policies (`PutRolePolicy` / `aws_iam_role_policy`) shipped. Cognito pool MFA config (`SetUserPoolMfaConfig`) shipped. CloudFront managed cache policies (`ListCachePolicies` / `GetCachePolicy`) shipped (v0.127.0). CloudFront distribution tags / IPv6 / SPA errors shipped (v0.128.0). Cognito user pool tags (`TagResource` / `ListTagsForResource`) shipped (v0.129.0). Cognito app client settings (`UpdateUserPoolClient`) shipped (v0.130.0). Cognito custom schema (`AddCustomAttributes` / `SchemaAttributes`) shipped (v0.131.0). Cognito `ListUsers` shipped (v0.132.0). Cognito Lambda triggers + domain Terraform depth shipped. Cognito PreSignUp Lambda trigger shipped. Parameters root Terraform green path shipped. SES root Terraform green path shipped. Secrets root Terraform green path shipped. Subnets root Terraform green path shipped. Postgresdb root Terraform green path shipped. Proxydb root Terraform green path shipped. Vpc root Terraform green path shipped. Production multi-root Terraform green path shipped. Multi-root chain through **08-parameters** shipped. RDS Proxy endpoint in remote state — `CreateDBProxy` pre-allocates local endpoint for unmodified `parameters/` remote state.

**Layer 2 — generic eleven-step chain:** [`multi-root-green-path/`](examples/terraform/multi-root-green-path/) — T2 full-chain PASS (v0.153.0+). Helper: `run-t2-full-chain.ps1`.

Unmodified customer Terraform is validated **externally** (local checkout, endpoint/creds only). Do not copy customer trees or Serverless deploy scripts into this repo.

### When to use `simulith reset`

Use [`simulith reset`](persistence.md) for **non-Terraform** experiments (CLI smoke, manual tables, seed fixtures) or orphaned resources **outside** Terraform state. It is **not** required to tear down the shipped example modules after a normal apply.

If destroy fails: check Simulith is running, endpoint matches the provider, and no other process holds the SQLite DB lock. **SQS:** wait up to ~90s on Simulith; if timeout at 3m, rebuild runtime (JSON `QueueDoesNotExist` for destroy waiter) or `terraform state rm aws_sqs_queue.<name>`. **SSM parameters:** use `-parallelism=1`; Console path `/SIMULITH/DEV` for Terraform-managed params.

### Import existing resources

**DynamoDB tables** — supported for tables that already exist locally (e.g. after `simulith seed` or a manual CreateTable):

```bash
cd runtime/examples/terraform/dynamodb/music
terraform init

# Table must exist locally; import ID is the table name
terraform import aws_dynamodb_table.music Music-tf

terraform plan    # expect no drift for matching schema
terraform destroy # removes table when done
```

**ListTables** supports discovery; import binds Terraform state to an existing table name.

**SQS queues** — `terraform import aws_sqs_queue.<name> <queue-url>` may work when the queue exists; not validated as part of the documented green-path examples — prefer apply with a new queue name.

**SSM parameters** — supported when the parameter already exists locally (CLI, seed, or manual PutParameter). Import ID is the **parameter name** (leading `/`):

```bash
cd runtime/examples/terraform/ssm
terraform init

# Parameter must exist locally, e.g. after CLI PutParameter or simulith seed
terraform import aws_ssm_parameter.log_level /app/tf-demo/log-level

terraform plan -parallelism=1   # expect no drift when value/type match main.tf
terraform destroy -parallelism=1
```

**DescribeParameters** (Name Equals/BeginsWith) and **GetParameter** return **`Tier: Standard`** and **`DataType: text`** for String parameters — required for `hashicorp/aws` ~> 5.x provider refresh.

Prod-only attributes (FIFO SQS, batch SSM edge cases). The **user-table** module is green on Simulith with full prod shape — full command walkthrough (Go, Docker, Terraform, **`batch-write-item` seed**): [`dynamodb/user-table/`](examples/terraform/dynamodb/user-table/README.md).

---

## Apply and destroy

Minimal DynamoDB demo: [`examples/terraform/dynamodb/music/`](examples/terraform/dynamodb/music/).

```bash
cd runtime/examples/terraform/dynamodb/music
terraform init
terraform apply
```

Review the plan, type `yes`. Outputs include `table_name`.

### Teardown

Prefer **`terraform destroy`** — see [Green path IaC](#green-path-iac). `terraform destroy` removes the table via Simulith **DeleteTable** (immediate, same intent as AWS). If destroy hangs, check that Simulith is running and the endpoint matches the provider.

```bash
terraform destroy
```

For a clean slate **outside** Terraform-managed resources, use [`simulith reset`](persistence.md) — not required for example module teardown.

---

## Verify resources

After apply, confirm with AWS CLI (same endpoint as the provider — see [Endpoint matrix](#endpoint-matrix)):

```bash
# Native / :4566
export AWS_ENDPOINT=http://127.0.0.1:4566
# Docker all-in-one
# export AWS_ENDPOINT=http://127.0.0.1:9080/runtime
export AWS_DEFAULT_REGION=us-east-1

aws dynamodb describe-table --table-name Music-tf \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

For SQS queues created via [CLI](aws-cli-examples.md#sqs) or [SDK](sdk-examples.md), use `get-queue-url` similarly.

For SSM parameters created via Terraform or [CLI](aws-cli-examples.md#ssm-parameter-store):

```bash
aws ssm get-parameters-by-path --path /app/tf-demo --recursive \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Or use the [SDK examples](sdk-examples.md) with the same endpoint.

---

## Known limitations (summary)

| Area | Simulith |
| --- | --- |
| DynamoDB ListTables | **Available** — discovery; supports import workflow |
| DynamoDB DeleteTable | **Available** — **`terraform destroy`** green on example modules |
| DynamoDB `terraform import` | **Documented** for table name → `aws_dynamodb_table` |
| DynamoDB GSI / LSI | **Query with IndexName** when indexes defined at CreateTable or added via **UpdateTable** (supported subset) |
| DynamoDB UpdateTable | **Available** — billing, SSE, deletion protection, stream metadata, GSI add/update/delete |
| DynamoDB streams / PITR restore / TTL | Not supported (PITR **metadata** APIs shipped for Terraform) |
| SQS FIFO queues | Not supported |
| SQS GetQueueAttributes | **Available** — `aws_sqs_queue` apply supported |
| SQS DeleteQueue / terraform destroy | **Available** — deleting tombstone window for provider poll |
| Resource tags | **Available** — DynamoDB table tags via TagResource / ListTagsOfResource |
| Parallel apply | Use `-parallelism=1` if applying DDB + SQS in one module (SQLite contention) |
| SSM Parameter Store | Put/Get/Delete + GetParameters/GetParametersByPath; examples [`ssm/`](examples/terraform/ssm/); see [ssm.md](ssm.md) |
| SSM DescribeParameters | **Supported filters** (Name Equals/BeginsWith) — Terraform `aws_ssm_parameter` refresh |
| SSM DeleteParameters (batch) | **Available** — up to 10 names; partial `InvalidParameters` |
| SSM terraform import | **Documented** — parameter name → `aws_ssm_parameter` |
| S3 `aws_s3_bucket` | **Available** — `CreateBucket`, `HeadBucket`, `GetBucketLocation/Versioning/ACL/Accelerate`, stub config reads; `s3_use_path_style = true` required |
| S3 `aws_s3_object` | **Available** — `PutObject`, `HeadObject`, `DeleteObject`; single-part only |
| S3 `force_destroy` | **Available** — ListObjectsV2 or ListObjectVersions, then DeleteObjects, then DeleteBucket |
| S3 object version IDs / ACL writes | **ListObjectVersions** + current-object version IDs. Overwrite replaces the current version (no noncurrent history). ACL writes not supported. |
| S3 multipart upload | Available (CLI/SDK); not used by default Terraform `aws_s3_object` |
| Lambda `aws_lambda_function` + SQS ESM | **Available** — green path [`lambda/`](examples/terraform/lambda/) |
| IAM / VPC | Out of scope |

Full deviation tables:

- [dynamodb.md — Local behavior deviations](dynamodb.md#local-behavior-deviations)
- [sqs.md — Deviations from AWS](sqs.md#deviations-from-aws)
- [ssm.md — Deviations from AWS](ssm.md#deviations-from-aws)

---

## Alternatives to Terraform

| Approach | When to use |
| --- | --- |
| [`simulith seed`](seed.md) | Curated Demo table + demo-queue + demo-bucket + demo-fn fixture |
| [AWS CLI examples](aws-cli-examples.md) | One-off commands |
| [SDK examples](sdk-examples.md) | Application code integration |

---

## Related

- [quickstart.md](quickstart.md) — onboarding
- [docker.md](docker.md) — container workflow
- [persistence.md](persistence.md) — SQLite state and reset
- [compatibility.md](compatibility.md) — parity vs real AWS

Production AWS Terraform in this repo lives under `infrastructure/` and targets **real AWS**, not Simulith.

## Examples by service

| Example | Simulith apply | Prod-only (see future work) |
| --- | --- | --- |
| [`dynamodb/music/`](examples/terraform/dynamodb/music/) | Hash key demo table | — |
| [`dynamodb/user-table/`](examples/terraform/dynamodb/user-table/) | Hash key + 2 GSIs, PAY_PER_REQUEST, tags, SSE, PITR metadata | Same module on AWS with `environment=prod` |
| [`sqs/`](examples/terraform/sqs/) | Standard queue apply | FIFO, redrive, tags |
| [`s3/`](examples/terraform/s3/) | Bucket + 2 objects apply | Multipart, versioning, ACL writes |
