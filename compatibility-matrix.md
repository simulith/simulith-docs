# Compatibility matrix — Simulith

Public reference for **local API support** vs **`simulith verify` coverage** on all **twenty-four** shipped services (DynamoDB, SQS, SSM, S3, Lambda, API Gateway, Secrets Manager, Cognito, SES, SNS, EventBridge, CloudWatch Logs, CloudWatch Metrics, VPC, Auto Scaling (EC2 capacity), RDS, IAM, KMS, Route 53, ACM, CloudFront, CloudFormation, EBS, **Cost Explorer (local estimate)**).

> **Start here** for limits and verify coverage. Each [service guide](using-simulith.md) also lists **what you can do** and **what Simulith does not do**. Onboarding: [quickstart.md](quickstart.md) · [using-simulith.md](using-simulith.md).

**Important:** **available** means the operation is implemented in the local runtime (often with documented limits — see the service guide). **Verify** means a curated scenario exists in [`simulith verify`](compatibility.md). The depth in aws-parity-overview.md is that coverage. It is derived from the runtime, not from counting these rows. CI runs it as Simulith-only smoke (`--skip-aws`; `verify cost` is always Simulith-only). A verify row is not confirmation that the response matches AWS. Confirmation is a full parity run, recorded in [compatibility.md](compatibility.md). Shipped locally ≠ confirmed against AWS.

Last updated: 2026-12-07 (EC2 Session Manager plugin + verify; CLI example).

## Summary

| Metric | Count |
| --- | --- |
| Services in matrix | 24 (DynamoDB, SQS, SSM, S3, Lambda, API Gateway, Secrets Manager, Cognito, SES, SNS, EventBridge, CloudWatch Logs, CloudWatch Metrics, VPC, Auto Scaling (EC2 capacity), RDS, IAM, KMS, Route 53, ACM, CloudFront, CloudFormation, EBS, Cost Explorer estimate) |
| Operations **available** locally | 262 |
| Default verify scenarios | DynamoDB 6 (+16 extended), SQS 13, SSM 10, S3 10, Lambda 10, API Gateway 5, Secrets Manager 3, Cognito 5, SES 2, SNS 2, EventBridge 5, CloudWatch Logs 7, CloudWatch Metrics 3, CloudWatch Dashboards 3, RDS 2, VPC 5, IAM 5, KMS 2, Route 53 3, ACM 3, CloudFront 5, CloudFormation 3 |
| DynamoDB extended verify scenarios | 16 (`--filter extended`) |

Run verification: [`compatibility.md`](compatibility.md).

Each service guide names operations that are **out of scope** locally. This matrix is the full available-vs-verify table.

## Legend

### API status

| Status | Meaning |
| --- | --- |
| **available** | HTTP handler shipped; see service doc for documented limits |
| **partial** | Implemented with documented gaps vs AWS |
| **gap** | Not implemented |

### Verify

| Value | Meaning |
| --- | --- |
| **yes** (`scenario`) | Default `simulith verify <service>` (no filter) |
| **extended** (`scenario`) | DynamoDB only: `simulith verify dynamodb --filter <name>` |
| **no** | Not in verify subset |

On rows marked **available** these three values are the only ones allowed. `runtime/scripts/check-verify-depth.py` checks this column against the runtime and derives verify depth from the map. A `yes` or `extended` row with no scenario name fails the check.

---

## DynamoDB

Guide: [dynamodb.md](dynamodb.md) · Verify: `simulith verify dynamodb` (7 default + 16 extended)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateTable | available | yes (`create-describe-table`) | |
| DescribeTable | available | yes (`create-describe-table`, `missing-table`) | |
| PutItem | available | yes (`put-get-item`); extended (`conditional-put`) | ConditionExpression covered by extended scenario |
| BatchWriteItem | available | extended (`batch-write-item`) | Up to 25 put/delete requests |
| BatchGetItem | available | extended (`batch-get-item`, `projection-expression`) | Up to 100 keys; projection optional |
| TransactWriteItems | available | extended (`transact-write-get-items`) | Put/Delete/Update/ConditionCheck |
| TransactGetItems | available | extended (`transact-write-get-items`, `projection-expression`) | Ordered reads; projection optional |
| GetItem | available | yes (`put-get-item`); extended (`projection-expression`) | ProjectionExpression supported subset |
| Query (base table) | available | yes (`query`); extended (`projection-expression`, `query-scan-1mb-pagination`) | KeyCondition supported subset; 1 MB page cap |
| Query (GSI / LSI) | available | extended (`query-gsi`) | Requires `IndexName` |
| Scan | available | yes (`scan`); extended (`projection-expression`, `query-scan-1mb-pagination`, `parallel-scan`) | Parallel `Segment`/`TotalSegments` |
| UpdateItem | available | yes (`update-item`); extended (`update-expression-add-delete`, `update-expression-if-not-exists`, `update-expression-if-not-exists-invalid`) | ADD/DELETE on numbers and sets; `if_not_exists` in SET |
| DeleteItem | available | yes (`delete-item`) | |
| DeleteTable | available | extended (`delete-table`) | Also used by verify cleanup |
| ListTables | available | extended (`list-tables`) | |
| UpdateTable | available | extended (`update-table`) | Enables the single-shard stream — see dynamodb.md |
| TagResource / UntagResource / ListTagsOfResource | available | extended (`table-tags`) | Table tags in metadata |
| ListStreams / DescribeStream / GetShardIterator / GetRecords | available | extended (`streams`) | One open shard. Compared fields: event name, source, view type, keys, and images |

**Still a gap:** TTL, export/import, real PITR restore, multi-shard lineage, 24-hour trim.

---

## SQS

