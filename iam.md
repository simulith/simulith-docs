# IAM — Simulith

Local Amazon IAM emulation via the **IAM Query API** for RDS Proxy roles.

## Overview

- **SigV4 service name:** `iam`
- **Protocol:** AWS Query (`Action=…`, `application/x-www-form-urlencoded`, XML responses)
- **API version:** `2010-05-08`
- **Persistence:** SQLite (`iam_*` tables)

Compatible with Terraform `aws_iam_role`, `aws_iam_policy`, `aws_iam_role_policy_attachment`, and `aws_iam_role_policy` when using provider endpoint override.

## What you can do

| Operation | Notes |
| --- | --- |
| CreateRole / GetRole / UpdateRole / DeleteRole | Trust policy stored verbatim; **CreateRole/GetRole/UpdateRole** responses return **URL-encoded** `AssumeRolePolicyDocument` (AWS parity). `MaxSessionDuration` persisted (default 3600). `ListInstanceProfilesForRole` returns empty. `DeleteRole` requires no managed attachments and no inline policies |
| CreatePolicy / GetPolicy / DeletePolicy | Managed policy JSON document; **Description** persisted and returned on **GetPolicy**. `GetPolicyVersion` / `ListPolicyVersions` return default `v1` |
| AttachRolePolicy / DetachRolePolicy | Role ↔ policy ARN |
| ListAttachedRolePolicies | For Terraform refresh |
| ListRoles | PathPrefix, MaxItems, Marker pagination |
| PutRolePolicy / GetRolePolicy / DeleteRolePolicy | Inline role policies. `GetRolePolicy` returns a URL-encoded `PolicyDocument`. `ListRolePolicies` lists stored names |
| TagRole / ListRoleTags / UntagRole | Role tags in `iam_role_tags`. Terraform `tags` on `aws_iam_role` |
| TagPolicy / ListPolicyTags / UntagPolicy | Policy tags in `iam_policy_tags`. Terraform `tags` on `aws_iam_policy` |

## What Simulith does not do

These AWS operations are **not available** locally. Use real AWS if you need them.

| Operation | Notes |
| --- | --- |
| `CreateUser` / `CreateAccessKey` / `CreateGroup` | Roles and policies only |
| `AssumeRole` (STS) | No STS session simulation |
| AWS managed policy catalog (`arn:aws:iam::aws:policy/…`) | Customer-managed policies only |
| `CreateInstanceProfile` / instance profiles | Not implemented |
| Runtime policy enforcement | Documents stored; not evaluated on each API call |

## Terraform

Green-path example (RDS Proxy IAM subset): [`examples/terraform/iam/proxy-roles-min/`](examples/terraform/iam/proxy-roles-min/).

Lambda execution role + inline policy: [`examples/terraform/iam/lambda-roles-min/`](examples/terraform/iam/lambda-roles-min/).

```hcl
provider "aws" {
  endpoints { iam = "http://127.0.0.1:4566" }
  skip_credentials_validation = true
}
```

## Limits

- No policy enforcement against Secrets Manager/KMS at runtime (metadata only)
- No IAM users, groups, or STS AssumeRole simulation
- No AWS managed policy catalog (`arn:aws:iam::aws:policy/…`)
- Console lists roles via **ListRoles**; metadata only

## Seed

Default fixture includes role **`demo-rds-proxy-role`** + policy **`demo-rds-proxy-policy`**. See [seed.md](seed.md).

## Console

Panel **`/iam`**: load role by name, inspect trust policy and attached managed policies, create RDS Proxy role bundle. See [console.md](console.md).

## Verify

```bash
simulith verify iam --skip-aws          # Simulith-only smoke (7 scenarios)
simulith verify iam                     # AWS parity (roles, policies, ListRoles)
simulith verify iam --filter rds-proxy  # subset by scenario name prefix
```

Scenarios: `rds-proxy-role-lifecycle`, `managed-policy-get`, `role-inline-policy`, `list-roles-after-create`, `policy-tags-lifecycle`, `role-tags-lifecycle`.

## Follow-on surfaces

Verify, Console (**shipped**), product messaging (**shipped**), seed (**shipped**), simulith-docs sync (**shipped**).
