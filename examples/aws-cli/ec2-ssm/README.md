# AWS CLI — EC2 Session Manager (`start-session`) on Simulith

Demonstrates **`aws ssm start-session`** against a Simulith **EC2 SSH sidecar** (Docker on the Simulith host), using the same control plane and **`ssmmessages`** bridge as production AWS Session Manager — within [documented limits](../../../ssm.md#session-manager-ec2-bridge).

**Source pattern:** [Starting a session (AWS CLI)](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-sessions-start.html) · [Install the Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html).

## Prerequisites

- Simulith running with **Docker on PATH** ([quickstart](../../../quickstart.md) — sidecar required)
- [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) on your machine (`session-manager-plugin` in `PATH`)
- Bash (Git Bash on Windows)

## Environment

```bash
export AWS_ACCESS_KEY_ID=test
export AWS_SECRET_ACCESS_KEY=test
export AWS_DEFAULT_REGION=us-east-1
# Native / :4566
export AWS_ENDPOINT=http://127.0.0.1:4566
# Docker all-in-one
# export AWS_ENDPOINT=http://127.0.0.1:9080/runtime
```

Run from this directory:

```bash
cd runtime/examples/aws-cli/ec2-ssm
```

## Flow

| Step | Script | Purpose |
| --- | --- | --- |
| 1 | (Terraform) | Green path instance — see below |
| 2 | [`02-wait-ssm-online.sh`](02-wait-ssm-online.sh) | `DescribeInstanceInformation` until **Online** |
| 3 | [`03-start-session.sh`](03-start-session.sh) | Interactive shell via Session Manager plugin |

### Step 1 — instance id (Terraform green path)

From [`../../terraform/ec2/instance-min/`](../../terraform/ec2/instance-min/):

```bash
cd ../../terraform/ec2/instance-min
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform apply -var-file=terraform.tfvars -parallelism=1 -auto-approve
export INSTANCE_ID="$(terraform output -raw instance_id)"
cd ../../../aws-cli/ec2-ssm
```

Simulith starts an SSH sidecar when `RunInstances` completes (see [ebs.md — EC2 SSH sidecar](../../../ebs.md#ec2-ssh-sidecar)). Default SSH user/password: `ec2-user` / `simulith` (override with `SIMULITH_EC2_SSH_*` on the Simulith host).

### Step 2–3

```bash
export INSTANCE_ID=i-0123456789abcdef0   # from terraform output
./02-wait-ssm-online.sh
./03-start-session.sh
```

In the interactive session, run `whoami` or `exit` to leave. Type **Ctrl+D** or `exit` to end the session.

### Cleanup

```bash
export INSTANCE_ID=...   # same id
./99-terminate-instance.sh
# Then destroy Terraform from instance-min if you applied there.
```

## Limits (Simulith)

- No port forwarding, SSM documents, session resume, or KMS session encryption
- Plugin + dual WebSocket data channel required (not the JSON-only handshake smoke)
- See [ssm.md — Session Manager](../../../ssm.md#session-manager-ec2-bridge) and verify scenarios `ec2-ssm-*` in [`simulith verify ec2`](../../../compatibility.md)
