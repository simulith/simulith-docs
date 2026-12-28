# AWS CLI examples — Simulith runtime

Copy-paste **AWS CLI v2** commands for **DynamoDB** and **SQS** against Simulith.

> **New to Simulith?** Complete the [Quickstart](quickstart.md) first (run server, optional seed, minimal smoke test).

This guide is the **canonical CLI reference**. Service behavior, protocol details, and deviation tables live in [dynamodb.md](dynamodb.md) and [sqs.md](sqs.md).

---

## Prerequisites

- Simulith running on port **4566** ([quickstart](quickstart.md) — Docker or native)
- [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) installed
- Bash-style shell (Git Bash or WSL on Windows)

Simulith accepts any credentials when SigV4 validation is off (default). Set a region on every command.

---

## Common flags

Every example uses:

| Flag | Value (native / `:4566` published) | Value (Docker all-in-one) |
| --- | --- | --- |
| `--endpoint-url` | `http://127.0.0.1:4566` | `http://127.0.0.1:9080/runtime` |
| `--region` | `us-east-1` | `us-east-1` |

Optional shell helpers:

```bash
# Native Go, docker compose, or all-in-one + runtime-port overlay
export AWS_ENDPOINT=http://127.0.0.1:4566

# Docker all-in-one (Console http://localhost:9080)
# export AWS_ENDPOINT=http://127.0.0.1:9080/runtime

export AWS_DEFAULT_REGION=us-east-1
```

Then append to each command:

```bash
--endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

**Run the `export` lines above before copying any example block.**

**Git Bash (Windows):** if paths or URLs are rewritten, set `export MSYS2_ARG_CONV_EXCL="*"` before `file://` arguments.

**PowerShell (Windows):** use absolute paths with forward slashes, for example `--item file://C:/Temp/item.json` or `--delete file://C:/Temp/keys.json`. SSM parameter names starting with `/` do not need MSYS workarounds in PowerShell.

