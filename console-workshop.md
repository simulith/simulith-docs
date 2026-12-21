# Console workshop — per-service manual tutorial

Step-by-step guide to exercise the **Simulith Console** as an end user. Each shipped panel has a minimal flow, what you should see when it works, and a **UX** checklist (copy, errors, timing, clarity).

> **Scope:** web UI at **http://localhost:9080** only. This does not replace `simulith verify` against AWS or Terraform workflows.
> **Automated workshop (Playwright):** `cd console && npm run test:e2e:workshop` runs the same section index as this doc (after reset + seed). Writes `console/e2e-artifacts/workshop-report.json` and `workshop-screenshots/*.png` on section failure. Long run (~15+ min); not part of default CI.
> **Panel depth CI:** happy paths also live in `console/e2e/panel-depth-batch*.spec.ts` — not a substitute for UX judgment.
> **Panel contract:** [console.md](console.md) · **API parity / verify:** [compatibility-matrix.md](compatibility-matrix.md) · **Seed:** [seed.md](seed.md)

---

## Setup (once per session)

1. From `runtime/` — local build or a **published** image:

   ```bash
   # Local build
   docker compose -f docker-compose.all-in-one.yml up --build

   # Published image (pin a release tag, e.g. 0.405.0)
   SIMULITH_VERSION=0.405.0 docker compose -f docker-compose.all-in-one.published.yml pull
   SIMULITH_VERSION=0.405.0 docker compose -f docker-compose.all-in-one.published.yml up -d
   ```

2. Open **http://localhost:9080**.
3. On the **Dashboard**, confirm **Connected** (top bar; repeats `/runtime/health` only — it does **not** refresh panel data).
4. Click **Seed demo data** (tables, queues, `demo-fn`, `demo-api`, etc. — see [seed.md](seed.md)).
5. After **Reset local state**, run **Seed demo data** again before other panels (reset wipes APIs, queues, and functions).
6. Optional: keep **Request Inspector** open in another tab to watch `/runtime` proxy traffic.

### Suggested order (first full pass after seed)

DynamoDB **§1** → SQS **§2** → SSM **§3** → S3 **§4** → Lambda **§5** (leave SQS trigger **Disabled** until you finish §2) → API Gateway **§6** → remaining index panels.

Cross-service flows you exercised manually: **§2 + §5** (queue + optional enabled trigger), **§6** (stage invoke needs deploy + stage on new APIs).

### UX checklist (repeat for each service)

Mentally check (or note issues):

- [ ] Panel loads without an infinite spinner (&lt; ~5 s on typical hardware).
- [ ] After an action, **clear feedback** (toast, new row, badge).
- [ ] On failure, the message says **what** failed; the UI is not left ambiguous.
- [ ] Delete/destroy asks for confirmation or is clearly irreversible.
- [ ] Panel data updates without a full browser refresh where auto-refresh exists (e.g. SQS peek on **Send and receive**); otherwise manual reload or repeat the action is expected.

---

## Index