Guide: [sqs.md](sqs.md) · Verify: `simulith verify sqs` (14 scenarios) · Standard + FIFO (subset)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateQueue | available | yes (`create-get-queue-url`, `fifo-send-receive-dedup`) | Standard + `.fifo` queues; idempotent create |
| GetQueueUrl | available | yes (`create-get-queue-url`, `missing-queue`) | |
| SendMessage | available | yes (`send-receive-delete`, `fifo-send-receive-dedup`) | FIFO: MessageGroupId + dedup |
| ReceiveMessage | available | yes (`send-receive-delete`, `fifo-send-receive-dedup`) | Short poll in verify |
| DeleteMessage | available | yes (`send-receive-delete`) | |
| GetQueueAttributes | available | yes (`get-queue-attributes`) | Subset of attributes in scenario |
| ListQueues | available | yes (`list-queues`) | |
| DeleteQueue | available | yes (`delete-queue`) | Also used by verify cleanup |
| SetQueueAttributes | available | yes (`set-queue-attributes`) | |
| SendMessageBatch | available | yes (`send-message-batch`) | |
| DeleteMessageBatch | available | yes (`delete-message-batch`) | |
| PurgeQueue | available | yes (`purge-queue`) | 60s throttle between purges |
| ChangeMessageVisibility | available | yes (`change-message-visibility`) | Invalid handle → error |
| ChangeMessageVisibilityBatch | available | yes (`change-message-visibility`) | Same scenario as single |
| ListDeadLetterSourceQueues | available | yes (`dlq-redrive`) | DLQ source discovery |
| StartMessageMoveTask | available | yes (`dlq-redrive`) | Synchronous DLQ redrive |
| TagQueue | available | yes (`queue-tags`) | Merge tags on queue |
| UntagQueue | available | yes (`queue-tags`) | Remove tag keys |
| ListQueueTags | available | yes (`queue-tags`) | Cost-allocation tags |

**FIFO gaps (documented in [sqs.md](sqs.md)):** high-throughput mode, `ReceiveRequestAttemptId`, per-message delay on FIFO.

---

## SSM Parameter Store

Guide: [ssm.md](ssm.md) · Verify: `simulith verify ssm` (11 scenarios)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| PutParameter | available | yes (`put-get-parameter`, `put-overwrite`, `secure-string`, `parameter-tier`) | Standard tier + 4 KB limit |
| GetParameter | available | yes (`put-get-parameter`, `secure-string`, `parameter-tier`, `missing-parameter`) | `WithDecryption` for SecureString |
| DeleteParameter | available | yes (`delete-parameter`) | |
| DeleteParameters | available | yes (`delete-parameters`) | Batch delete up to 10 names |
| GetParameters | available | yes (`get-parameters-batch`) | Up to 10 names |
| GetParametersByPath | available | yes (`get-parameters-by-path`) | |
| DescribeParameters | available | yes (`describe-parameters`, `parameter-tier`) | Terraform refresh; Name + Type ParameterFilters |
| AddTagsToResource | available | yes (`parameter-tags`) | Parameter resources only |
| RemoveTagsFromResource | available | yes (`parameter-tags`) | Parameter resources only |
| ListTagsForResource | available | yes (`parameter-tags`) | Parameter resources only |

### Session Manager (EC2 sidecar bridge)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| DescribeInstanceInformation | available | yes (`ec2-ssm-session-control` in `simulith verify ec2`) | Running sidecar instances only |
| GetConnectionStatus | available | yes (`ec2-ssm-session-control`) | |
| StartSession | available | yes (`ec2-ssm-session-control`, `ec2-ssm-data-channel-handshake`, `ec2-ssm-plugin-streaming`) | Local `StreamUrl`; WS + `ssmmessages` shell bridge via SSH sidecar; no KMS/port-forward |
| TerminateSession | available | yes (`ec2-ssm-session-control`) | |
| DescribeSessions | available | yes (`ec2-ssm-session-control` in `simulith verify ec2`) | Active sessions only |

**Not in matrix (gap):** full ParameterFilters, labels, Advanced tier, parameter policies, real AWS KMS, Session Manager port forwarding / documents / resume, etc.

---

## S3

Guide: [s3.md](s3.md) · Verify: `simulith verify s3` (11 scenarios)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateBucket | available | yes (`create-list-delete-bucket`, `put-get-object`, `head-object`, `delete-object`, `list-objects-v2-prefix`, `object-round-trip`) | Idempotent; names 3–63 chars |
| ListBuckets | available | yes (`create-list-delete-bucket`) | |
| DeleteBucket | available | yes (`create-list-delete-bucket`) | Empty bucket only |
| PutObject | available | yes (`put-get-object`, `object-round-trip`, `list-objects-v2-prefix`) | Single-part; Content-Type from header |
| GetObject | available | yes (`put-get-object`, `object-round-trip`, `missing-bucket`) | Body + Content-Type, Content-Length, ETag |
| HeadObject | available | yes (`head-object`) | Existence check; Content-Length |
| DeleteObject | available | yes (`delete-object`) | Idempotent (204); `versionId` matches current object |
| CopyObject | available | yes (`copy-delete-multipart`) | Same/cross-bucket via `x-amz-copy-source` |
| DeleteObjects | available | yes (`copy-delete-multipart`) | Batch up to 1000 keys (`POST ?delete`); honors VersionId |
| CreateMultipartUpload | available | yes (`copy-delete-multipart`) | POST `?uploads` |
| UploadPart | available | yes (`copy-delete-multipart`) | `partNumber` 1–10000 |
| CompleteMultipartUpload | available | yes (`copy-delete-multipart`) | Assembles parts; multipart ETag |
| AbortMultipartUpload | available | yes (`copy-delete-multipart`) | Cleans in-progress upload |
| GetBucketNotificationConfiguration | available | yes (`notifications-list-objects-v1`) | GET `?notification` |
| PutBucketNotificationConfiguration | available | yes (`notifications-list-objects-v1`) | Lambda + **TopicConfiguration** (SNS Publish on ObjectCreated) |
| ListObjectsV2 | available | yes (`list-objects-v2-prefix`) | prefix, max-keys, continuation-token |
| ListObjects | available | yes (`notifications-list-objects-v1`) | v1 `marker` / `NextMarker`; same key order as ListObjectsV2. `delimiter` is not applied |
| ListObjectVersions | available | yes (`list-object-versions`) | Current objects; last-write-wins (no noncurrent history) |
| PutBucketVersioning / GetBucketVersioning | available | yes (`bucket-state-config`) | Status; Enabled assigns current-object version IDs |
| PutBucketEncryption / GetBucketEncryption / DeleteBucketEncryption | available | yes (`bucket-state-config`) | SSE-S3 (`AES256`); 404 when unset |
| PutBucketLifecycleConfiguration / Get / DeleteBucketLifecycle | available | yes (`bucket-state-config`) | Rules persisted; no expiry; TDMOS header for TF waiter |
| PutBucketTagging / GetBucketTagging / DeleteBucketTagging | available | yes (`bucket-state-config`) | 404 when unset; Delete clears the tag set |
| PutBucketCors / GetBucketCors / DeleteBucketCors | available | yes (`bucket-state-config`) | 404 `NoSuchCORSConfiguration` when unset |

