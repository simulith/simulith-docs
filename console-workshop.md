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

   # Published image (pin a release tag, e.g. 0.406.0)
   SIMULITH_VERSION=0.406.0 docker compose -f docker-compose.all-in-one.published.yml pull
   SIMULITH_VERSION=0.406.0 docker compose -f docker-compose.all-in-one.published.yml up -d

   # EC2 launch (§13), RDS seed, and Postgres sidecars need host Docker — add sidecar overlay:
   SIMULITH_VERSION=0.406.0 docker compose \
     -f docker-compose.all-in-one.published.yml \
     -f docker-compose.all-in-one.sidecar.yml pull
   SIMULITH_VERSION=0.406.0 docker compose \
     -f docker-compose.all-in-one.published.yml \
     -f docker-compose.all-in-one.sidecar.yml up -d
   ```

   **EC2 launch (section 13), RDS seed, and Postgres sidecars** need **Docker** on the Simulith runtime host `PATH`. In the default all-in-one container, mount the host `docker.sock` so `RunInstances` can start sidecars (see [docker.md](docker.md) and [ec2.md](ec2.md#ec2-ssh-sidecar)).

   **Pre-pull OpenSSH on that host** before the first EC2 launch (avoids `lscr.io` rate limits on `docker run`):

   ```bash
   docker pull "${SIMULITH_EC2_SSH_IMAGE:-lscr.io/linuxserver/openssh-server:latest}"
   ```

   **After upgrading** to **0.406.0** or newer from an older image, run **Seed demo data** once so the fixture includes **`demo-ec2-sg`** (tcp/22 for EC2 SSH sidecar). Older seeds only had **`demo-postgres-sg`** (5432) — EC2 **Launch** will warn or fail RunInstances until you re-seed. See [seed.md](seed.md).

2. Open **http://localhost:9080**.
3. On the **Dashboard**, confirm **Connected** (top bar; repeats `/runtime/health` only — it does **not** refresh panel data).
4. Click **Seed demo data** (tables, queues, `demo-fn`, `demo-api`, VPC/RDS fixtures when Docker is available, etc. — see [seed.md](seed.md)). Seed does **not** create CloudFormation stacks.
5. After **Reset local state**, run **Seed demo data** again before other panels (reset wipes APIs, queues, and functions).
6. Optional: keep **Request Inspector** open in another tab to watch `/runtime` proxy traffic.

### Suggested order (first full pass after seed)

DynamoDB **section 1** → SQS **section 2** → SSM **section 3** → S3 **section 4** → Lambda **section 5** (leave SQS trigger **Disabled** until you finish section 2) → API Gateway **section 6** → Secrets **section 7** → EventBridge **section 8** → **invoke `demo-fn` once** → CloudWatch **section 9** (seed log group) → Cognito **section 10** → SES **section 11** → SNS **section 12** → remaining index panels.

Cross-service flows:

| Flow | Why |
| --- | --- |
| **sections 2 + 5** | Queue exercises vs optional **Enabled** SQS trigger |
| **section 5 → section 9** | Lambda invoke creates **`/aws/lambda/demo-fn`** logs (View CloudWatch logs link on Test tab) |
| **section 6** | New APIs need deploy + stage before **Test** (**Stage URL**); seed `demo-api` already has stage `dev` |
| **sections 9c + 12** | CloudWatch alarm optional **SNS actions** can target seed topic **`demo-alarm`** |
| **sections 10 + 11** | Cognito verification codes appear in **SES → Outbox** (in-panel notice) |
| **sections 13–15** | EC2 **RunInstances** needs a subnet + SSH-capable SG; seed provides **`demo-database-subnet`** + **`demo-ec2-sg`**; RDS **`demo-db`** uses **`demo-postgres-sg`** (not for EC2 launch) |
| **section 14 → section 13** | Optional lab: create your own VPC/subnet in **section 14** before **Launch instances** instead of using seed networking |
| **section 21** | No stacks from seed — always **Create stack** in the UI (or CLI) for a first stack |

**Seed networking (after seed, from [seed.md](seed.md))**

| Resource | Name / id | Workshop use |
| --- | --- | --- |
| VPC | **`demo-vpc`** (`10.0.0.0/16`) | RDS + EC2 subnet parent |
| Subnet | **`demo-database-subnet`** | EC2 **Launch** subnet dropdown |
| Security group | **`demo-postgres-sg`** | tcp **5432** from VPC — **RDS** only; do **not** select for EC2 launch |
| Security group | **`demo-ec2-sg`** | tcp **22** from VPC — default-friendly for EC2 SSH sidecar (**0.406.0+** seed) |
| RDS instance | **`demo-db`** | Inspect on **RDS** when Docker applied seed RDS block |
| CloudFormation | — | **Not seeded** — use **section 21** |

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

**Goal:** Table, items, indexes, and (optional) streams.

**Route:** `/dynamodb`.

**After seed:** table **`Demo`** (partition key `Id`) with items `1` / `2`.

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create table**, **Refresh** |
| **Tables** panel (left) | Click a table name row (`Demo` is a selectable row, not a separate Demo button) |
| Table detail (right) | Tabs **Overview · Explore items · Indexes · Streams**; **Delete table** on the table header |

Gray **Notice** explains Simple vs JSON document mode and Explore filters.

**Steps (seed — `Demo`)**

1. Sidebar → **DynamoDB** → click **`Demo`** in **Tables**.
2. **Explore items** tab → **Create item**.
3. Dialog **Create item:** **Simple** mode — `Id` = `e2e-1`, add attribute `Name` = `ConsoleTest` → **Create item**; or **JSON view** with `{"Id":"e2e-…","Name":"…"}` (same as Playwright workshop).
4. Row appears → select item → **Edit** / **Delete** (confirm).
5. **Indexes** tab — **Create index** (unique name) on provisioned-capacity tables, then delete test index.
6. Optional **Streams** tab → **Enable stream** (lab).

**Steps (new table)**

1. Header → **Create table** → name `E2eTable…`, partition key → **Create**.
2. Table appears in **Tables** → open → **Delete table** → confirm.

**Success:** `Item saved` / JSON saved toast; item visible in Explore; `Table … created`.

**Automated e2e (`1-dynamodb`):** Select `Demo` → **Create item** via **JSON view** only.

**UX:** Is Simple vs **JSON view** obvious? Does **Delete table** warn you?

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

**When Lambda polls this queue (section 5)**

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
4. **Triggers** tab — seed mapping **`demo-queue`** shows **Disabled** (expected). Finish SQS **section 2** before enabling polling.
5. **Enable SQS trigger (optional lab):** the Console cannot flip an existing mapping to Enabled — **Delete trigger**, then **Add trigger** → queue `demo-queue`, batch size (e.g. 10), check **Enabled** → **Create mapping**. State should show **Enabled**.
6. With trigger enabled: send a message on **SQS** `demo-queue` → check **Monitor** (invocations) or wait for SQS peek/count auto-refresh; messages leave the queue when processed.
7. Return to manual SQS exercises: **Delete trigger** and **Add trigger** again with **Enabled** unchecked, or use queue **`e2e-sqs-…`** from section 2.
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

**Automated e2e (`6-apigateway`):** Opens seed **`demo-api`** → tab **Test** → **Test** without an explicit **Load stage** step (assumes seeded stage `dev` and default path work). If e2e fails, run manual **Load stage** for `dev` then retry.

---

## 7. Secrets Manager

**Goal:** List secrets, retrieve value, store and delete test secrets.

**Route:** `/secretsmanager`.

**After seed:** `demo-secret`.

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Store a new secret**, **Refresh** |
| Yellow **Notice** | Local mock — plaintext in session, not real KMS |
| **Secrets** table | Click row to open detail panel below |
| Detail panel | **Retrieve secret value**, **Edit**, rotation / **Schedule deletion** (optional lab) |

**Steps (seed — `demo-secret`)**

1. Sidebar → **Secrets Manager** → click **`demo-secret`**.
2. **Secret value** section → **Retrieve secret value** → JSON/plaintext in **CodeBlock** → **Hide**.
3. Skim **Versions** (AWSCURRENT) and encryption key display (mock).

**Steps (E2E secret)**

1. Header → **Store a new secret** → dialog **Store a new secret** → name `e2e/secret-…`, value `{"e2e":true}` → **Store**.
2. Toast **`Secret … stored`**; select row → **Retrieve secret value**.
3. Optional: **Edit secret value** → **Save**; or **Schedule deletion** on test secret (not seed).

**Success:** `Secret … stored`; value after **Retrieve secret value**.

**Automated e2e (`7-secretsmanager`):** **Store a new secret** only (no reveal/delete).

**UX:** Is the mock-storage **Notice** visible before you paste real credentials?

---

## 8. EventBridge

**Goal:** Inspect seeded schedule rules, PutEvents on a bus, create rules and custom event buses.

**After seed:** `demo-rule` (schedule `rate(5 minutes)`, **ENABLED**) → Lambda **`demo-fn`**.

**Prerequisite:** Run **Seed demo data** on the Dashboard after a reset.

**Where things live on the page**

| Area | What you do in the workshop |
| --- | --- |
| Page header | **Create rule**, **Send test event**, **Refresh** (global actions — not inside rule details) |
| **Event buses** panel (top) | View `default` (**Built-in**); **Create event bus** |
| **Rules** panel (left) | Click a row to select a rule |
| **Rule details** panel (right) | Target, schedule/pattern, **LAST INVOKED**; optional **Disable** / **Edit** / **Delete** |

The gray notice explains that **LAST INVOKED** comes from Simulith admin peek (not AWS `ListRules`).

**Steps (seed — `demo-rule`)**

1. Sidebar → **EventBridge**.
2. **Rules** → click **`demo-rule`**.
3. **Rule details** — confirm **STATUS** `ENABLED`, **SCHEDULE EXPRESSION** `rate(5 minutes)`, **TARGETS** `Lambda function · demo-fn`.
4. Optional: **Lambda** → **`demo-fn`** → **Monitor** — scheduled invocations may appear between ticks (~5 minutes). **LAST INVOKED** on EventBridge updates after a tick.

**Steps (Send test event — PutEvents)**

`demo-rule` is **Scheduled**, not an event pattern. **PutEvents does not invoke `demo-rule`.** This step checks that the bus accepts events.

1. Page header → **Send test event** (not in Rule details).
2. Dialog defaults are fine (**Source** `my.app`, **Detail type** `OrderCreated`, **Event bus** `default`).
3. **Send event** — no error toast; banner **Last PutEvents:** … may appear under the header.

**Optional lab — pattern rule + PutEvents → Lambda**

1. Header → **Create rule** → name `e2e-pattern-…`.
2. **Rule type** → **Event pattern** — use default JSON (`source` `my.app`, `detail-type` `OrderCreated`) or match your Send test event fields.
3. **Target Lambda function** → **`demo-fn`** → **Create rule**.
4. **Send test event** again with matching Source / Detail type → check **Lambda** **Monitor** or logs for an invocation driven by the pattern rule (not by `demo-rule`).

**Steps (new rule — schedule or pattern)**

1. Header → **Create rule**.
2. **Name** `E2eRule…` (e2e automation uses `E2eWorkshop…` + timestamp).
3. **Event bus** `default`; **Rule type** **Schedule** (`rate(5 minutes)`) or **Event pattern**; **Target Lambda function** `demo-fn` recommended.
4. **Create rule** → toast **`Rule … created`** and new row in **Rules**.

**Steps (event bus — create and delete)**

1. **Event buses** panel → **Create event bus** → name `e2e-bus-…` → **Create**.
2. New row appears (custom buses show a delete control; **`default`** cannot be deleted).
3. Remove any rules on that bus first, then delete the bus → toast **`Event bus … deleted`**.

**Success**

| Check | Expected |
| --- | --- |
| Seed rule | **TARGETS** show `demo-fn`; schedule visible |
| PutEvents | **Send event** succeeds; **Last PutEvents** banner optional |
| New rule | `Rule … created` |
| Event bus | `Event bus … created` / deleted |

**Automated e2e:** section `8-eventbridge` only exercises **Create rule** (name only, dialog defaults). Manual workshop adds seed inspection, PutEvents, and event bus lifecycle.

**UX:** Is **Send test event** in the header obvious vs rule details? Does the UI make clear that schedule rules ignore PutEvents unless you add a matching pattern rule?

---

## 9. CloudWatch

**Goal:** Walk all five Console tabs (logs, metrics, alarms, dashboards, Insights) on the **local** CloudWatch APIs.

**Route:** Sidebar → **CloudWatch** → `/cloudwatch`.

**Prerequisite:** **Seed demo data** after reset. For seed log streams, invoke **`demo-fn`** once on **Lambda → Test** (section 5) or use **View CloudWatch logs** link after invoke.

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | Title + short description only (no global create buttons) |
| Gray **Notice** | Local CW scope; Lambda creates log groups on invoke |
| **Tabs** | **Logs** · **Metrics** · **Alarms** · **Dashboards** · **Insights** — each tab is its own panel stack |
| Deep link | **Lambda** Test tab → **View CloudWatch logs** opens **Logs** with `?logGroup=/aws/lambda/demo-fn` |

Switching tabs unmounts the other panel — selections on **Logs** do not carry over to **Insights** (pick the log group again on **Insights**).

**Suggested order:** Logs (seed + optional E2E group) → Metrics → Alarms → Dashboards → Insights (reuse a group that has events).

---

### 9a. Logs

**After seed (once `demo-fn` has run):** log group **`/aws/lambda/demo-fn`** with at least one stream and events.

**Steps (seed group)**

1. **Logs** tab (default).
2. **Log groups** panel → filter or scroll → click **`/aws/lambda/demo-fn`**.
3. Lower panel → **Log stream** dropdown → pick a stream → event table fills.
4. Optional: **FilterLogEvents** sub-panel → pattern (e.g. `ERROR`) → **Run FilterLogEvents** → toast with count; **Clear filter results** to return to stream view.

**Steps (E2E log group — workshop / nightly parity)**

1. **Log groups** → **Create log group** → name e.g. `/e2e/workshop-cw-…` or `/e2e/cw-manual` → **Create** → toast **`Created log group …`**.
2. With that group selected → **Write log event** → stream name + message → **Write** → toast **`Log event written`**.
3. Cleanup: group panel **Delete log group** (trash) → confirm.

**Success:** Seed events visible; `Created log group …` / `Log event written`; optional `FilterLogEvents returned N event(s)`.

---

### 9b. Metrics

**Panel:** **Metrics** tab → notice (ListMetrics / GetMetricData / PutMetricData).

**Steps**

1. **Put metric data** (panel header).
2. Dialog defaults are fine (**Namespace** `Simulith/Demo`, **Metric name** `Latency`, **Value** `120`) or use `Simulith/ManualTest` as in older notes → **Put**.
3. Toast **`Metric datapoint published`**; metric appears in the **Metric** dropdown.
4. Select it → **GetMetricData** table (last hour) shows **Time / Sum / Average** when datapoints exist.

**Success:** `Metric datapoint published`; selected metric shows datapoints (or empty state “No GetMetricData datapoints in the last hour” if the window is empty).

---

### 9c. Alarms

**Panel:** **Alarms** tab → table + detail when a row is selected.

**Steps**

1. **Create alarm** → dialog **Create metric alarm** → **Alarm name** `e2e-alarm-…` → **Create** (metric fields default to `Simulith/Demo` / `Latency` unless you change them).
2. Toast **`Alarm … created`**; click the alarm row.
3. Detail panel → **Set state** → choose **`ALARM`** (or OK) → **Set state** → **State** badge updates.
4. Optional: **SNS actions** on create or detail → pick seed topic **`demo-alarm`** (section 12) for ALARM/OK actions.

**Success:** `Alarm … created`; manual **Set state** shows **`ALARM`** badge.

---

### 9d. Dashboards

**Panel:** **Dashboards** tab → notice (JSON body stored; **widgets are not rendered**).

**Steps**

1. **Create dashboard** → **Dashboard name** `e2e-dash-…` → body default `{"widgets":[]}` is valid → **Create**.
2. Toast **`Dashboard … created`**; select row → detail shows formatted JSON.
3. Optional: **Edit dashboard** → change JSON → save → **`Dashboard updated`**.

**Success:** `Dashboard … created` (definition only — no live widgets in Console).

---

### 9e. Insights

**Panel:** **Insights** tab → **Logs Insights query** (StartQuery / GetQueryResults subset).

**Prerequisite:** At least one log group with events (seed **`/aws/lambda/demo-fn`** after invoke, or **Write log event** on your `/e2e/…` group from 9a).

**Steps**

1. **Insights** tab → **Log group** selector → pick a group with events.
2. **Time range** (e.g. **Last 24 hours**) and default **Query** are fine.
3. **Run query** → toast **`Query Complete — N row(s)`** (may be **0** on an empty group — still a successful query).
4. Results table appears when rows exist; otherwise empty state “matching records”.

**If Run query fails:** no log groups → create one on **Logs**; timeout/error → check runtime logs.

**Success:** Toast includes **`Query Complete`**; table or empty state after run.

---

**Automated e2e (`9-cloudwatch`):** Creates log group → **Metrics** Put → **Create alarm** (name only) → **Create dashboard** → **Insights** **Run query** (default first log group — usually the E2E group just created). Does not exercise seed `/aws/lambda/demo-fn`, **Set state**, **Write log event**, or **FilterLogEvents**.

**UX (all CW tabs):** Is the tab-per-feature layout clear? After switching tabs, is re-selecting the log group on **Insights** obvious? Does **Metrics** explain the last-hour GetMetricData window?

---

## 10. Cognito

**Goal:** User pools, users/groups/clients, and password auth debugger.

**Route:** `/cognito`.

**After seed:** `demo-pool`, app client **`demo-client`** (password auth enabled for debugger).

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create user pool**, **Refresh** |
| **User pools** table | Click pool row → detail panel with tabs below |
| Pool tabs | **Users · Groups · App clients · Overview · Auth debugger** |

Yellow **Notice:** signup codes go to **SES → Outbox** (link in panel).

**Steps (seed — `demo-pool`)**

1. **Cognito** → click **`demo-pool`**.
2. **Users** tab → **Create user** → username + temporary password → **Create**.
3. **App clients** tab — confirm **`demo-client`** exists (`ALLOW_USER_PASSWORD_AUTH` required for debugger).
4. **Auth debugger** tab → **Sign-in test**:
   - **App client** `demo-client`
   - **Username** / **Password** of the user you created
   - Optional: **Use AdminInitiateAuth** for admin flow
   - **InitiateAuth** or **AdminInitiateAuth** → **AuthenticationResult** JSON (tokens) in code block.
5. **Overview** tab — **Token signing key URL** (JWKS link) for inspection.

**Steps (new pool — workshop / e2e)**

1. Header → **Create user pool** → name `E2ePool…` → **Create** → toast **`User pool … created`**.
2. Add **App client** + **Create user** before debugger works on the new pool.

**Success:** `User pool … created`; debugger shows **AuthenticationResult** (not only a challenge).

**Automated e2e (`10-cognito`):** **Create user pool** only.

**UX:** Does **Auth debugger** explain Hosted UI is not simulated? Is the SES outbox link discoverable?

---

## 11. SES

**Goal:** Identities, templates, local send capture, and outbox.

**Route:** `/ses`.

**After seed:** `demo@simulith.local`, template **`demo-template`**.

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Send test email**, **Refresh** (**Send test email** disabled until a verified identity exists) |
| Top-level tabs | **Identities · Templates · Outbox** (not nested under one identity) |
| Yellow **Notice** | Mail stays local; never delivered to the public internet |

**Steps (seed)**

1. **SES** → tab **Identities** — row **`demo@simulith.local`** (verified).
2. Tab **Templates** — **`demo-template`**; optional preview/edit.
3. Header → **Send test email** → dialog: source identity, To, subject/body or template + JSON data → send → banner **Last send:** …
4. Tab **Outbox** — captured message rows (also Cognito verification mail from section 10).

**Steps (new identity — e2e)**

1. Tab **Identities** → **Create identity** → email `e2e-ses-…@example.com` → **Create**.
2. Toast **`Verified identity … (local)`** (simulated verification).

**Success:** Outbox shows sends; `Verified identity … (local)` for new identity.

**Automated e2e (`11-ses`):** **Create identity** only.

**UX:** Is **Outbox** clearly separate from **Identities**? Is local-only delivery obvious?

---

## 12. SNS

**Goal:** Topics, subscriptions, publish, and delivery peek.

**Route:** `/sns`.

**After seed:** topic **`demo-alarm`** (used by optional CloudWatch alarm SNS actions in section 9c).

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create topic** |
| **Topics** table | Click topic name → detail panel |
| Topic tabs | **Subscriptions · Publish message · Delivery log · Attributes** |

**Steps (seed — `demo-alarm`)**

1. **SNS** → click **`demo-alarm`**.
2. Tab **Attributes** → set **DisplayName** (e.g. `Console test`) → save attributes.
3. Tab **Publish message** → body + optional subject → **Publish** → toast success.
4. Tab **Delivery log** — peek at fan-out / simulated deliveries (SQS/Lambda wired in runtime per panel notice).

**Steps (new topic — e2e)**

1. Header → **Create topic** → name `e2e-sns-…`, type **Standard** or **FIFO** → **Create topic**.
2. Tab **Subscriptions** → **Create subscription** (protocol + endpoint per dialog).
3. **Publish message** → confirm log updates.

**Success:** `Created topic …`; publish visible in **Delivery log**.

**Automated e2e (`12-sns`):** **Create topic** only (Standard default).

**UX:** Is **FIFO** vs **Standard** clear in **Create topic**? Are **Publish message** vs **Delivery log** distinct?

---

## 13. EC2

**Goal:** Launch an instance (Docker **SSH sidecar** when Docker is available), inspect SSH hints, terminate, and exercise EBS volumes.

**Route:** `/ec2`.

**Prerequisite:** **Seed demo data** after reset. For **Launch instances**, **Docker** must be on the Simulith runtime host `PATH` (all-in-one: merge **`docker-compose.all-in-one.sidecar.yml`** so the runtime container mounts the host `docker.sock` and runs as `root`). Pre-pull **`SIMULITH_EC2_SSH_IMAGE`** on that host ([ec2.md](ec2.md#ec2-ssh-sidecar)) so the first launch is not blocked by registry **429** rate limits. Without Docker/socket, launch stays disabled or fails — same constraint as RDS seed. See [docker.md](docker.md#compose-layouts).

**After seed (networking — [seed.md](seed.md)):** **`demo-vpc`**, subnet **`demo-database-subnet`**, security groups **`demo-ec2-sg`** (tcp/22) and **`demo-postgres-sg`** (tcp/5432 only). Re-seed after upgrading to **0.406.0+** if **`demo-ec2-sg`** is missing from the **VPC** panel.

**Where things live on the page**

| Area | What you do in the workshop |
| --- | --- |
| Page header | **Refresh** (reload instances/volumes/network lists) |
| Tabs | **Instances** · **Volumes** · **Key pairs** (browser-local demo keys) |
| **Instances** tab | **Launch instances**, instance table, **Terminate** on selection |
| Launch dialog | Name, AMI, type, optional key pair, **Subnet**, **Security group**, count → **Launch** |
| Yellow **Notice** (launch dialog) | Shown when the selected SG ingress does **not** allow **tcp/22** — sidecar SSH will not start; see [ec2.md](ec2.md#ec2-ssh-sidecar) |

The Console pre-selects **`demo-ec2-sg`** when present and ingress allows SSH; otherwise the first SSH-capable group, or empty (**—**).

**Networking path A — seed (recommended for first pass)**

1. Sidebar → **EC2** → **Instances** tab.
2. **Launch instances** — dialog opens; confirm **Subnet** lists **`demo-database-subnet`** (or another seeded subnet).
3. **Security group** → **`demo-ec2-sg`**. Do **not** use **`demo-postgres-sg`**: ingress is **5432** only; the UI shows *security group ingress does not allow tcp/22 (required for SSH sidecar)* and **RunInstances** fails when Docker tries to start the sidecar.
4. Name `e2e-ec2-…` → leave AMI/type defaults → **Launch**.
5. Toast **`Launched … instance(s)`**; row shows `i-…` in **running** (or **pending** briefly).
6. Select instance → copy the **SSH (local)** command from the detail panel (**Copy** button; tooltip **Copied** after click). Host is usually `127.0.0.1`; user `ec2-user`; password `simulith` (local dev only) — see [ec2.md](ec2.md#ec2-ssh-sidecar).
7. **Terminate** → confirm (or run the **After launch — SSH smoke test** below first).

### After launch — SSH smoke test

Confirm the Docker **SSH sidecar** is reachable from your workstation before you tear the instance down.

**Prerequisites**

| Check | Why |
| --- | --- |
| Instance **running** (or **pending** → **running**) | **SSH (local)** row appears only when `publicIp` and `sshPort` are set |
| **Sidecar compose** on the runtime host | Merge **`docker-compose.all-in-one.sidecar.yml`** so the hub/runtime container can start OpenSSH via the host Docker socket — [docker.md](docker.md#compose-layouts) |
| Security group allows **tcp/22** | e.g. **`demo-ec2-sg`** on seed; otherwise the sidecar does not publish SSH — [ec2.md — EC2 SSH sidecar](ec2.md#ec2-ssh-sidecar) |

**Steps**

1. Sidebar → **EC2** → **Instances** → select the instance you launched (path **A** or **B** above).
2. Detail panel → read **SSH (local)** (`ssh -p <port> ec2-user@<host>`). **`host`** is the instance `publicIp` (local sidecar: **`127.0.0.1`**). **`user`** is always **`ec2-user`**; password **`simulith`** when the client asks (not shown in the UI — [ec2.md](ec2.md#ec2-ssh-sidecar)).
3. Click **Copy** next to the command (button label **Copy**).
4. On the **same machine that runs Simulith** (all-in-one: your laptop; split compose: the host that owns `docker.sock`), open a terminal and paste the command.

**Windows (OpenSSH client — PowerShell or Command Prompt)**

Replace `<PORT>` with the port from the Console row (not a fixed number):

```powershell
ssh -p <PORT> ec2-user@127.0.0.1
```

First connect may prompt to trust the host key — answer **yes**. At **password:** enter **`simulith`**.

**macOS / Linux** — same command shape as the Console **SSH (local)** row; password **`simulith`** when prompted.

**Expected outcome**

| Check | Expected |
| --- | --- |
| SSH session | Shell as **`ec2-user`** inside the OpenSSH sidecar container |
| Quick command | `hostname` or `pwd` returns without error |
| Wrong SG / no Docker | No **SSH (local)** row, or connection refused / timeout — fix compose + **`demo-ec2-sg`**, re-launch |

**Cleanup — Terminate**

1. **EC2** → **Instances** → select the instance → **Terminate** → confirm.
2. Toast / panel copy: Terminate stops the **SSH sidecar container** and removes instance metadata.
3. Optional: tab **Volumes** → detach/delete lab volumes (see **Steps (EBS — Volumes tab)** below).

**Networking path B — fresh VPC/subnet (optional lab)**

Use when you want to avoid seed subnets or practice **section 14** before EC2:

1. Complete **section 14** **Steps (create VPC + subnet)** (or **Create network** wizard).
2. Return to **EC2** → **Launch instances** → pick your new subnet.
3. **Security group** → **`demo-ec2-sg`** still works if it shares **`demo-vpc`**; for a **new** VPC, pick **—** (no SG / empty ingress — allowed) or create a group with tcp/22 in **VPC** first.

**Steps (EBS — Volumes tab)**

1. Tab **Volumes** → **Create volume** → size/AZ → **Create**.
2. With a **running** instance (from launch above): **Attach** → pick instance/device → **Detach** when done.
3. **Delete** empty volume per UI.

**Success**

| Check | Expected |
| --- | --- |
| Launch (Docker + **`demo-ec2-sg`**) | `Launched …`; instance id; SSH hint |
| Wrong SG (**`demo-postgres-sg`**) | Warning notice; launch error if submitted |
| Volume lab | Volume row; attach/detach without fatal error |

**Automated e2e (`13-ec2`):** Section **`13-ec2`** runs **before** **`14-vpc`** in `workshop-sections.ts` and calls **`createVpcAndSubnet`** (Create VPC + Create subnet) so launch always has network context — **not** the manual doc order (section 14 before section 13). Manual workshop: use seed path **A** or do section 14 first for path **B**. E2e does not explicitly select **`demo-ec2-sg`** (relies on default subnet + Console SG defaulting). Isolated EC2 coverage: `panel-depth-batch2` spec.

**UX:** Is **Launch instances** disabled with a clear reason when Docker is missing? Is the **tcp/22** warning visible before **Launch**? Session Manager is **not** in Console — CLI only ([ec2.md](ec2.md)).

---

## 14. VPC

**Goal:** Inspect seeded VPC networking metadata and create VPC/subnet (and optional security groups) for EC2/RDS labs.

**Route:** `/vpc`.

**After seed ([seed.md](seed.md)):** **`demo-vpc`** (`10.0.0.0/16`), **`demo-database-subnet`**, **`demo-postgres-sg`** (5432), **`demo-ec2-sg`** (22). No Internet gateway/NAT wizard parity — metadata + rules only; full edge networking → [vpc.md](vpc.md) / Terraform.

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create VPC**, **Create subnet**, **Create network** (wizard), **Refresh** |
| Tables | VPCs, subnets, security groups (select row for ingress/egress detail) |

**Steps (seed — inspect)**

1. Sidebar → **VPC**.
2. **VPCs** — row tag **`demo-vpc`**, CIDR `10.0.0.0/16`.
3. **Subnets** — **`demo-database-subnet`**, same VPC.
4. **Security groups** — open **`demo-postgres-sg`** → ingress **5432**; open **`demo-ec2-sg`** → ingress **22** (used by **section 13** launch).

**Steps (create VPC + subnet — workshop / e2e-style)**

1. **Create VPC** → **Name tag** `e2e-vpc-…` → **Create** → toast **`VPC vpc-… created`**.
2. **Create subnet** → parent VPC (new or **`demo-vpc`**) → **Name tag** `e2e-sub-…` → **Create** → **`Subnet created`**.
3. Optional: **Create security group** → add ingress **tcp 22** if you will launch EC2 in this VPC without **`demo-ec2-sg`**.

**Steps (Create network wizard — optional)**

1. **Create network** → name + optional subnet CIDR → **Create** → **`Network created …`** (VPC + subnet in one step).

**Success:** Seed names visible; create toasts as above; new subnet appears in EC2 **Launch** subnet dropdown after **Refresh** on EC2.

**Automated e2e (`14-vpc`):** **Create VPC** only (name fill) — runs **after** **`13-ec2`**, so e2e creates VPC twice (once inside section 13 chain, once in section 14). Manual order: section 14 first when using path **B** in section 13.

**UX:** Is **Create network** vs **Create VPC** distinguishable? Are seed SG names (**`demo-ec2-sg`** / **`demo-postgres-sg`**) easy to tell apart?

---

## 15. RDS

**Goal:** Inspect seeded Postgres sidecar and optionally **Create database** lab instance; skim DB Proxies tab.

**Route:** `/rds`.

**Requires:** **Docker** on the Simulith runtime host for seed **`demo-db`** and for **Create database**. Without Docker, seed skips RDS with a warning ([seed.md](seed.md)) — other seed data still loads.

**After seed (when Docker available):** instance **`demo-db`** — Postgres 15, DB name **`demoapp`**, master user **`demoapp`** / password **`local-dev-password`** (fixture in seeds/default.json).

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create database**, **Refresh** |
| Tabs | **DB instances** · **DB Proxies** |
| Instance detail | Status, engine, **Endpoint** host/port on `127.0.0.1` (mapped port) |

**Steps (seed — `demo-db`)**

1. Sidebar → **RDS** → tab **DB instances**.
2. Click **`demo-db`** — confirm **available** (or **creating** briefly right after seed).
3. Note **Endpoint** (`127.0.0.1:…`) — connect with any Postgres client against the mapped port ([rds.md](rds.md)).
4. Understand **`demo-db`** was created in the seed fixture using VPC **`demo-vpc`** / **`demo-postgres-sg`** (not via Console UI).

**Steps (create — E2E lab)**

1. **Create database** → **DB instance identifier** `e2edb…` (or `e2ews…` style) → **Master password** (strong) → **Create**.
2. Wait up to ~1 min — toast **`Database … created`**; new row in table.
3. Tab **DB Proxies** — list seed **`demo-rds-proxy-role`** context; create a test proxy only if you are extending IAM/RDS labs (optional).

**Success**

| Check | Expected |
| --- | --- |
| Seed + Docker | **`demo-db`** listed with endpoint |
| Seed without Docker | No **`demo-db`**; Dashboard seed warning in runtime logs |
| Create lab | **`Database … created`** |

**Automated e2e (`15-rds`):** **Create database** only (identifier + password) — does not assert **`demo-db`** seed row.

**UX:** If **`demo-db`** is missing, is it obvious Docker was required at seed time? Does **Create database** explain Docker when launch fails?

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

**Goal:** Create a minimal stack from the Console, inspect events/resources/template, then delete.

**Route:** `/cloudformation`.

**After seed:** **No stacks** — seed does not apply CloudFormation fixtures ([seed.md](seed.md)). You always start empty until **Create stack** (or CLI / Serverless deploy elsewhere — [cloudformation.md](cloudformation.md)).

**Page layout**

| Area | What you do |
| --- | --- |
| Page header | **Create stack**, **Refresh** |
| Stack selector | Pick stack → detail panels |
| Detail | Overview, **Events**, **Resources**, **Template** (JSON view) |

**Steps (Create stack — required for first visit)**

1. Sidebar → **CloudFormation**.
2. Confirm stack list empty (or ignore unrelated stacks from earlier sessions).
3. **Create stack** → dialog **Create stack**:
   - **Stack name** `E2eStack…`
   - **Template (JSON)** — minimal valid body (same as Playwright workshop):

     ```json
     {"Resources":{"E2eWait":{"Type":"AWS::CloudFormation::WaitConditionHandle"}}}
     ```

   - **Parameters (JSON)** `{}`
4. **Create stack** → toast **`Stack … created`**; status progresses to **CREATE_COMPLETE** (local sync lifecycle).
5. Select stack → **Events** tab — creation events; **Resources** — `E2eWait` handle; **Template** — JSON matches input.
6. **Delete stack** on the test stack → confirm → removed from list.

**Success**

| Check | Expected |
| --- | --- |
| Create | `Stack … created` |
| Events | Terminal **CREATE_COMPLETE** |
| Delete | Stack disappears from selector |

**Automated e2e (`21-cloudformation`):** **Create stack** with the same minimal template (stack name only differs). Does not delete the stack in the same section.

**UX:** Is the JSON editor usable on small templates? Are **ValidateTemplate** / parse errors readable before submit? No designer wizard — JSON only (console-parity-overview.md).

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
