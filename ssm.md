# SSM Parameter Store — Simulith runtime

Local **AWS Systems Manager Parameter Store** emulation for the supported subset (Put/Get/Delete single parameter, bulk read by names and path). A **Session Manager control-plane bridge** for EC2 SSH sidecars is documented in [Session Manager (EC2 bridge)](#session-manager-ec2-bridge).

## Protocol

SSM uses **AWS JSON 1.1** (`application/x-amz-json-1.1` + `X-Amz-Target: AmazonSSM.<Operation>`). Simulith multiplexes `POST /` with DynamoDB (JSON 1.0) and SQS (Query) on the same listener.

## What you can do

| Operation | Status | Notes |
| --- | --- | --- |
| PutParameter | **Available** | Create or overwrite; SQLite persistence |
| GetParameter | **Available** | Returns `Parameter` with ARN, version, last modified |
| DeleteParameter | **Available** | Removes one parameter by name |
| DeleteParameters | **Available** | Up to 10 names; missing/invalid → `InvalidParameters` |
| GetParameters | **Available** | Up to 10 names; `Parameters` sorted A–Z; missing → `InvalidParameters` |
| GetParametersByPath | **Available** | Path prefix filter; `Recursive` default **false** (one level); pagination |
| DescribeParameters | **Available** | `ParameterFilters`: Name Equals/BeginsWith, Type Equals; for Terraform refresh |
| AddTagsToResource | **Available** | `ResourceType=Parameter`; merge tags by key |
| RemoveTagsFromResource | **Available** | `ResourceType=Parameter` |
| ListTagsForResource | **Available** | Parameter `TagList` sorted by key |

## What Simulith does not do

These AWS operations are **not available** locally. Use real AWS if you need them.

| Operation | Notes |
| --- | --- |
| `GetParameterHistory` | No version history API |
| `LabelParameterVersion` / `UnlabelParameterVersion` | No labels |
| Full `ParameterFilters` on `DescribeParameters` | **Name** Equals / BeginsWith and **Type** Equals; Path / Label / KeyId deferred |
| Parameter policies (`PutParameter` policies) | Not implemented |
| Advanced / Intelligent-Tiering | Standard tier only |
| Real KMS encryption for SecureString | Local mock only |

## Parameter tier

- **Standard tier only** — persisted in SQLite; returned on **PutParameter**, **GetParameter**, **DescribeParameters**
- **PutParameter** accepts optional `Tier=Standard` (default when omitted)
- **Standard value limit** — 4096 bytes (plaintext before SecureString encryption)
- **Advanced tier** — rejected with validation error (deferred; see deviations)
- **Parameter policies** (`Policies` on Put) — rejected (deferred with Advanced tier)

## Parameter tags

- **PutParameter** — optional `Tags` merged on create; on overwrite, omitted `Tags` preserves existing tags
- **AddTagsToResource** — `ResourceType=Parameter`, `ResourceId` = parameter name; merges/overwrites keys
- **RemoveTagsFromResource** — removes listed tag keys
- **ListTagsForResource** — returns `TagList` (empty array when none)
- Terraform `tags = { ... }` on `aws_ssm_parameter` uses these APIs — see [`examples/terraform/ssm/`](examples/terraform/ssm/)

## SecureString

- **PutParameter** with `Type=SecureString` stores a **mock-encrypted** value in SQLite (prefix `simulith-secure:v1:` + base64). **Not real KMS** — local dev only.
- **GetParameter** / **GetParameters** / **GetParametersByPath**: without `WithDecryption`, SecureString values return the stored ciphertext; with `WithDecryption=true`, return decrypted plaintext (same as AWS semantics).
- **`KeyId`** on Put is accepted and ignored (no KMS key management).
- Terraform `aws_ssm_parameter` with `type = "SecureString"` works on the green path — see [`examples/terraform/ssm/`](examples/terraform/ssm/).

## PutParameter

Copy-paste CLI: **[aws-cli-examples.md — SSM](aws-cli-examples.md#ssm-parameter-store)**. Runnable scripts: [`examples/aws-cli/ssm/`](examples/aws-cli/ssm/). SDK smoke: [`examples/go/`](examples/go/), [`examples/nodejs/`](examples/nodejs/), [`examples/python/`](examples/python/) (`--ssm`) — [sdk-examples.md](sdk-examples.md).

Required on create: `Name` (must start with `/`; leading/trailing spaces are trimmed), `Value`, `Type` (`String`, `StringList`, or `SecureString`).

`Overwrite` defaults to `false`. If the parameter exists and `Overwrite` is false, Simulith returns **ParameterAlreadyExists**.

On overwrite, `Type` may be omitted to keep the existing type.

Optional `Tier` — `Standard` only (default). `Advanced` returns a validation error. Standard parameters reject non-empty `Policies`.

Standard-tier `Value` must not exceed **4096 bytes**.

## GetParameter

Request: `Name` (full parameter path). Leading/trailing spaces on the name are trimmed before lookup (same as PutParameter).

`WithDecryption` controls SecureString responses (see SecureString section). For `String` / `StringList`, decryption is a no-op.

Response includes `Parameter` with `Name`, `Type`, `Value`, `Version`, `LastModifiedDate` (Unix seconds), and `ARN` (local account `000000000000` by default).

## DeleteParameter

Request: `Name` (full parameter path). Same name validation as Put/Get.

Response: empty JSON object `{}` with HTTP 200 when the parameter existed and was removed.

If the name does not exist, Simulith returns **ParameterNotFound** (same shape as GetParameter).

AWS documents a 30-second wait before re-creating a parameter with the same name after delete; Simulith does not enforce that cooldown locally.

## DeleteParameters

Request: `Names` (required, 1–10 full parameter paths). Each name is trimmed.

Response: HTTP 200 with `DeletedParameters` (names removed) and `InvalidParameters` (invalid format or not found). Unlike **DeleteParameter**, a missing name is listed in `InvalidParameters`, not a fault on the whole request.

Empty `Names` or more than 10 names → **ValidationException**.

## GetParameters

Request: `Names` (required, 1–10 full parameter paths). Each name is trimmed; invalid or missing names appear in `InvalidParameters` (not an error).

Response: `Parameters` sorted alphabetically by name; `InvalidParameters` is always present (empty array when none).

`WithDecryption` controls SecureString responses (see SecureString section).

## GetParametersByPath

Request: `Path` (required, leading `/`; trailing `/` on the path is trimmed). Optional:

- `Recursive` — default **false**: only parameters one segment below the path (e.g. `/app/demo/api-url` under `/app/demo`, not `/app/demo/nested/x`). **true**: all descendants under the prefix.
- `MaxResults` — 1–10 per page (default 10 when omitted or out of range).
- `NextToken` — opaque offset token from a previous page; invalid token → **InvalidNextToken**.

Response: `Parameters` for the current page (sorted by name). `NextToken` when more results exist.

`WithDecryption` controls SecureString responses (see SecureString section).

`ParameterFilters` beyond Name Equals/BeginsWith and Type Equals are not supported.

## Persistence

Parameters are stored in SQLite (`ssm_parameters`). See [persistence.md](persistence.md).

`simulith reset` clears SSM rows with DynamoDB and SQS.

Optional snapshot v1 `"ssm"` block is supported.

## Deviations from AWS

| Area | Simulith |
| --- | --- |
| SecureString | Mock local encryption at rest; `WithDecryption` returns plaintext; no AWS KMS |
| Parameter history | Latest version only in API |
| Tags | Accepted on Put (merged); **AddTagsToResource** / **RemoveTagsFromResource** / **ListTagsForResource** for parameters |
| Tier / policies | **Standard tier** persisted; **4096-byte** value limit; **Advanced tier** and **parameter policies** rejected (explicit defer in docs) |
| Post-delete name reuse delay | Not enforced (AWS: ~30s) |
| DescribeParameters / ParameterFilters | **supported subset** — Name Equals/BeginsWith, **Type** Equals; Path/Label/KeyId deferred |
| DeleteParameters (batch) | **Available** — up to 10 names per call |
| GetParametersByPath at scale | Full-table name scan in memory (local store) |
| NextToken format | Simulith offset token (not AWS-compatible) |

---

## Session Manager (EC2 bridge)

**** — control plane only for **running** EC2 instances with an active Docker SSH sidecar (see [ec2.md — EC2 SSH sidecar](ec2.md#ec2-ssh-sidecar)).

| Operation | Status | Notes |
| --- | --- | --- |
| DescribeInstanceInformation | **Available** | `PingStatus=Online`, `ResourceType=EC2Instance` |
| GetConnectionStatus | **Available** | `connected` when sidecar is up |
| StartSession | **Available** | `Target` = instance id; returns `SessionId`, `TokenValue`, `StreamUrl` |
| TerminateSession | **Available** | Ends in-memory session |
| DescribeSessions | **Available** | Active sessions only (not persisted); verify **`ec2-ssm-session-control`** |

`StreamUrl` points at `ws://127.0.0.1:<SIMULITH_PORT>/v1/ssm/data-channel/<session-id>?stream=(input|output)`. Simulith accepts the WebSocket upgrade and completes the **OpenDataChannel** JSON handshake when `TokenValue` matches `StartSession`.

**Session Manager plugin (`ssmmessages`)**: when **both** `stream=input` and `stream=output` WebSockets are open for the session, Simulith runs a minimal **Standard_Stream** handshake and bridges keystrokes/output to the EC2 **SSH sidecar** (same credentials as [ec2.md — EC2 SSH sidecar](ec2.md#ec2-ssh-sidecar)). Requires **Docker** sidecar + **session-manager-plugin** / `aws ssm start-session`. **Not supported:** KMS session encryption, port forwarding, SSM documents, resume session.

Verify: `simulith verify ec2 --filter ec2-ssm-session-control` (skips when Docker sidecar cannot start). Dual-stream **`ssmmessages`** handshake smoke: **`ec2-ssm-plugin-streaming`**. **CLI walkthrough:** [`examples/aws-cli/ec2-ssm/`](examples/aws-cli/ec2-ssm/).

---

## Console

Panel **SSM** (`/ssm`) — browse parameters by path, **PutParameter** / edit / delete for **String**, **StringList** (comma-separated value), and **SecureString**, plus **DeleteParameters** (batch, up to 10 names). See [console.md](console.md).

## Related

- [compatibility-matrix.md](compatibility-matrix.md) — public operation × verify coverage matrix
- [compatibility.md](compatibility.md) — `simulith verify ssm` parity checks
- [aws-cli-examples.md](aws-cli-examples.md)
- [persistence.md](persistence.md)