**Not in matrix (gap):** SNS/SQS notification targets, SSE-KMS, S3 Select, ListParts.

---

## Lambda

Guide: [lambda.md](lambda.md) · Verify: `simulith verify lambda` (10 scenarios)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateFunction | available | yes (`function-crud-lifecycle`) | Code.ZipFile (base64); runtime string not validated |
| ListFunctions | available | yes (`list-functions-after-create`) | Returns all functions; no pagination |
| GetFunction | available | yes (`get-function-code-location`) | Returns Configuration + Code.Location |
| DeleteFunction | available | yes (`function-crud-lifecycle`) | 204; removes metadata + zip from disk |
| InvokeFunction | available | yes (`invoke-sync-payload`) | Sync subprocess; skips if `node` not on PATH; `java*` uses host `java`; `provided*` runs zip `bootstrap` |
| UpdateFunctionCode | available | yes (`update-function-code`) | Replaces zip on disk; updates CodeSize / CodeSha256 |
| UpdateFunctionConfiguration | available | yes (`update-config-layer-catalog`) | Partial JSON patch: Environment, Timeout, MemorySize, Handler, Runtime, Role, Description, Layers, **VpcConfig** |
| CreateEventSourceMapping | available | yes (`esm-sqs-lifecycle`) | SQS (BatchSize ≤10) + DynamoDB stream ARNs (poller invokes on new stream records) |
| ListEventSourceMappings | available | yes (`esm-sqs-lifecycle`) | Filter by FunctionName |
| GetEventSourceMapping | available | yes (`esm-sqs-lifecycle`) | UUID path |
| DeleteEventSourceMapping | available | yes (`esm-sqs-lifecycle`) | 202 Accepted |
| CreateFunctionUrlConfig | available | yes (`function-url-invoke`) | `/2021-10-31/functions/{name}/url` |
| GetFunctionUrlConfig | available | yes (`function-url-invoke`) | |
| DeleteFunctionUrlConfig | available | yes (`function-url-invoke`) | |
| Function URL HTTP invoke | available | yes (`function-url-invoke`) | Same path; raw JSON event |
| InvokeFunction (Event) | available | yes (`invoke-async-event`) | HTTP 202 + background run |
| PublishLayerVersion | available | yes (`layer-invoke`) | `/2018-10-31/layers/{name}/versions` |
| ListLayers | available | yes (`update-config-layer-catalog`) | All layer names |
| ListLayerVersions | available | yes (`update-config-layer-catalog`) | Per layer name |
| GetLayerVersion | available | yes (`update-config-layer-catalog`) | By version number |
| DeleteLayerVersion | available | yes (`update-config-layer-catalog`) | Removes metadata + zip |
| CreateFunction (`Layers`) | available | yes (`layer-invoke`) | Layer ARNs on configuration |

**Not in matrix (gap):** aliases, versions.

---

## API Gateway

Guide: [apigateway.md](apigateway.md) · Verify: `simulith verify apigateway`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateRestApi | available | yes (`rest-api-crud-lifecycle`) | `POST /restapis`; metadata in SQLite; auto root resource |
| GetRestApis | available | yes (`rest-api-crud-lifecycle`) | `{ "item": [ ... ] }` (AWS REST JSON) |
| GetRestApi | available | yes (`rest-api-crud-lifecycle`) | 404 `NotFoundException` when missing; includes `rootResourceId` |
| DeleteRestApi | available | yes (`rest-api-crud-lifecycle`) | 202 Accepted; cascades resources/methods/integrations |
| CreateResource | available | yes (`proxy-integration-lifecycle`) | `POST /restapis/{id}/resources` or `…/resources/{parentId}` |
| PutMethod | available | yes (`proxy-integration-lifecycle`) | `PUT .../resources/{id}/methods/{http_method}` |
| PutIntegration | available | yes (`proxy-integration-lifecycle`) | `AWS_PROXY` → Lambda invoke URI |
| CreateDeployment | available | yes (`deployment-stage-lifecycle`) | `POST /restapis/{id}/deployments` |
| CreateStage | available | yes (`deployment-stage-lifecycle`) | `POST /restapis/{id}/stages` |
| Stage HTTP invoke | available | yes (`stage-http-invoke`) | `…/{stage}/_user_request_/…` → Lambda proxy (no SigV4) |
| GetResources / GetResource / GetMethod / GetIntegration | available | yes (`terraform-refresh-destroy`) | Terraform refresh; GetResources wire key `item` |
| GetDeployment / GetStage | available | yes (`terraform-refresh-destroy`) | Terraform read after create |
| DeleteStage / DeleteDeployment / DeleteResource / DeleteMethod / DeleteIntegration | available | yes (`terraform-refresh-destroy`) | Terraform destroy |
| Lambda AddPermission / RemovePermission / GetPolicy | available | yes (`terraform-refresh-destroy`) | `POST/DELETE/GET …/functions/{name}/policy` |