Endpoint matrix (Terraform + Console): [terraform-integration.md — Endpoint matrix](terraform-integration.md#endpoint-matrix).

---

## DynamoDB

Supported operations: CreateTable, DescribeTable, DeleteTable, ListTables, Put/Get/Update/DeleteItem, Query, Scan.

### Create a table

```bash
aws dynamodb create-table \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --attribute-definitions AttributeName=Artist,AttributeType=S \
  --key-schema AttributeName=Artist,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

### DescribeTable

```bash
aws dynamodb describe-table \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music
```

### ListTables

```bash
aws dynamodb list-tables \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# Pagination (optional)
aws dynamodb list-tables \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --limit 1
```

### PutItem / GetItem

```bash
aws dynamodb put-item \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --item '{"Artist":{"S":"Acme Band"},"AlbumTitle":{"S":"Songs About Life"}}'

aws dynamodb get-item \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --key '{"Artist":{"S":"Acme Band"}}'
```

### BatchWriteItem (seed from JSON)

Up to **25** put/delete requests per call. Example fixture for the Terraform **user-table** module: [`user-table/user.json`](examples/terraform/dynamodb/user-table/user.json). Full walkthrough (Go, Docker, Terraform): [`user-table/README.md`](examples/terraform/dynamodb/user-table/README.md).

```bash
cd runtime/examples/terraform/dynamodb/user-table
export TABLE_NAME=$(terraform output -raw table_name)   # after terraform apply

aws dynamodb batch-write-item \
  --request-items file://user.json \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

The top-level key in `user.json` must match `$TABLE_NAME`.

### Query / Scan

```bash
aws dynamodb query \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --key-condition-expression "Artist = :a" \
  --expression-attribute-values '{":a":{"S":"Acme Band"}}'

aws dynamodb scan \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music
```

### UpdateItem / DeleteItem

```bash
aws dynamodb update-item \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --key '{"Artist":{"S":"Acme Band"}}' \
  --update-expression "SET AlbumTitle = :t" \
  --expression-attribute-values '{":t":{"S":"Greatest Hits"}}'

aws dynamodb delete-item \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music \
  --key '{"Artist":{"S":"Acme Band"}}'
```

### DeleteTable

```bash
aws dynamodb delete-table \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --table-name Music
```

Removes the table and all items. Simulith deletes immediately (no async `DELETING` state). Use for teardown and `terraform destroy` on DynamoDB examples.

See [dynamodb.md](dynamodb.md) for expression limits, attribute types, and AWS deviations.

---

## SQS

Supported operations: CreateQueue, SendMessage, SendMessageBatch, ReceiveMessage, DeleteMessage, DeleteMessageBatch, ChangeMessageVisibility, ChangeMessageVisibilityBatch, GetQueueAttributes, GetQueueUrl.

Queue URLs follow: `http://127.0.0.1:4566/000000000000/{queueName}` (account `000000000000`).

Re-running `create-queue` with the same name returns the existing URL when attributes match (Terraform-friendly). Different attributes → `QueueAlreadyExists`.

### Full message loop

```bash
QUEUE_URL=$(aws sqs create-queue \
  --queue-name my-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --output text)

aws sqs send-message \
  --queue-url "$QUEUE_URL" \
  --message-body "hello from simulith" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

RECEIPT=$(aws sqs receive-message \
  --queue-url "$QUEUE_URL" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --query 'Messages[0].ReceiptHandle' \
  --output text)

aws sqs delete-message \
  --queue-url "$QUEUE_URL" \
  --receipt-handle "$RECEIPT" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### SendMessageBatch / DeleteMessageBatch

```bash
aws sqs send-message-batch \
  --queue-url "$QUEUE_URL" \
  --entries Id=1,MessageBody=first Id=2,MessageBody=second \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

HANDLES=$(aws sqs receive-message \
  --queue-url "$QUEUE_URL" \
  --max-number-of-messages 10 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  --query 'Messages[*].[MessageId,ReceiptHandle]' --output text)

# Build delete batch entries (Id + ReceiptHandle per line)
ENTRIES=""
while read -r mid handle; do
  ENTRIES+=" Id=${mid},ReceiptHandle=${handle}"
done <<< "$HANDLES"

aws sqs delete-message-batch \
  --queue-url "$QUEUE_URL" \
  --entries $ENTRIES \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Check `Failed` in batch responses even when the HTTP status is 200.

### CreateQueue

```bash
aws sqs create-queue \
  --queue-name my-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### GetQueueUrl

Resolve `QueueUrl` by name (after create or [`simulith seed`](seed.md) `demo-queue`):

```bash
aws sqs get-queue-url \
  --queue-name demo-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### ListQueues

List all queue URLs (optional prefix; pagination with `--max-results` and `--next-token`):

```bash
aws sqs list-queues \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws sqs list-queues \
  --queue-name-prefix demo \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### DeleteQueue

Remove a queue and all its messages (e.g. after tests or before recreating the same name):

```bash
aws sqs delete-queue \
  --queue-url "$QUEUE_URL" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### PurgeQueue

Empty a queue without deleting it (messages only):

```bash
aws sqs purge-queue \
  --queue-url "$QUEUE_URL" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Re-purging the same queue within 60 seconds returns `PurgeQueueInProgress`.

### ChangeMessageVisibility

Extend or shorten visibility for an in-flight message (workers that need more processing time):

```bash
aws sqs change-message-visibility \
  --queue-url "$QUEUE_URL" \
  --receipt-handle "$RECEIPT_HANDLE" \
  --visibility-timeout 0 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Use `--visibility-timeout 0` to make the message immediately available again. Invalid or stale handles return `ReceiptHandleIsInvalid`.

Batch (up to 10 entries):

```bash
aws sqs change-message-visibility-batch \
  --queue-url "$QUEUE_URL" \
  --entries Id=1,ReceiptHandle="$RECEIPT_HANDLE",VisibilityTimeout=60 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### GetQueueAttributes

```bash
aws sqs get-queue-attributes \
  --queue-url "$QUEUE_URL" \
  --attribute-names All \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### SetQueueAttributes

Update queue metadata (timeouts, retention, DLQ policy). Attributes merge into stored JSON; unsupported names (e.g. `Policy`, FIFO/KMS) are rejected.

```bash
# Visibility timeout
aws sqs set-queue-attributes \
  --queue-url "$QUEUE_URL" \
  --attributes VisibilityTimeout=90 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# RedrivePolicy (no automatic DLQ on max receives; use start-message-move-task to redrive visible DLQ messages)
# Use a JSON map for --attributes when the value contains quotes (Git Bash / AWS CLI v2).
aws sqs set-queue-attributes \
  --queue-url "$QUEUE_URL" \
  --attributes '{ "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:us-east-1:000000000000:my-dlq\",\"maxReceiveCount\":5}" }' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# Verify
aws sqs get-queue-attributes \
  --queue-url "$QUEUE_URL" \
  --attribute-names RedrivePolicy VisibilityTimeout \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### StartMessageMoveTask (DLQ redrive)

Move visible messages from a dead-letter queue back to a source queue (when exactly one source uses this DLQ, omit `--destination-arn`).

```bash
aws sqs start-message-move-task \
  --source-arn "arn:aws:sqs:us-east-1:000000000000:my-dlq" \
  --destination-arn "arn:aws:sqs:us-east-1:000000000000:work-q" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### SendMessage

Requires `QUEUE_URL` from CreateQueue or the full loop above.

```bash
aws sqs send-message \
  --queue-url "$QUEUE_URL" \
  --message-body "hello from simulith" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Optional: `--delay-seconds 0` (0–900).

### ReceiveMessage

```bash
aws sqs receive-message \
  --queue-url "$QUEUE_URL" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Save `ReceiptHandle` from the response for DeleteMessage. Optional: `--max-number-of-messages`, `--visibility-timeout`, `--wait-time-seconds` (0–20 long poll).

```bash
# Long poll up to 5 seconds on an empty queue (returns empty when wait expires)
aws sqs receive-message \
  --queue-url "$QUEUE_URL" \
  --wait-time-seconds 5 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### DeleteMessage

```bash
aws sqs delete-message \
  --queue-url "$QUEUE_URL" \
  --receipt-handle "$RECEIPT" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

See [sqs.md](sqs.md) for protocol notes, FIFO limits, and error codes.

---

## DynamoDB + SQS fan-out

Application-level dual-write: persist an item, then enqueue async work. **No DynamoDB Streams.**

**Runnable scripts (AWS-derived):** [`examples/aws-cli/dynamodb-sqs/`](examples/aws-cli/dynamodb-sqs/) — put-item → send-message → receive-message.

Terraform infra: [`examples/terraform/dynamodb-sqs/`](examples/terraform/dynamodb-sqs/).

```bash
export TABLE_NAME=events-fanout-tf
export QUEUE_URL=http://127.0.0.1:4566/000000000000/events-fanout-tf-queue
export ITEM_ID=cli-event-1

aws dynamodb put-item \
  --table-name "$TABLE_NAME" \
  --item "{\"Id\":{\"S\":\"$ITEM_ID\"},\"Status\":{\"S\":\"pending\"}}" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws sqs send-message \
  --queue-url "$QUEUE_URL" \
  --message-body "{\"itemId\":\"$ITEM_ID\",\"action\":\"process\"}" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws sqs receive-message \
  --queue-url "$QUEUE_URL" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

---

## SSM Parameter Store

Use JSON 1.1 targets (`AmazonSSM.*`). See [ssm.md](ssm.md).

**Runnable scripts:** [`examples/aws-cli/ssm/`](examples/aws-cli/ssm/) — put-parameter → get-parameters-by-path → get-parameter.

**Git Bash on Windows:** `--name /app/demo/api-url` is rewritten to `C:/Program Files/Git/app/demo/api-url` (see `aws … --debug`). Fix: `export MSYS2_ARG_CONV_EXCL="*"` or `export MSYS_NO_PATHCONV=1` in that shell before SSM commands. See [quickstart troubleshooting](quickstart.md#troubleshooting).

### PutParameter

```bash
aws ssm put-parameter \
  --name "/app/demo" \
  --value "hello" \
  --type String \
  --overwrite \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### GetParameter

```bash
aws ssm get-parameter \
  --name "/app/demo" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

### DeleteParameter

```bash
aws ssm delete-parameter \
  --name "/app/demo" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Removes the parameter; a subsequent `get-parameter` for the same name returns `ParameterNotFound`.

### DeleteParameters

```bash
aws ssm delete-parameters \
  --names "/app/demo/temp-a" "/app/demo/temp-b" "/app/demo/missing" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Deletes up to 10 names in one call. Missing or invalid names appear in `InvalidParameters` in the response (HTTP 200); existing names are listed under `DeletedParameters`.

### GetParameters

```bash
aws ssm get-parameters \
  --names "/app/demo/env" "/app/demo/api-url" "/app/missing" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Returns `Parameters` (sorted by name) and `InvalidParameters` for names that do not exist.

### GetParametersByPath

```bash
# One level under /app/demo (default Recursive=false)
aws ssm get-parameters-by-path \
  --path /app/demo \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# All descendants (seed includes /app/demo/api-url, /app/demo/env)
aws ssm get-parameters-by-path \
  --path /app/demo \
  --recursive \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Optional pagination: `--max-results 2` and `--starting-token` (from `NextToken` in the prior response).

### Terraform (SSM)

Provision parameters with the AWS provider against Simulith (same endpoint as CLI). Full module: [`examples/terraform/ssm/`](examples/terraform/ssm/).

**Prerequisites:** `simulith start` on port 4566; Terraform >= 1.0; provider `hashicorp/aws` ~> 5.0.

Provider block (SSM endpoint only — add `dynamodb` / `sqs` if combined):

```hcl
provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    ssm = "http://127.0.0.1:4566"
  }
}
```

Apply and verify:

```bash
cd runtime/examples/terraform/ssm
terraform init
terraform apply

