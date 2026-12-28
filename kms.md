# KMS (Key Management Service)

Simulith implements a **minimal CMK slice** for Secrets Manager Terraform integration.

## Protocol

- **Endpoint:** same as runtime (`http://127.0.0.1:4566` by default)
- **Content-Type:** `application/x-amz-json-1.1`
- **X-Amz-Target:** `TrentService.<Operation>`
- **SigV4 signing name:** `kms`

## What you can do

| Operation | Notes |
| --- | --- |
| `CreateKey` | Symmetric CMK (`SYMMETRIC_DEFAULT`, `ENCRYPT_DECRYPT`) |
| `DescribeKey` | By key ID, ARN, or `alias/...` |
| `GetKeyPolicy` | Default no-op policy for Terraform read-after-create |
| `GetKeyRotationStatus` | Returns stored `KeyRotationEnabled` (default false) |
| `EnableKeyRotation` / `DisableKeyRotation` | Persist rotation metadata only — no AWS-identical key-material rotation |
| `ListResourceTags` | Returns stored tags (`TagKey` / `TagValue`) — Terraform `aws_kms_key` tags |
| `TagResource` / `UntagResource` | CMK tag merge/remove |
| `CreateAlias` | `alias/<name>` → target key |
| `UpdateAlias` | Repoint alias to another CMK (Terraform drift) |
| `ListAliases` | Optional filter by `KeyId` |
| `Encrypt` | Base64 plaintext in → `CiphertextBlob` (mock envelope) |
| `Decrypt` | Base64 ciphertext in → base64 plaintext |
| `DeleteAlias` | Remove alias before key deletion |
| `ScheduleKeyDeletion` | Delete CMK after aliases removed |

## What Simulith does not do

These AWS operations are **not available** locally. Use real AWS if you need them.

| Operation | Notes |
| --- | --- |
| `CreateGrant` / `ListGrants` / `RevokeGrant` | No grants |
| `ReplicateKey` / multi-Region keys | Single local store |
| Asymmetric / HMAC keys | Symmetric `ENCRYPT_DECRYPT` only |
| CloudHSM / custom key store | Not implemented |
| AWS-identical key-material rotation | `EnableKeyRotation` is a stored flag |
| Interoperable ciphertext with real AWS KMS | Local envelope only |

## Behaviour notes

- **No CloudHSM / multi-Region / grants / AWS-identical key rotation** — `EnableKeyRotation` is a stored flag so Terraform `enable_key_rotation` applies; ciphertext and key material do not rotate.
- **Encrypt/Decrypt** use a Simulith-local envelope (`simulith-kms:v1:<keyId>:...`); suitable for local dev and Terraform apply, not AWS-identical ciphertext.
- **Secrets Manager** accepts `KmsKeyId` on `CreateSecret` when the key exists; `DescribeSecret` returns `KmsKeyId`.

## Terraform

Green path: [`examples/terraform/kms/cmk-min/`](examples/terraform/kms/cmk-min/) — `terraform apply` and `terraform destroy` with `-parallelism=1`. `enable_key_rotation = true`.

## Backlog

## Seed

Default fixture includes CMK alias **`alias/demo-key`**. See [seed.md](seed.md).

## Console

Panel **`/kms`**: list aliases, describe key, create CMK + optional alias, encrypt/decrypt round-trip. See [console.md](console.md).

## Verify

```bash
simulith verify kms --skip-aws          # Simulith-only smoke (3 scenarios)
simulith verify kms                     # AWS parity (CreateKey/DescribeKey metadata)
simulith verify kms --filter cmk-alias  # subset by scenario name prefix
```

Scenarios: `cmk-alias-lifecycle` (CreateKey, DescribeKey by alias, CreateAlias, ListAliases), `encrypt-decrypt-roundtrip` (Encrypt/Decrypt round-trip per side; ciphertext is not cross-compared).