**Terraform:** [`examples/terraform/apigateway/`](examples/terraform/apigateway/) — green apply + HTTP invoke + destroy.

**Not in matrix (gap):** Console panel.

---

## Secrets Manager

Guide: [secretsmanager.md](secretsmanager.md) · Verify: `simulith verify secretsmanager`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateSecret | available | yes (`secret-crud-lifecycle`) | Plain `SecretString`; optional `KmsKeyId` |
| GetSecretValue | available | yes (`secret-crud-lifecycle`, `get-secret-value`) | By name or ARN; includes `VersionStages` for Terraform |
| ListSecrets | available | yes (`secret-crud-lifecycle`) | Full list (no pagination) |
| DeleteSecret | available | yes (`secret-crud-lifecycle`) | Immediate delete with `ForceDeleteWithoutRecovery` |
| TagResource | available | yes (`secret-tags`) | Terraform `aws_secretsmanager_secret` tags |
| UntagResource | available | yes (`secret-tags`) | Tag drift on destroy/update; `ListSecrets` returns `Tags` like AWS |

---

## KMS

Guide: [kms.md](kms.md) · Verify: `simulith verify kms`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateKey | available | yes (`cmk-alias-lifecycle`, `encrypt-decrypt-roundtrip`) | Symmetric CMK |
| DescribeKey | available | yes (`cmk-alias-lifecycle`) | Key ID, ARN, or alias |
| GetKeyPolicy | available | yes (`cmk-alias-lifecycle`) | Default policy stub; verified |
| GetKeyRotationStatus | available | yes (`cmk-alias-lifecycle`) | Stored flag; verified |
| EnableKeyRotation / DisableKeyRotation | available | yes (`cmk-alias-lifecycle`) | Rotation metadata; verified |
| CreateAlias | available | yes (`cmk-alias-lifecycle`) | `alias/...` |
| UpdateAlias | available | yes (`update-alias`) | Repoint an alias at another CMK (verified) |
| ListAliases | available | yes (`cmk-alias-lifecycle`) | Optional `KeyId` filter |
| Encrypt | available | yes (`encrypt-decrypt-roundtrip`) | Mock envelope ciphertext |
| Decrypt | available | yes (`encrypt-decrypt-roundtrip`) | Round-trip with Encrypt |
| DeleteAlias | available | yes (`cmk-alias-lifecycle`) | sim cleanup in verified |
| ScheduleKeyDeletion | available | yes (`cmk-alias-lifecycle`) | sim cleanup in verified |
| ListResourceTags | available | yes (`cmk-alias-lifecycle`) | verified |
| TagResource | available | yes (`cmk-alias-lifecycle`) | verified |
| UntagResource | available | yes (`cmk-alias-lifecycle`) | verified |

---

## Cognito (Identity Provider)

Guide: [cognito.md](cognito.md) · Verify: `simulith verify cognito`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateUserPool | available | yes (`user-pool-client-lifecycle`) | — |
| DescribeUserPool | available | yes (`user-pool-client-lifecycle`) | |
| ListUserPools | available | yes (`public-auth-groups-domain`) | |
| DeleteUserPool | available | yes (`user-pool-client-lifecycle`) | Cascades clients/groups/domain |
| UpdateUserPool | available | yes (`admin-pool-client-depth`) | Config merge |
| CreateUserPoolClient | available | yes (`user-pool-client-lifecycle`) | |
| DescribeUserPoolClient | available | yes (`admin-pool-client-depth`) | |
| ListUserPoolClients | available | yes (`user-pool-client-lifecycle`) | |
| DeleteUserPoolClient | available | yes (`user-pool-client-lifecycle`) | |
| UpdateUserPoolClient | available | yes (`admin-pool-client-depth`) | Client settings merge |
| CreateGroup / GetGroup / ListGroups / DeleteGroup | available | yes (`public-auth-groups-domain`) | |
| CreateUserPoolDomain / Describe / Delete | available | yes (`public-auth-groups-domain`) | Metadata only |
| JWKS GET `/{poolId}/.well-known/jwks.json` | available | yes (`admin-auth-jwks`) | RSA per pool |
| AdminCreateUser / AdminGetUser | available | yes (`admin-auth-jwks`) | — |
| AdminSetUserPassword / AdminConfirmSignUp | available | yes (`admin-auth-jwks`) | AdminSetUserPassword |
| AdminEnableUser / AdminDisableUser | available | yes (`admin-pool-client-depth`) | |
| AdminInitiateAuth | available | yes (`admin-auth-jwks`) | ADMIN_USER_PASSWORD_AUTH → RS256 JWT |
| InitiateAuth / RespondToAuthChallenge | available | yes (`public-auth-groups-domain`) | USER_PASSWORD_AUTH, USER_SRP_AUTH |
| SignUp / ConfirmSignUp | available | yes (`public-auth-groups-domain`) | Public self-registration |
| ForgotPassword / ConfirmForgotPassword | available | yes (`public-auth-groups-domain`) | In-memory reset codes; code read from SES outbox |
| ChangePassword | available | yes (`public-auth-groups-domain`) | Access Token + previous/proposed password |
| SetUserPoolMfaConfig / GetUserPoolMfaConfig | available | yes (`admin-pool-client-depth`) | Metadata; no TOTP challenge |
| TagResource | available | yes (`user-pool-tags`) | User pool tags; verified |
| UntagResource | available | yes (`user-pool-tags`) | User pool tags; verified |
| ListTagsForResource | available | yes (`user-pool-tags`) | User pool tags; verified |
| AddCustomAttributes | available | yes (`admin-pool-client-depth`) | Custom schema merge |
| ListUsers | available | yes (`admin-pool-client-depth`) | PreSignUp trigger pagination |