export AWS_ENDPOINT=http://127.0.0.1:4566
export AWS_DEFAULT_REGION=us-east-1

aws ssm get-parameter --name /app/tf-demo/log-level \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# Optional: after simulith seed, list /app/demo + /app/tf-demo
aws ssm get-parameters-by-path --path /app --recursive \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Teardown: `terraform destroy` (Simulith **DeleteParameter** removes managed names).

Path-prefix reads in Terraform: copy [`path-data.tf.example`](examples/terraform/ssm/path-data.tf.example) after `simulith seed`. See [terraform-integration.md](terraform-integration.md#ssm--aws_ssm_parameter).

**Git Bash:** use `MSYS2_ARG_CONV_EXCL="*"` for CLI verify steps with `/app/...` paths (same as above).

### Session Manager (EC2 sidecar)

Interactive shell on a Simulith EC2 sidecar via **`aws ssm start-session`** (requires [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) and **Docker** on the Simulith host).

**Runnable walkthrough:** [`examples/aws-cli/ec2-ssm/`](examples/aws-cli/ec2-ssm/) — Terraform [`ec2/instance-min`](examples/terraform/ec2/instance-min/) apply → wait managed instance → `start-session`.

```bash
export INSTANCE_ID="$(terraform -chdir=runtime/examples/terraform/ec2/instance-min output -raw instance_id)"
cd runtime/examples/aws-cli/ec2-ssm
./02-wait-ssm-online.sh
./03-start-session.sh
```

See [ssm.md — Session Manager (EC2 bridge)](ssm.md#session-manager-ec2-bridge) for limits (no port forwarding, KMS, or SSM documents).

---

## Secrets Manager

Create, update, and read plain `SecretString` secrets locally. See [secretsmanager.md](secretsmanager.md).

**Runnable scripts (AWS-derived):** [`examples/aws-cli/secretsmanager/`](examples/aws-cli/secretsmanager/) — create → get → put → get.

```bash
aws secretsmanager create-secret \
  --name my-secret \
  --secret-string '{"username":"admin","password":"local"}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws secretsmanager get-secret-value \
  --secret-id my-secret \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws secretsmanager put-secret-value \
  --secret-id my-secret \
  --secret-string '{"username":"admin","password":"rotated"}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws secretsmanager delete-secret \
  --secret-id my-secret \
  --force-delete-without-recovery \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

**Terraform cross-service:** inject secret JSON into Lambda env via [`examples/terraform/secretsmanager-lambda/`](examples/terraform/secretsmanager-lambda/).

---

## EventBridge

Schedule rules that invoke Lambda locally. See [eventbridge.md](eventbridge.md). Default seed includes rule `demo-rule` → `demo-fn`.

**Terraform green path:** [`examples/terraform/eventbridge/`](examples/terraform/eventbridge/).

```bash
aws events put-rule \
  --name tick \
  --schedule-expression "rate(1 minute)" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws events put-targets \
  --rule tick \
  --targets "Id"="1","Arn"="arn:aws:lambda:us-east-1:000000000000:function:demo-fn" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws events list-rules \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws events list-targets-by-rule \
  --rule tick \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws events delete-rule \
  --name tick \
  --force \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify eventbridge --skip-aws` (see [compatibility.md](compatibility.md)).

---

## CloudWatch Logs

Log groups, streams, and `PutLogEvents` locally. See [cloudwatch.md](cloudwatch.md). Default seed includes group `/aws/lambda/demo-fn` with sample events.

**Terraform green path:** [`examples/terraform/cloudwatch/`](examples/terraform/cloudwatch/).

```bash
aws logs create-log-group \
  --log-group-name /demo/cli-smoke \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws logs create-log-stream \
  --log-group-name /demo/cli-smoke \
  --log-stream-name stream1 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws logs put-log-events \
  --log-group-name /demo/cli-smoke \
  --log-stream-name stream1 \
  --log-events timestamp=$(($(date +%s)*1000)),message="hello from cli" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws logs describe-log-groups \
  --log-group-name-prefix /demo/ \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws logs describe-log-streams \
  --log-group-name /demo/cli-smoke \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws logs delete-log-group \
  --log-group-name /demo/cli-smoke \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify cloudwatch --skip-aws` (see [compatibility.md](compatibility.md)).

---

## Cognito

User Pool + Admin* + JWKS locally. See [cognito.md](cognito.md). Default seed includes pool `demo-pool` / client `demo-client` / group `admin`.

**Terraform green path:** [`examples/terraform/cognito/`](examples/terraform/cognito/).

```bash
aws cognito-idp create-user-pool \
  --pool-name local-pool \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# Capture UserPool.Id from the response, then:
aws cognito-idp list-user-pools \
  --max-results 10 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws cognito-idp describe-user-pool \
  --user-pool-id us-east-1_XXXXXXXXX \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# JWKS (no SigV4): GET http://127.0.0.1:4566/{userPoolId}/.well-known/jwks.json
```

Verify: `simulith verify cognito --skip-aws` (see [compatibility.md](compatibility.md)).

---

## SES

Email identity, templates, and Send* with local outbox capture. See [ses.md](ses.md). Default seed includes `demo@simulith.local` / `demo-template`. No real SMTP.

**Terraform green path:** [`examples/terraform/ses/`](examples/terraform/ses/).

```bash
aws ses verify-email-identity \
  --email-address demo@simulith.local \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ses create-template \
  --cli-input-json '{"Template":{"TemplateName":"otp","SubjectPart":"Your code {{code}}","TextPart":"Code: {{code}}","HtmlPart":"<p>{{code}}</p>"}}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ses list-identities \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ses send-templated-email \
  --source demo@simulith.local \
  --destination ToAddresses=user@example.com \
  --template otp \
  --template-data '{"code":"123456"}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify ses --skip-aws` (see [compatibility.md](compatibility.md)). Inspect captured mail in Console **SES** panel or `GET /_simulith/v1/ses/outbox`.

---

## VPC

VPC, subnet, and security group metadata via the **EC2 Query API**. See [vpc.md](vpc.md). Lambda **VpcConfig** + RDS Proxy reachability on invoke. No real ENI isolation locally.

**Terraform green path:** [`examples/terraform/vpc/network-min/`](examples/terraform/vpc/network-min/) (apply + destroy).

```bash
aws ec2 describe-vpcs \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ec2 create-vpc \
  --cidr-block 10.0.0.0/16 \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify vpc --skip-aws` (see [compatibility.md](compatibility.md)). Console **VPC** panel lists resources at `/vpc`.

---

## RDS

Postgres sidecar instances + RDS Proxy TCP relay. See [rds.md](rds.md). Default seed includes **`demo-db`** (`demoapp` / `local-dev-password`). **Docker required** on the Simulith runtime host for sidecar lifecycle.

**Terraform green path:** [`examples/terraform/rds/postgres-min/`](examples/terraform/rds/postgres-min/) (apply + destroy).

```bash
aws rds describe-db-instances \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# After simulith seed (demo-db sidecar must be running):
# psql "postgresql://demoapp:local-dev-password@127.0.0.1:<port>/demoapp"
```

Verify: `simulith verify rds --skip-aws` (see [compatibility.md](compatibility.md)). Console **RDS** panel lists instances at `/rds`.

---

## IAM

RDS Proxy role + managed policy subset via the **IAM Query API**. See [iam.md](iam.md). Default seed includes **`demo-rds-proxy-role`**.

**Terraform green path:** [`examples/terraform/iam/proxy-roles-min/`](examples/terraform/iam/proxy-roles-min/) (apply + destroy).

```bash
aws iam get-role --role-name demo-rds-proxy-role \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws iam list-attached-role-policies --role-name demo-rds-proxy-role \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify iam --skip-aws` (see [compatibility.md](compatibility.md)). Console **IAM** panel loads roles at `/iam`.

---

## KMS

CMK encrypt/decrypt + aliases. See [kms.md](kms.md). Default seed includes alias **`alias/demo-key`**. Mock envelope — not AWS-identical ciphertext.

**Terraform green path:** [`examples/terraform/kms/cmk-min/`](examples/terraform/kms/cmk-min/) (apply + destroy).

```bash
aws kms list-aliases \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws kms encrypt --key-id alias/demo-key --plaintext "hello" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify kms --skip-aws` (see [compatibility.md](compatibility.md)). Console **KMS** panel lists aliases at `/kms`.

---

## Route 53

Hosted zones + A/CNAME records. See [route53.md](route53.md). Default seed includes zone **`demo.simulith.local`** with **`www`** A and **`cdn`** CNAME. Local DNS stub — records are not served by a real resolver.

**Terraform green path:** [`examples/terraform/route53/zone-min/`](examples/terraform/route53/zone-min/) (apply + destroy).

```bash
aws route53 list-hosted-zones \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws route53 change-resource-record-sets \
  --hosted-zone-id ZONEID \
  --change-batch file://change-batch.json \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify route53 --skip-aws` (see [compatibility.md](compatibility.md)). Console **Route 53** panel lists zones at `/route53`.

---

## ACM

DNS-validated certificates. See [acm.md](acm.md). Default seed includes **`demo.simulith.local`** certificate (fixed demo ARN, ISSUED). Local validation stub — Simulith does not contact a real CA.

**Terraform green path:** [`examples/terraform/acm/cert-min/`](examples/terraform/acm/cert-min/) (apply + destroy with `-parallelism=1`).

```bash
aws acm list-certificates \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws acm request-certificate \
  --domain-name example.simulith.local \
  --validation-method DNS \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify acm --skip-aws` (see [compatibility.md](compatibility.md)). Console **ACM** panel lists certificates at `/acm`.

---

## CloudFront

OAC + distribution metadata. See [cloudfront.md](cloudfront.md). Default seed includes OAC **`E0DEMOOAC00001`** and distribution **`E0DEMOCF00001`**. Local CDN stub — no edge caching.

**Terraform green path:** [`examples/terraform/cloudfront/cdn-min/`](examples/terraform/cloudfront/cdn-min/) (apply + destroy with `-parallelism=1`).

```bash
aws cloudfront list-distributions \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws cloudfront create-origin-access-control \
  --origin-access-control-config file://oac-config.json \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Verify: `simulith verify cloudfront --skip-aws` (see [compatibility.md](compatibility.md)). Console **CloudFront** panel lists distributions at `/cloudfront`.

---

## Lambda

Function CRUD, sync invoke, and SQS event source mapping are available locally (v0.15.0+; invoke v0.16.0+, ESM v0.17.0+). **Node/Python invoke** requires `node` or `python3` on the same PATH as the Simulith process. **Go / `provided*`** runs the `bootstrap` binary from the zip (build with `go` on the host; v0.45.0+). The default Docker image does not bundle Node/Python. See [lambda.md](lambda.md).

**Runnable scripts (AWS-derived):** [`examples/aws-cli/lambda/`](examples/aws-cli/lambda/) — create → update-function-configuration → invoke (Node.js). [`examples/aws-cli/lambda-go/`](examples/aws-cli/lambda-go/) — same flow for **Go `provided.al2023`** (requires `go` to build bootstrap; no Node on invoke). [`examples/aws-cli/lambda-java/`](examples/aws-cli/lambda-java/) — **Java `java17`** (`App::handleRequest`; requires `java`/`javac` to compile handler).

```bash
# Create a zip from a Node.js handler
cat > /tmp/index.js <<'EOF'
exports.handler = async (event) => ({
  statusCode: 200,
  body: JSON.stringify({ message: 'hello from simulith' })
});
EOF
cd /tmp && zip function.zip index.js

aws lambda create-function \
  --function-name my-fn \
  --runtime nodejs20.x \
  --handler index.handler \
  --role arn:aws:iam::000000000000:role/r \
  --zip-file fileb:///tmp/function.zip \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws lambda list-functions \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws lambda get-function \
  --function-name my-fn \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws lambda delete-function \
  --function-name my-fn \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

# Invoke (requires node or python3 on PATH — not in default Docker image)
aws lambda invoke \
  --function-name my-fn \
  --payload '{"key":"value"}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION" \
  /tmp/lambda-out.json

# SQS → Lambda (create queue first, then mapping; poller invokes in background)
aws sqs create-queue --queue-name worker-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws lambda create-event-source-mapping \
  --function-name my-fn \
  --event-source-arn arn:aws:sqs:us-east-1:000000000000:worker-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws lambda list-event-source-mappings --function-name my-fn \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

---

## S3 object lifecycle

Full object CRUD via `s3api` (single-part only). **Runnable scripts:** [`examples/aws-cli/s3/`](examples/aws-cli/s3/).

```bash
export BUCKET_NAME=cli-demo-bucket
export OBJECT_KEY=demo/hello.txt

aws s3api create-bucket --bucket "$BUCKET_NAME" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

echo "hello" > /tmp/hello.txt
aws s3api put-object --bucket "$BUCKET_NAME" --key "$OBJECT_KEY" \
  --body /tmp/hello.txt --content-type text/plain \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api head-object --bucket "$BUCKET_NAME" --key "$OBJECT_KEY" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api get-object --bucket "$BUCKET_NAME" --key "$OBJECT_KEY" /tmp/out.txt \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api list-objects-v2 --bucket "$BUCKET_NAME" --prefix demo/ \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api copy-object --bucket "$BUCKET_NAME" --key demo/copy.txt \
  --copy-source "${BUCKET_NAME}/${OBJECT_KEY}" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api delete-objects --bucket "$BUCKET_NAME" \
  --delete '{"Objects":[{"Key":"demo/hello.txt"},{"Key":"demo/copy.txt"}]}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws s3api delete-bucket --bucket "$BUCKET_NAME" \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

See [s3.md](s3.md) for limits (no multipart, path-style).

---

## S3 → Lambda notification

Object-create trigger → async Lambda. **Runnable scripts:** [`examples/aws-cli/s3-lambda/`](examples/aws-cli/s3-lambda/). Requires **Node.js** on PATH (dispatch).

```bash
export FUNCTION_NAME=s3-event-fn BUCKET_NAME=s3-lambda-demo-bucket
export MARKER_DIR=/tmp/simulith-s3-lambda-demo OBJECT_KEY=in/demo.txt

cd runtime/examples/aws-cli/s3-lambda
./01-create-function.sh && ./02-create-bucket.sh && ./03-put-bucket-notification.sh
./04-put-object.sh && ./05-wait-marker.sh
```

Terraform: [`examples/terraform/s3-lambda/`](examples/terraform/s3-lambda/).

---

## Seeded data

After [`simulith seed`](seed.md) (Demo table + `demo-queue` + SSM `/app/demo/*`):

```bash
aws dynamodb describe-table \
  --table-name Demo \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws dynamodb get-item \
  --table-name Demo \
  --key '{"Id":{"S":"1"}}' \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws sqs receive-message \
  --queue-url http://127.0.0.1:4566/000000000000/demo-queue \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ssm get-parameter \
  --name /app/demo/api-url \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ssm get-parameter \
  --name /app/demo/env \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"

aws ssm get-parameters-by-path \
  --path /app/demo \
  --recursive \
  --endpoint-url "$AWS_ENDPOINT" --region "$AWS_DEFAULT_REGION"
```

Expected: item `Alice` (Id `1`); message body `hello from seed`; SSM values `http://localhost:8080` and `local`; path listing returns at least two parameters.

---

## Known limitations (summary)

| Area | Simulith |
| --- | --- |
| DynamoDB ListTables | **Available** — names from SQLite; default page size 100 |
| DynamoDB GSI / LSI Query | Not supported |
| SQS FIFO queues | Not supported |
| SQS long polling | Short poll only |
| SQS SendMessageBatch / DeleteMessageBatch | Available |
| SSM Parameter Store | Put/Get/Delete + GetParameters/GetParametersByPath; Terraform [`examples/terraform/ssm/`](examples/terraform/ssm/); see [ssm.md](ssm.md) |
| Lambda | InvokeFunction sync (node/python on PATH), UpdateFunctionCode, SQS event source mapping; see [lambda.md](lambda.md) |
| Secrets Manager | CreateSecret, PutSecretValue, GetSecretValue, DeleteSecret; see [secretsmanager.md](secretsmanager.md) |
| EventBridge | PutRule / PutTargets / ListRules (schedule → Lambda); see [eventbridge.md](eventbridge.md) |
| CloudWatch Logs | CreateLogGroup / PutLogEvents / GetLogEvents / FilterLogEvents / Describe*; see [cloudwatch.md](cloudwatch.md) |
| Cognito | User Pool + Admin* + JWKS; see [cognito.md](cognito.md) |
| SES | Identity/template/Send* (local outbox); see [ses.md](ses.md) |
| VPC | VPC/subnet/SG metadata (EC2 API); see [vpc.md](vpc.md) |
| RDS | Postgres sidecar + proxy; see [rds.md](rds.md) |
| IAM | RDS Proxy roles/policies; see [iam.md](iam.md) |
| KMS | CMK + aliases; see [kms.md](kms.md) |
| S3 | Put/Get/Head/List/Copy/DeleteObject(s); see [s3.md](s3.md) |

Full deviation tables:

- [dynamodb.md — Local behavior deviations](dynamodb.md#local-behavior-deviations)
- [sqs.md — Deviations from AWS](sqs.md#deviations-from-aws)

---

## Related

- [quickstart.md](quickstart.md) — onboarding
- [sdk-examples.md](sdk-examples.md) — Go + Node.js SDK cookbook
- [terraform-integration.md](terraform-integration.md) — Terraform / IaC cookbook
- [compatibility.md](compatibility.md) — `simulith verify dynamodb`