| # | Service | Route |
| ---: | --- | --- |
| 0 | [Dashboard](#0-dashboard) | `/` |
| 1 | [DynamoDB](#1-dynamodb) | `/dynamodb` |
| 2 | [SQS](#2-sqs) | `/sqs` |
| 3 | [SSM](#3-ssm) | `/ssm` |
| 4 | [S3](#4-s3) | `/s3` |
| 5 | [Lambda](#5-lambda) | `/lambda` |
| 6 | [API Gateway](#6-api-gateway) | `/apigateway` |
| 7 | [Secrets Manager](#7-secrets-manager) | `/secretsmanager` |
| 8 | [EventBridge](#8-eventbridge) | `/eventbridge` |
| 9 | [CloudWatch](#9-cloudwatch) | `/cloudwatch` |
| 10 | [Cognito](#10-cognito) | `/cognito` |
| 11 | [SES](#11-ses) | `/ses` |
| 12 | [SNS](#12-sns) | `/sns` |
| 13 | [EC2](#13-ec2) | `/ec2` |
| 14 | [VPC](#14-vpc) | `/vpc` |
| 15 | [RDS](#15-rds) | `/rds` |
| 16 | [IAM](#16-iam) | `/iam` |
| 17 | [KMS](#17-kms) | `/kms` |
| 18 | [Route 53](#18-route-53) | `/route53` |
| 19 | [ACM](#19-acm) | `/acm` |
| 20 | [CloudFront](#20-cloudfront) | `/cloudfront` |
| 21 | [CloudFormation](#21-cloudformation) | `/cloudformation` |
| 22 | [Billing](#22-billing) | `/billing` |
| 23 | [Verify](#23-verify) | `/verify` |
| 24 | [Request Inspector](#24-request-inspector) | `/inspector` |

---

## 0. Dashboard

**Goal:** Confirm the Console talks to the runtime and seed works.

**Steps**

1. Open `/` — status **Connected**.
2. Review the **service grid** (counts may be &gt; 0 after seed).
3. **Seed demo data** again (idempotent) — no error toast.
4. **Reset local state** — counts drop to empty / minimal.
5. **Seed demo data** again before other panels.

**Success:** Seed and reset finish without error toasts; after seed, later panels show resources.

**UX:** Is it obvious that Reset wipes everything? Does Connected show failure if you stop the container?

---

## 1. DynamoDB

**Goal:** Table, items, and (optional) index.

**After seed:** table `Demo` with items `1` / `2`.

**Steps (seed)**

1. Sidebar → **DynamoDB**.
2. Select **Demo** in the list.
3. **Explore items** tab → **Put item** (Simple): `Id` = `e2e-1`, attribute `Name` = `ConsoleTest` → save.
4. Edit or delete the item.
5. **Indexes** tab — on provisioned tables, try **Create index** (unique name), then delete index.

**Steps (new table)**

1. **Create table** → name `E2eTable` + partition key → create.
2. Confirm it appears in the list → **Delete table** → confirm.

**Success:** Items visible after put; save/delete messages; new table in the list.

**UX:** Is Simple vs JSON document clear? Does Delete table warn you?

**AWS:** Same flow in the AWS Management Console DynamoDB (different account/region). This workshop does not require AWS.

---

## 2. SQS

**Goal:** Queue, send, receive, and understand peek vs poller drain.

**After seed:** `demo-queue` with one message (`hello from seed`). The `demo-fn` event source mapping is **disabled**, so messages stay on the queue until you send/receive/delete manually.

**Steps (seed)**

1. **SQS** → open `demo-queue` (tab **Send and receive**).
2. **Available messages (peek)** — should list the seed message (peek is non-destructive).
3. **Send message** → body `hello-console` → send; peek or **Poll for messages** updates after the action.
4. **Poll for messages** (receive with visibility timeout) → receipt handle → **Delete message** or wait for visibility to expire.
5. Optional **Purge queue** — empty queue (re-seed on Dashboard if you need seed data again).

**Steps (new queue)**

1. **Create queue** → name `e2e-sqs-…` → **Create queue**.
2. Send a message → appears in peek/receive after send or within the auto-refresh interval.

**When Lambda polls this queue (§5)**

If **`demo-fn` → `demo-queue`** trigger is **Enabled**, the runtime drains messages in the background. Peek and approximate counts may look stale until you **change queue and back**, use **Poll for messages**, or wait (~5–10 s on current Console builds with auto-refresh on this tab). A **callout** links to Lambda triggers. Top bar **Refresh** only rechecks **Connected** — not SQS.

**Success:** `Queue … created`; seed/peek shows messages when the trigger is disabled.

**UX:** Is peek vs **Poll for messages** clear? Is the Lambda callout visible when a mapping is enabled?

---

## 3. SSM

**Goal:** Parameters by path and filters.

**After seed:** `/app/demo/api-url`, `/app/demo/env` (and related demo params).

**Note:** Seed value for `api-url` is a **placeholder** (`http://localhost:8080`), not the Console host port (`9080`). Treat it as demo text, not your runtime URL.

**Steps**

1. **SSM** → browse `/app/demo` or list parameters.
2. **Put parameter** → name `/app/demo/e2e-manual`, value `test`, type **String** → **Put parameter**.
3. Edit value → save.
4. **DescribeParameters** filter: **BeginsWith** `/app/demo` → **Run describe** — lists your params.
5. **Delete parameter** for the test param.

**Steps (SecureString)**

1. **Put parameter** → type **SecureString** → save.
2. Read the mock encryption notice (not real KMS).

**Success:** `Parameter … saved (String)` and a row with the name in `code`.

**UX:** Are Equals/BeginsWith filters easy to find?

---

## 4. S3

**Goal:** Bucket, objects, and bucket settings.

**After seed:** `demo-bucket` with `readme.txt`.

**Steps (seed)**

1. **S3** → `demo-bucket`.
2. **Objects** tab → upload a small file → download → delete object.
3. **Properties** → versioning, encryption (SSE-S3 or SSE-KMS), block public access — save.
4. **Permissions** → policy / CORS / tags (change a test tag).

**Steps (new bucket)**

1. **Create bucket** → globally unique name `e2e-bucket-…` → **Create bucket**.
2. Upload object → delete bucket (empty first).

**Optional:** file ≥ 5 MiB → **multipart** upload message.

**Success:** `Bucket … created`, `Uploaded …`, object in list.

**UX:** Do folder breadcrumbs help? Are invalid bucket names explained clearly?

---

## 5. Lambda

**Goal:** Invoke a function, optional SQS trigger, and inspect configuration.

**Requires:** `node` or `python3` on the runtime host PATH (invoke).

**After seed:** `demo-fn` (handler echoes the Lambda proxy event).

**Steps**

1. **Lambda** → **Functions** tab → `demo-fn`.
2. **Test** tab → JSON `{"key":"console"}` → **Invoke** → response visible.
3. **Configuration** — change timeout (e.g. 10 s) → save.
4. **Triggers** tab — seed mapping **`demo-queue`** shows **Disabled** (expected). Finish SQS **§2** before enabling polling.
5. **Enable SQS trigger (optional lab):** the Console cannot flip an existing mapping to Enabled — **Delete trigger**, then **Add trigger** → queue `demo-queue`, batch size (e.g. 10), check **Enabled** → **Create mapping**. State should show **Enabled**.
6. With trigger enabled: send a message on **SQS** `demo-queue` → check **Monitor** (invocations) or wait for SQS peek/count auto-refresh; messages leave the queue when processed.
7. Return to manual SQS exercises: **Delete trigger** and **Add trigger** again with **Enabled** unchecked, or use queue **`e2e-sqs-…`** from §2.
8. **Monitor** — metrics/alarms (may be sparse; no fatal error).

**Extra**

1. **Layers** tab → **Publish layer version** (small zip) → name `e2e_layer_…` → **Publish**.

**Success:** Test invoke works; optional trigger lab shows invocations when messages are sent to `demo-queue`.

**UX:** Is “delete + recreate trigger to enable” discoverable? Does Monitor help when SQS UI is quiet?

---

## 6. API Gateway

**Goal:** REST API stage invoke (`/_user_request_/`) and HTTP test from the Console.

**After seed:** `demo-api` (stage `dev`, `/{proxy+}` ANY → `demo-fn`).

**Prerequisite:** Run **Seed demo data** on the Dashboard after a reset. New APIs need an existing Lambda (e.g. `demo-fn`).

**Steps (seed — `demo-api`)**

1. **API Gateway** → select **`demo-api`**.
2. **Resources** — note `/{proxy+}` (ANY) → Lambda proxy.
3. **Stages** — **Stage name** `dev` → **Load stage** (must succeed; shows Deployment + Invoke URL).
4. **Test** — **Stage URL** (not Direct path) → Method **GET**, Path **`hello`** → **Test**.

**Success (seed):** `Status 200` and JSON from `demo-fn` (`ok`, `source`, …).

**Steps (new API — full path)**

New REST APIs start with only the root resource `/`. They have **no stage** until you deploy.

1. **Create API** → name `e2e-api-…` → **Create API**.
2. **Resources** → select **`/`** → **Create method**:
   - Parent `/`, resource name **`hello`** (path **`/hello`**)
   - Method **GET**, Lambda **`demo-fn`** → **Create** (toast confirms route).
3. **Stages** → **Create deployment** (or header **Deploy API**).
4. **Create stage from deployment** → stage name **`dev`** (or `test`).
5. **Load stage** with that same name (Deployment + Invoke URL visible).
6. **Test** → **Stage URL** → Method **GET**, Path **`hello`**, stage name matches step 5 → **Test**.

**Success (new API):** `Status 200` with Lambda JSON (not **404**).

**If Test returns 404**

- Stage name in **Test** does not exist (create + **Load stage** first).
- Path does not match a resource (default Test path is `hello`; create `/hello` or change Path).
- HTTP method mismatch (Console Test supports GET/POST only).
- Route added **after** the last deployment → **Create deployment** again and bind a **new** stage (existing stages are not auto-updated).

**UX:** Does **Load stage** failure explain missing stage? Is deploy + stage obvious before Test? Are empty custom domain tabs non-confusing?

---

## 7. Secrets Manager

**Goal:** Create and reveal a secret.

**After seed:** `demo-secret`.

**Steps**

1. **Secrets Manager** → `demo-secret` → **Reveal** / view value.
2. **Store a new secret** → name `e2e/secret-…`, value JSON `{"e2e":true}` → **Store**.
3. **Delete** the test secret.

**Success:** `Secret … stored`; value visible after reveal.

**UX:** Is mock storage (not real KMS envelope) obvious?

---

## 8. EventBridge

**Goal:** Rules and event buses.

**After seed:** `demo-rule` → `demo-fn`.

**Steps**

1. **EventBridge** → open `demo-rule` — targets visible.
2. **Send test event** (PutEvents) — no error.
3. **Create rule** → name `E2eRule…` → schedule or pattern → **Create rule**.
4. **Create event bus** → name `e2e-bus-…` → **Create** → row **Delete event bus**.

**Success:** `Rule … created`, `Event bus … created/deleted`.

**UX:** Can you choose schedule vs pattern without external docs?

---

## 9. CloudWatch

Five tabs in one panel. Do at least **one action per tab**.

### 9a. Logs

**After seed:** `/aws/lambda/demo-fn`.

1. **Logs** tab → seed group → stream → events.
2. **Create log group** → `/e2e/cw-manual` → **Create**.
3. **Put log events** or filter → **Delete log group** for the test group.

**Success:** `Created log group …`, events listed.

### 9b. Metrics

1. **Metrics** tab → **Put metric data**.
2. Namespace `Simulith/ManualTest` → **Put**.
3. Namespace appears in the selector and a row shows a timestamp.

**Success:** `Metric datapoint published`.

### 9c. Alarms

1. **Alarms** tab → **Create alarm** → name `e2e-alarm-…` → **Create**.
2. Select alarm → **Set state** → `ALARM` → **ALARM** badge.
3. Optional: create an **SNS** topic and set **Alarm SNS action** when creating the alarm.

**Success:** `Alarm … created`, `set to ALARM`.

### 9d. Dashboards

1. **Dashboards** tab → **Create dashboard** → name `e2e-dash-…` → **Create**.

**Success:** `Dashboard … created` (JSON editor; no widget rendering).

### 9e. Insights

1. Create log group `/e2e/insights-…` on **Logs** if needed.
2. **Insights** tab → pick group → **Run query**.
3. Wait for **Query Complete**.

**UX (all CW tabs):** Does tab switching keep context? Does Insights explain an empty log group?

---

## 10. Cognito

**Goal:** Pool, users, and auth debugger.

**After seed:** `demo-pool`, client `demo-client`.

**Steps (seed)**

1. **Cognito** → `demo-pool`.
2. **Users** tab → create a test admin user.
3. **Auth debugger** — InitiateAuth with user/password → tokens visible.

**Steps (new pool)**

1. **Create user pool** → name `E2ePool…` → **Create**.

**Success:** `User pool … created`; tokens in debugger.

**UX:** Is missing Hosted UI documented in-panel? Are groups/JWKS navigable?

---

## 11. SES

**Goal:** Identity, template, and outbox.

**After seed:** `demo@simulith.local`, `demo-template`.

**Steps**

1. **SES** → seed identity → templates tab → `demo-template`.
2. **Send test email** (plain or templated).
3. Check **outbox** — captured message.
4. **Create identity** → email `e2e-ses-…@example.com` → **Create**.

**Success:** `Verified identity … (local)`; new outbox rows.

**UX:** Is it clear there is no SMTP to the public internet?

---

## 12. SNS

**Goal:** Topic, publish, and attributes.

**After seed:** `demo-alarm`.

**Steps (seed)**

1. **SNS** → `demo-alarm`.
2. **Attributes** tab → **DisplayName** `Console test` → save.
3. **Publish** → message → delivery log / peek.

**Steps (new topic)**

1. **Create topic** → `e2e-sns-…` → **Create topic**.
2. **Subscribe** (SQS or other per UI) → **Publish**.

**Success:** `Created topic …`, message in log.

**UX:** Is FIFO vs standard obvious when creating?

---

## 13. EC2

**Goal:** Instance (sidecar) and EBS volume.

**Requires:** **Docker** on the runtime host for **Launch instances**.

**Steps**

1. Recommended: create VPC/subnet in [VPC](#14-vpc) first if **Launch** needs a subnet.
2. **EC2** → **Instances** tab → **Launch instances**.
3. Name `e2e-ec2-…` → default subnet → **Launch**.
4. Wait for toast `Launched … instance(s)` and id `i-…`.
5. Read **SSH** hint if shown.
6. **Terminate** the test instance.
7. **Volumes** tab → **Create volume** → **Attach** / **Detach** → **Delete** (per UI).

**Success:** Instance id visible; volume in list.

**UX:** Without Docker, is the button disabled with an explanation? Session Manager is **not** in Console — CLI only ([ec2.md](ec2.md)).

---

## 14. VPC

**Goal:** VPC, subnet, and security group.

**After seed:** `demo-vpc`, `demo-database-subnet`, `demo-postgres-sg`.

**Steps (seed)**

1. **VPC** — confirm seed rows.

**Steps (create)**

1. **Create VPC** → tag name `e2e-vpc-…` → **Create** → `VPC vpc-… created`.
2. Or **Create network** (wizard) → name + optional subnet → **Create** → `Network created …`.

**Success:** Named rows in the table.

**UX:** Is wizard vs Create VPC clear? (Real IGW/NAT → Terraform.)

---

## 15. RDS

**Goal:** Postgres instance and proxies.

**Requires:** **Docker** on the runtime host.

**After seed:** `demo-db` (if seed did not skip RDS).

**Steps (seed)**

1. **RDS** → **DB instances** → `demo-db` — status, endpoint `127.0.0.1:…`.

**Steps (create)**

1. **Create database** → id `e2edb…`, strong password → **Create** (~1 min).
2. **DB Proxies** tab — list; create a test proxy if the UI offers it.

**Success:** `Database … created`.

**UX:** If Docker was missing, did seed warn and does the panel explain missing `demo-db`?

---

## 16. IAM

**Goal:** Roles and policies.

**After seed:** `demo-rds-proxy-role`.

**Steps (seed)**

1. **IAM** → open seed role → attached policies → readable JSON.

**Steps (create)**

1. **Create role** → name `E2eRole…` → **Create**.
2. **Detach** / **Delete role** for the test role (keep seed role if RDS tests depend on it).

**Success:** `Role … created`.

**UX:** Is it clear local IAM does not enforce like AWS?

---

## 17. KMS

**Goal:** CMK, alias, encrypt/decrypt.

**After seed:** `alias/demo-key`.

**Steps (seed)**

1. **KMS** → demo alias → **Encrypt** / **Decrypt** test plaintext.

**Steps (create)**

1. **Create key** → alias `e2e-kms-…` → **Create key** → `Key created`.
2. Optional: **Schedule key deletion** on the test key.

**Success:** Sensible ciphertext/plaintext; alias in table.

**UX:** Mock crypto notice visible.

---

## 18. Route 53

**Goal:** Hosted zone and records.

**After seed:** `demo.simulith.local` (`www` A, `cdn` CNAME).

**Steps (seed)**

1. **Route 53** → seed zone → records.

**Steps (create)**

1. **Create zone** → `e2e-….local` → **Create zone**.
2. **UPSERT** test **A** or **CNAME** → delete test record.

**Success:** `Hosted zone created`.

**UX:** Warning that DNS does not resolve on the public internet?

---

## 19. ACM

**Goal:** Certificates.

**After seed:** `demo.simulith.local` (ISSUED).

**Steps**

1. **ACM** → seed cert → **Describe** (ISSUED).
2. **Request certificate** → domain `e2e-acm-….example.com` → **Request certificate**.

**Success:** `Requested certificate for …`.

**UX:** DNS validation stub explained in-panel or via doc link.

---

## 20. CloudFront

**Goal:** Distribution and OAC.

**After seed:** `E0DEMOCF00001`.

**Steps (seed)**

1. **CloudFront** → seed distribution → detail + OAC.

**Steps (create)**

1. **Create distribution** → dialog → **Create distribution** → `Created distribution …`.

**Success:** `d….cloudfront.net` in the UI.

**UX:** No real edge — is that stated clearly?

---

## 21. CloudFormation

**Goal:** Stacks and template.

**Steps**

1. **CloudFormation** — if no stacks yet, create one:
2. **Create stack** → name `E2eStack…`, minimal JSON template:

   ```json
   {"Resources":{"Wait":{"Type":"AWS::CloudFormation::WaitConditionHandle"}}}
   ```

   Parameters `{}` → **Create stack**.
3. List → events → resources → template.
4. **Delete stack** for the test stack.

**Success:** `Stack … created`; events reach COMPLETE.

**UX:** Is the JSON editor usable? Are template errors readable?

---

## 22. Billing

**Goal:** Local cost estimate.

**Steps**

1. **Billing** → presets Today / 7d / 30d.
2. Confirm **Estimated total** and **Live** badge (no `Failed to load cost data`).
3. **Sync inventory** → table by service / usage type.

**Success:** Sensible numbers or zeros; no persistent error state.

**UX:** Is “estimate only” visible so it is not confused with an AWS invoice?

---

## 23. Verify

**Goal:** Import a compatibility report (verify does not run in the UI).

**Steps**

1. In a terminal (runtime on `:4566` or proxy):

   ```bash
   simulith verify sqs --skip-aws --save-last
   ```

2. **Verify** panel → paste JSON or upload `.simulith/verify-last.json`.
3. **Import JSON** → `Loaded sqs report from JSON`, **All passed** (or failed scenarios visible).

**Success:** Summary and scenario list.

**UX:** Do failures show a readable diff when present?

---

## 24. Request Inspector

**Goal:** See HTTP/SDK traffic after using other panels.

**Steps**

1. **Request Inspector** → enable refresh.
2. In **S3**, upload an object.
3. Return to Inspector — new row for S3, status 200, inspectable payload.
4. **Clear history**.

**Success:** Request appears within ~5 s.

**UX:** Do service filters help? Are 4xx errors highlighted?

---

## End of session

1. **Reset local state** on the Dashboard (optional).
2. Note services with UX issues (vague message, dead button, broken layout).
3. For automated regression: `cd console && npm run test:e2e` (default CI matrix). For the full workshop report: `npm run test:e2e:workshop`.

---

## Relation to the AWS Management Console

This workshop does **not** require repeating every step in AWS. Useful mental mapping:

| Simulith Console | AWS equivalent |
| --- | --- |
| Same click sequence in the panel | Same service in AWS Console |
| Data in SQLite / local disk | Data in your AWS account |
| Endpoint via `:9080/runtime` proxy | Regional HTTPS endpoint |

To validate **API parity** with the cloud, run `simulith verify <service>` **without** `--skip-aws` from a terminal — not from the Console.