---

## SES (Simple Email Service)

Guide: [ses.md](ses.md) · Verify: `simulith verify ses`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| VerifyEmailIdentity / DeleteIdentity / ListIdentities | available | yes (`identity-template-lifecycle`) | Auto-verified locally |
| GetIdentityVerificationAttributes | available | yes (`identity-template-lifecycle`) | |
| CreateTemplate / Get / Update / Delete / ListTemplates | available | yes (`identity-template-lifecycle`) | Update/List not in default scenarios |
| SendEmail / SendTemplatedEmail / SendRawEmail | available | yes (`send-templated-email`) | Outbox; AWS send skipped (sandbox) |

---

## SNS (Simple Notification Service)

Guide: [sns.md](sns.md) · Verify: `simulith verify sns`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateTopic | available | yes (`topic-publish-lifecycle`) | Standard and FIFO (`.fifo` + `FifoTopic=true`) |
| DeleteTopic | available | yes (`topic-publish-lifecycle`) | Removes topic, subscriptions, and stored messages |
| ListTopics | available | yes (`topic-publish-lifecycle`) | |
| GetTopicAttributes | available | yes (`topic-publish-lifecycle`) | TopicArn, Owner, FifoTopic, ContentBasedDeduplication |
| SetTopicAttributes | available | yes (`set-topic-display-name`) | DisplayName persists (verified) |
| Publish | available | yes (`topic-publish-lifecycle`, `subscribe-sqs-fanout`) | Fan-out; FIFO group id + dedup. Filter policy applies on dispatch |
| GetSubscriptionAttributes | available | yes (`subscribe-sqs-fanout` in `simulith verify sns`) | PendingConfirmation false for sqs/lambda |
| Subscribe | available | yes (`subscribe-sqs-fanout`) | Protocols `lambda`, `sqs`. FilterPolicy exact string match |
| Unsubscribe | available | yes (`subscribe-sqs-fanout`) | |
| ListSubscriptionsByTopic | available | yes (`subscribe-sqs-fanout`) | |

**Not in matrix (gap):** S3 bucket notifications to SNS.

---

## EventBridge (CloudWatch Events)

Guide: [eventbridge.md](eventbridge.md) · Verify: `simulith verify eventbridge`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| PutRule / DeleteRule / DescribeRule / ListRules | available | yes (`rule-target-lifecycle`) | Default + custom bus; schedule or pattern |
| EnableRule / DisableRule | available | yes (`rule-target-lifecycle`) | |
| PutTargets / RemoveTargets / ListTargetsByRule | available | yes (`rule-target-lifecycle`) | Lambda ARN targets |
| Schedule → Lambda Invoke | available | yes (`schedule-lambda-invoke`) | `rate(...)`; `cron(...)` ≈ 1m; needs `node` |
| PutEvents (default + custom bus) | available | yes (`custom-bus-lifecycle`) | — |
| CreateEventBus / DeleteEventBus / DescribeEventBus / ListEventBuses | available | yes (`custom-bus-lifecycle`) | — |
| CreateArchive / DescribeArchive / ListArchives / UpdateArchive / DeleteArchive | available | yes (`archive-replay-lifecycle`) | PutEvents capture |
| StartReplay / DescribeReplay / ListReplays / CancelReplay | available | yes (`archive-replay-lifecycle`) | Destination bus required |

---

## CloudWatch Logs

Guide: [cloudwatch.md](cloudwatch.md) · Verify: `simulith verify cloudwatch`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateLogGroup / DeleteLogGroup / DescribeLogGroups | available | yes (`log-group-lifecycle`) | — |
| CreateLogStream / DeleteLogStream / DescribeLogStreams | available | yes (`put-log-events`) | DeleteLogStream |
| PutLogEvents | available | yes (`put-log-events`) | Sequence token after first batch |
| GetLogEvents | available | yes (`get-log-events`) | — |
| FilterLogEvents | available | yes (`filter-log-events`) | simple text filter |
| StartQuery / GetQueryResults / StopQuery | available | yes (`logs-insights`, `logs-insights-depth`, `logs-insights-parse`, `logs-insights-bin`, `logs-insights-pipeline`) | CWLI subset |

---

## CloudWatch Metrics

Guide: [cloudwatch-metrics.md](cloudwatch-metrics.md) · Verify: `simulith verify cloudwatch-metrics`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| PutMetricData | available | yes (`put-list-metrics`) | — |
| ListMetrics | available | yes (`put-list-metrics`) | |
| GetMetricStatistics | available | yes (`get-metric-statistics`) | |
| GetMetricData | available | yes (`get-metric-data`) | MetricDataQueries + MetricStat |
| PutDashboard | available | yes (`put-get-dashboard`) | see [cloudwatch-dashboards.md](cloudwatch-dashboards.md) |
| GetDashboard | available | yes (`put-get-dashboard`) | — |
| ListDashboards | available | yes (`list-dashboards`) | — |
| DeleteDashboards | available | yes (`delete-dashboards`) | — |
| Alarms | partial | see [cloudwatch-alarms.md](cloudwatch-alarms.md) (`put-describe-alarms`, `delete-alarms`, `alarm-evaluation`, `alarm-eval-depth`) |  remainder |

---

## VPC (EC2 networking)

Guide: [vpc.md](vpc.md) (networking) · EC2 compute / sidecar / launch templates: [ec2.md](ec2.md) · Verify: `simulith verify vpc` · compute/EBS/ASG: `simulith verify ec2`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateVpc / DescribeVpcs / DeleteVpc | available | yes (`vpc-subnet-sg-lifecycle`) | — |
| CreateSubnet / DescribeSubnets / DeleteSubnet | available | yes (`vpc-subnet-sg-lifecycle`) | |
| CreateSecurityGroup + ingress/egress | available | yes (`vpc-subnet-sg-lifecycle`) | DeleteSecurityGroup: `DescribeNetworkInterfaces` empty stub |
| IGW / route tables / gateway endpoints | available | yes (`igw-route-table-gateway-endpoint` in `simulith verify vpc`) | Metadata routing |
| Interface VPC endpoints | available | yes (`interface-vpc-endpoint-lifecycle`) | Stub ENI + DNS metadata; no PrivateLink data plane |
| NAT Gateway + Elastic IP | available | yes (`nat-gateway-lifecycle`) | Stub ENI + documentation-range public IP; no NAT/IGW packet path |
| Network ACLs | available | yes (`network-acl-lifecycle`) | Default + custom NACL metadata; rules are not enforced on packets |
| Lambda VpcConfig | available | yes (`lambda-vpc-proxy-reachability`) | invoke scenario in verify vpc |
| DescribeAvailabilityZones / DescribeInstances | available | yes (`describe-availability-zones`, `instance-metadata-lifecycle`) | EC2 compute metadata; `simulith verify ec2` |
| RunInstances / TerminateInstances | available | yes (`instance-metadata-lifecycle`, `instance-ssh-sidecar` when Docker present) | Docker SSH sidecar on host; key pairs + user-data |
| ImportKeyPair / DescribeKeyPairs / DeleteKeyPair | available | yes (`ec2-keypair-lifecycle` in `simulith verify ec2`) | SQLite `ec2_key_pairs`; injected into SSH sidecar |
| DescribeImages | available | yes (`ec2-describe-images` in `simulith verify ec2`) | AMI catalog + synthetic `ami-*`; filters subset |
| CreateLaunchTemplate / DescribeLaunchTemplates / DeleteLaunchTemplate | available | yes (`ec2-launch-template-lifecycle` in `simulith verify ec2`) | SQLite launch templates for ASG + Terraform `aws_launch_template` |

---

## Auto Scaling (EC2 capacity)

Guide: [ec2.md](ec2.md#auto-scaling-ec2-capacity) · Networking prerequisites: [vpc.md](vpc.md) · Depends on RunInstances SSH sidecar

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateAutoScalingGroup / UpdateAutoScalingGroup / DeleteAutoScalingGroup | available | yes (`autoscaling-launch-template-group` when Docker present) | Launch template required; synchronously scales via EC2 sidecar |
| DescribeAutoScalingGroups / SetDesiredCapacity | available | yes (`autoscaling-launch-template-group`) | |
| DescribeAutoScalingInstances | available | yes (`autoscaling-launch-template-group`) | |
| DescribeScalingActivities | available | yes (`autoscaling-launch-template-group`) | Stub empty activities list |

---

## EBS (EC2 API)

Guide: [ec2.md](ec2.md) · Volume detail: [ebs.md](ebs.md)

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateVolume / DescribeVolumes / DeleteVolume | available | yes (`ebs-volume-attach-lifecycle`) | Metadata-only volumes in SQLite; no real blocks |
| AttachVolume / DetachVolume | available | yes (`ebs-volume-attach-lifecycle`) | Attachment metadata ↔ instance ids; no block I/O |

---

## RDS (Postgres sidecar)

Guide: [rds.md](rds.md) · Verify: `simulith verify rds`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateDBSubnetGroup / Describe / Modify / Delete | available | yes (`db-instance-lifecycle`, `db-proxy-tcp-connect`) | — |
| CreateDBParameterGroup / Describe / Delete | available | yes (`db-instance-lifecycle`) | Metadata stub |
| ModifyDBParameterGroup / DescribeDBParameters | available | yes (`db-instance-lifecycle`) | User params persisted; not applied to sidecar; verified |
| ModifyDBInstance | available | yes (`db-instance-lifecycle`) | Backup/maintenance/deletion-protection metadata; verified |
| CreateDBInstance / Describe / Delete | available | yes (`db-instance-lifecycle`, `db-proxy-tcp-connect`) | Postgres 15 Docker sidecar |
| CreateDBProxy / Describe / Delete | available | yes (`db-proxy-tcp-connect`) | — |
| ModifyDBProxy | available | yes (`db-proxy-tcp-connect`) | Idle/debug metadata; verified |
| RegisterDBProxyTargets / DescribeDBProxyTargets / DeregisterDBProxyTargets | available | yes (`db-proxy-tcp-connect`) | TCP relay to instance |
| ModifyDBProxyTargetGroup / DescribeDBProxyTargetGroups | available | yes (`db-proxy-tcp-connect`) | Pool config persisted; verified |

---

## IAM

Guide: [iam.md](iam.md) · Verify: `simulith verify iam`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateRole / GetRole / UpdateRole / DeleteRole | available | yes (`rds-proxy-role-lifecycle`, `missing-role`) | UpdateRole MaxSessionDuration · ListInstanceProfilesForRole empty stub · DeleteRole conflicts on inline policies |
| TagRole / ListRoleTags / UntagRole | available | yes (`role-tags-lifecycle`) | Terraform `aws_iam_role` tags; verified |
| TagPolicy / ListPolicyTags / UntagPolicy | available | yes (`policy-tags-lifecycle`) | Terraform `aws_iam_policy` tags; verified |
| CreatePolicy / GetPolicy / DeletePolicy | available | yes (`rds-proxy-role-lifecycle`, `managed-policy-get`) | Managed policy subset · GetPolicyVersion / ListPolicyVersions stub |
| AttachRolePolicy / DetachRolePolicy / ListAttachedRolePolicies | available | yes (`rds-proxy-role-lifecycle`) | RDS Proxy role attach |
| PutRolePolicy / GetRolePolicy / DeleteRolePolicy | available | yes (`role-inline-policy`) | Inline role policies · ListRolePolicies returns stored names |
| ListRoles | available | yes (`list-roles-after-create`) | PathPrefix / Marker pagination; verified |

---

## Route 53

Guide: [route53.md](route53.md) · Verify: `simulith verify route53`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateHostedZone | available | yes (`hosted-zone-record-lifecycle`, `cname-record-upsert`, `delete-empty-hosted-zone`) | Idempotent on `CallerReference` |
| ListHostedZones | available | yes (`hosted-zone-record-lifecycle`) | Full list |
| GetHostedZone | available | yes (`hosted-zone-record-lifecycle`, `delete-empty-hosted-zone`) | Zone + delegation stub |
| ChangeResourceRecordSets | available | yes (`hosted-zone-record-lifecycle`, `cname-record-upsert`) | A/CNAME CREATE/UPSERT/DELETE |
| ListResourceRecordSets | available | yes (`hosted-zone-record-lifecycle`) | Start name/type filter |
| DeleteHostedZone | available | yes (`delete-empty-hosted-zone`, `hosted-zone-record-lifecycle`) | Empty zones only |
| GetChange | available | yes (`hosted-zone-record-lifecycle`) | `INSYNC` stub |

---

## ACM

Guide: [acm.md](acm.md) · Verify: `simulith verify acm`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| RequestCertificate | available | yes (`certificate-request-describe-list`, `certificate-client-token-idempotency`) | DNS validation only; ClientToken idempotency |
| DescribeCertificate | available | yes (`certificate-request-describe-list`) | Local validation stub → ISSUED |
| ListCertificates | available | yes (`certificate-request-describe-list`) | Optional status filter |
| DeleteCertificate | available | yes (`certificate-tags-delete`) | Terraform destroy |
| ListTagsForCertificate | available | yes (`certificate-tags-delete`) | Empty tag list stub |

---

## CloudFront

Guide: [cloudfront.md](cloudfront.md) · Verify: `simulith verify cloudfront`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateOriginAccessControl | available | yes (`oac-create-get`) | S3 OAC subset |
| GetOriginAccessControl | available | yes (`oac-create-get`) | By OAC id |
| CreateDistribution | available | yes (`distribution-oac-lifecycle`) | S3 origin + OAC ref; Deployed immediately |
| GetDistribution | available | yes (`distribution-oac-lifecycle`) | ETag header + config |
| ListDistributions | available | yes (`distribution-oac-lifecycle`) | Summary list for Terraform refresh |
| GetDistributionConfig | available | yes (`distribution-config-update-delete`) | Config-only read |
| UpdateDistribution | available | yes (`distribution-config-update-delete`) | Disable-on-destroy; ETag / If-Match |
| DeleteDistribution | available | yes (`distribution-config-update-delete`) | Terraform destroy |
| DeleteOriginAccessControl | available | yes (`distribution-config-update-delete`) | Terraform destroy |
| ListCachePolicies | available | yes (`managed-cache-policies`) | AWS managed catalog |
| GetCachePolicy | available | yes (`managed-cache-policies`) | AWS managed catalog |
| TagResource | available | yes (`distribution-tags`) | Distribution tags; verified |

---

## CloudFormation

Guide: [cloudformation.md](cloudformation.md) · Verify: `simulith verify cloudformation`

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| CreateStack | available | yes (`stack-lifecycle`, `nested-stack`, `ec2-launch-template-asg-stack`) | Sync `CREATE_COMPLETE`; provisions supported resource types |
| UpdateStack | available | yes (`stack-lifecycle`) | Replace-all recreate |
| DeleteStack | available | yes (`stack-lifecycle`) | Deletes provisioned resources + stack |
| DescribeStacks | available | yes (`stack-lifecycle`) | Optional name filter |
| DescribeStackEvents | available | yes (`stack-lifecycle`) | Newest first; inspection after create |
| DescribeStackResources | available | yes (`stack-lifecycle`) | Logical/physical IDs; inspection after create |
| ListStackResources | available | yes (`stack-lifecycle`) | Serverless CLI; inspection after create |

Supported CFN resource types: Lambda, IAM (`AWS::IAM::Role` and `AWS::IAM::Policy`), API Gateway, EventBridge, **`AWS::S3::Bucket`**, **`AWS::S3::BucketPolicy`** — see [cloudformation.md](cloudformation.md). Serverless hello green path shipped; use [`serverless-simulith`](examples/serverless/serverless-simulith/) plugin. Synthesized CDK templates (YAML, `AWS::CDK::Metadata`, `Custom::*` no-op) are accepted without provisioning those secondary types.

---

## Cost Explorer (local estimate)

Guide: [cost-explorer.md](cost-explorer.md) · Verify: `simulith verify cost` (always Simulith-only)

> Not real AWS Billing. Reference prices for developer education.

| Operation | API status | Verify | Notes |
| --- | --- | --- | --- |
| GetCostAndUsage | partial | yes (`get-cost-and-usage`) | `DAILY` / `MONTHLY`; metrics `UnblendedCost`, `UsageQuantity`; `GroupBy` `SERVICE` or `USAGE_TYPE` |
| GetDimensionValues | partial | — | `SERVICE`, `USAGE_TYPE` |
| Lambda GB-Second metering | available | yes (`api-metering` + invoke) | Inspector hook after successful Invoke |

---

## Verify scenario index

Quick reference — full runbook in [compatibility.md](compatibility.md).

| Service | Default scenarios | Extended (DynamoDB only) |
| --- | --- | --- |
| DynamoDB | `create-describe-table`, `put-get-item`, `query`, `scan`, `update-item`, `delete-item`, `missing-table` | `list-tables`, `delete-table`, `query-gsi`, `conditional-put`, `update-table`, `table-tags`, `batch-write-item`, `batch-get-item`, `transact-write-get-items`, `projection-expression`, `update-expression-add-delete`, `update-expression-if-not-exists`, `update-expression-if-not-exists-invalid`, `query-scan-1mb-pagination`, `parallel-scan`, `streams` |
| SQS | `create-get-queue-url`, `send-receive-delete`, `get-queue-attributes`, `list-queues`, `delete-queue`, `set-queue-attributes`, `send-message-batch`, `delete-message-batch`, `purge-queue`, `change-message-visibility`, `fifo-send-receive-dedup`, `dlq-redrive`, `queue-tags`, `missing-queue` | — |
| SSM | `put-get-parameter`, `put-overwrite`, `get-parameters-batch`, `get-parameters-by-path`, `delete-parameter`, `delete-parameters`, `describe-parameters`, `secure-string`, `parameter-tags`, `parameter-tier`, `missing-parameter` | — |
| S3 | `create-list-delete-bucket`, `put-get-object`, `head-object`, `delete-object`, `list-objects-v2-prefix`, `object-round-trip`, `bucket-state-config`, `list-object-versions`, `copy-delete-multipart`, `notifications-list-objects-v1`, `missing-bucket` | — |
| Lambda | `function-crud-lifecycle`, `invoke-sync-payload`, `invoke-async-event`, `function-url-invoke`, `layer-invoke`, `update-function-code`, `esm-sqs-lifecycle`, `list-functions-after-create`, `get-function-code-location`, `update-config-layer-catalog` | — |
| API Gateway | `rest-api-crud-lifecycle`, `proxy-integration-lifecycle`, `deployment-stage-lifecycle`, `stage-http-invoke`, `terraform-refresh-destroy` | — |
| Secrets Manager | `secret-crud-lifecycle`, `get-secret-value`, `secret-tags` | — |
| Cognito | `user-pool-client-lifecycle`, `admin-auth-jwks`, `public-auth-groups-domain`, `user-pool-tags`, `admin-pool-client-depth` | — |
| SES | `identity-template-lifecycle`, `send-templated-email` | — |
| SNS | `topic-publish-lifecycle`, `subscribe-sqs-fanout`, `set-topic-display-name` | — |
| EventBridge | `rule-target-lifecycle`, `schedule-lambda-invoke`, `custom-bus-lifecycle`, `archive-replay-lifecycle`, `schema-registry-discovery` | — |
| CloudWatch Logs | `log-group-lifecycle`, `put-log-events`, `get-log-events`, `filter-log-events`, `logs-insights`, `logs-insights-depth`, `logs-insights-parse`, `logs-insights-bin`, `logs-insights-pipeline` | — |
| CloudWatch Metrics | `put-list-metrics`, `get-metric-statistics`, `get-metric-data` | — |
| CloudWatch Alarms | `put-describe-alarms`, `delete-alarms`, `alarm-evaluation`, `alarm-eval-depth` | — |
| CloudWatch Dashboards | `put-get-dashboard`, `list-dashboards`, `delete-dashboards` | — |
| RDS | `db-instance-lifecycle`, `db-proxy-tcp-connect` | — |
| VPC | `vpc-subnet-sg-lifecycle`, `lambda-vpc-proxy-reachability`, `interface-vpc-endpoint-lifecycle`, `nat-gateway-lifecycle`, `network-acl-lifecycle`, `igw-route-table-gateway-endpoint` | — |
| EC2 compute | `describe-availability-zones`, `instance-metadata-lifecycle`, `instance-ssh-sidecar`, `ec2-ssm-session-control`, `ec2-ssm-data-channel-handshake`, `ec2-ssm-plugin-streaming`, `autoscaling-launch-template-group`, `ebs-volume-attach-lifecycle`, `ec2-keypair-lifecycle`, `ec2-describe-images`, `ec2-launch-template-lifecycle` | — |
| IAM | `rds-proxy-role-lifecycle`, `managed-policy-get`, `role-inline-policy`, `list-roles-after-create`, `policy-tags-lifecycle`, `role-tags-lifecycle`, `missing-role` | — |
| KMS | `cmk-alias-lifecycle`, `encrypt-decrypt-roundtrip`, `update-alias` | — |
| Route 53 | `hosted-zone-record-lifecycle`, `cname-record-upsert`, `delete-empty-hosted-zone` | — |
| ACM | `certificate-request-describe-list`, `certificate-client-token-idempotency`, `certificate-tags-delete` | — |
| CloudFront | `oac-create-get`, `distribution-oac-lifecycle`, `distribution-config-update-delete`, `managed-cache-policies`, `distribution-tags` | — |
| CloudFormation | `stack-lifecycle`, `validate-template`, `nested-stack`, `ec2-launch-template-asg-stack` | — |
| Cost estimate | `get-cost-and-usage`, `api-metering`, `inventory-refresh` | — |

```bash
simulith verify dynamodb --skip-aws
simulith verify dynamodb --skip-aws --filter extended
simulith verify sqs --skip-aws
simulith verify ssm --skip-aws
simulith verify s3 --skip-aws
simulith verify lambda --skip-aws
simulith verify apigateway --skip-aws
simulith verify secretsmanager --skip-aws
simulith verify cognito --skip-aws
simulith verify ses --skip-aws
simulith verify sns --skip-aws
simulith verify eventbridge --skip-aws
simulith verify cloudwatch --skip-aws
simulith verify cloudwatch-metrics --skip-aws
simulith verify rds --skip-aws
simulith verify vpc --skip-aws
simulith verify ec2 --skip-aws
simulith verify iam --skip-aws
simulith verify kms --skip-aws
simulith verify route53 --skip-aws
simulith verify acm --skip-aws
simulith verify cloudfront --skip-aws
simulith verify cloudformation --skip-aws
simulith verify cost
```

---

## Related

- [compatibility.md](compatibility.md) — running verify and reports
- [quickstart.md](quickstart.md) — onboarding
- [README.md](README.md) — doc index
