# EC2 compute, Auto Scaling, and EBS — Simulith

**Honest entry** for the **EC2-related matrix areas**: compute instances (EC2 Query API), **Auto Scaling** groups (separate Query API on the same port), and **EBS volume metadata** (also EC2 Query API). This is **one guide** for evaluators; the [compatibility matrix](compatibility-matrix.md) still lists **twenty-four** service areas — we do **not** add a twenty-fifth “service” here.

| Topic | Dedicated guide |
| --- | --- |
| VPC, subnets, security groups, routes, endpoints | [vpc.md](vpc.md) — networking **metadata** on the EC2 endpoint |
| Parameter Store | [ssm.md](ssm.md) — Put/Get parameters |
| Session Manager → EC2 shell | [ssm.md — Session Manager (EC2 bridge)](ssm.md#session-manager-ec2-bridge) — control plane only; needs the SSH sidecar below |
| EBS volumes (attach metadata, no disks) | [ebs.md](ebs.md) — volume CRUD deep dive |

**Protocol:** AWS Query (`Action=…`, SigV4 service `ec2` for compute/EBS; Auto Scaling uses service `autoscaling` on the same listener). **Not a hypervisor** — no real VMs, no AWS Nitro, no placement groups.

---

## Mental model

```text
Terraform / CLI / SDK
        │
        ▼
┌───────────────────────────────────────┐
│  :4566  EC2 Query  +  autoscaling API │
│  SQLite metadata + optional Docker    │
│  SSH sidecar when RunInstances runs   │
└───────────────────────────────────────┘
```

- **Tier 2 (metadata):** most VPC + instance IDs persist for IaC refresh.
- **Tier 3 (sidecar):** **RunInstances** can start a **Docker OpenSSH** container on the Simulith host when Docker is on `PATH` (mount `/var/run/docker.sock` in the hub image for Console-in-Docker).
- **Tier 2 (EBS):** volumes and attachments are **metadata only** — see [ebs.md](ebs.md).

Depth map for all shipped areas: [service-depth-tiers.md](service-depth-tiers.md).

## What you can do

Auto Scaling (this guide’s matrix area). EC2 instance APIs are listed under **VPC** in the matrix but documented below; EBS volumes in [ebs.md](ebs.md).

| Operation | Notes |
| --- | --- |
| CreateAutoScalingGroup / UpdateAutoScalingGroup / DeleteAutoScalingGroup | Launch template required; scales via EC2 sidecar |
| DescribeAutoScalingGroups | |
| SetDesiredCapacity | Synchronous reconcile with sidecar |
| DescribeAutoScalingInstances | |
| DescribeScalingActivities | Stub empty list |

## EC2 compute (Query API)

| Operation | Status | Notes |
| --- | --- | --- |
| DescribeAvailabilityZones | **Available** | Static zones per region |
| DescribeInstances | **Available** | Includes sidecar instances when running |
| RunInstances / TerminateInstances | **Available** | Sidecar when Docker available; otherwise metadata lifecycle |
| ImportKeyPair / DescribeKeyPairs / DeleteKeyPair | **Available** | Keys injected into SSH sidecar; verify **`ec2-keypair-lifecycle`** |
| DescribeImages | **Available** | Catalog + synthetic `ami-*`; filter subset; verify **`ec2-describe-images`** |
| CreateLaunchTemplate / DescribeLaunchTemplates / DeleteLaunchTemplate | **Available** | For ASG + Terraform `aws_launch_template`; verify **`ec2-launch-template-lifecycle`** |

Full operation × verify table: [compatibility matrix](compatibility-matrix.md) (compute APIs are listed under **VPC (EC2 networking)**; Auto Scaling and **EBS** have their own sections — still **24** matrix areas total).

### EC2 SSH sidecar

**RunInstances** starts a real **OpenSSH container** on the Simulith host (same pattern as RDS Postgres).

| SSH | Default |
| --- | --- |
| Host | `127.0.0.1` (`publicIp` / tag `simulith:ssh-port` on DescribeInstances) |
| Port | Published host port (tag `simulith:ssh-port`) |
| User | `ec2-user` (`SIMULITH_EC2_SSH_USER`) |
| Password | `simulith` (`SIMULITH_EC2_SSH_PASSWORD`) — **local dev only** |
| Image | Default `lscr.io/linuxserver/openssh-server:latest` (`SIMULITH_EC2_SSH_IMAGE`). Per-AMI: `SIMULITH_EC2_AMI_MAP` JSON |

```bash
aws ec2 import-key-pair --endpoint-url "$AWS_ENDPOINT" \
  --key-name my-key --public-key-material fileb://~/.ssh/id_ed25519.pub

aws ec2 run-instances --endpoint-url "$AWS_ENDPOINT" \
  --image-id ami-local --instance-type t3.micro \
  --key-name my-key --user-data "$(echo -n 'touch /tmp/boot-marker' | base64)"

ssh -p "$PORT" ec2-user@127.0.0.1
```

**UserData** runs in the container via `sh -c` after boot. Security groups: if ingress is defined, at least one rule must allow **TCP 22** (or all traffic) for local SSH on `127.0.0.1`.

**Registry rate limits:** The first **RunInstances** on a host runs `docker run`, which pulls **`SIMULITH_EC2_SSH_IMAGE`** when the image is not already local (default `lscr.io/linuxserver/openssh-server:latest`). Anonymous registry pulls can return **429 Too Many Requests**; Simulith reports that as a sidecar start failure (same pattern as RDS Postgres image pulls). **Pre-pull on the Simulith runtime host** — the environment where the `docker` CLI runs (bare metal, VM, or DinD):

```bash
docker pull "${SIMULITH_EC2_SSH_IMAGE:-lscr.io/linuxserver/openssh-server:latest}"
```

Set **`SIMULITH_EC2_SSH_IMAGE`** to a pinned tag or private mirror when you cannot rely on anonymous `:latest` pulls. Per-AMI overrides still use **`SIMULITH_EC2_AMI_MAP`** for the container reference.

`simulith verify ec2` scenarios **`instance-ssh-sidecar`**, **`ec2-ssm-*`**, and **`autoscaling-launch-template-group`** require Docker on the **Simulith host** (skipped when the sidecar cannot start).

---

## Auto Scaling (EC2 capacity)

Separate **Auto Scaling** API on `:4566` (matrix area **Auto Scaling (EC2 capacity)** — not a duplicate of VPC).

| Operation | Notes |
| --- | --- |
| CreateAutoScalingGroup / UpdateAutoScalingGroup / DeleteAutoScalingGroup | Launch template **required**; scales via EC2 sidecar |
| DescribeAutoScalingGroups / SetDesiredCapacity | Synchronous desired-capacity reconciliation |
| DescribeAutoScalingInstances | Instance membership metadata |
| DescribeScalingActivities | **Stub** — empty activity list (API shape only) |

**Prerequisites:** VPC/subnet/SG from [vpc.md](vpc.md), launch template, Docker for instance launch.

Terraform: [`examples/terraform/ec2/asg-min/`](examples/terraform/ec2/asg-min/).

Verify: `simulith verify ec2 --filter autoscaling-launch-template-group --skip-aws`

---

## EBS (summary)

Volume create/describe/attach/detach/delete on the **EC2** endpoint — **no block devices or I/O**. Details, limits, and Console tabs: **[ebs.md](ebs.md)**.

---

## What Simulith does not do

| Topic | Notes |
| --- | --- |
| Real EC2 / bare metal | No hypervisor, no dedicated hosts, no Spot/Fleet beyond stubs |
| Real EBS | No snapshots, no gp3 IOPS, no multi-attach data plane — [ebs.md](ebs.md) |
| Full Session Manager | No port forwarding, SSM documents, or KMS session encryption — [ssm.md#session-manager-ec2-bridge](ssm.md#session-manager-ec2-bridge) |
| Packet networking | NAT/PrivateLink/NACL enforcement — [vpc.md](vpc.md) |

---

## Console

**EC2** panel — instances (when sidecar runs), **EBS volumes**, attach/detach when metadata allows. **VPC** panel — networking only ([console.md](console.md)).

Workshop walkthrough: [console-workshop.md — section 13, After launch — SSH smoke test](console-workshop.md#after-launch--ssh-smoke-test) (read **SSH (local)** from the instance detail panel, then Terminate).

---

## Verify

```bash
simulith verify ec2 --skip-aws          # Simulith-only (11 scenarios when Docker available)
```

Scenarios include availability zones, instance lifecycle, SSH sidecar, SSM session control/data-channel/plugin streaming, Auto Scaling + launch template group, and EBS attach lifecycle. Scenario list: [compatibility matrix — verify index](compatibility-matrix.md#verify-scenario-index).

---

## Related

- [compatibility-matrix.md](compatibility-matrix.md) — authoritative operation list (24 areas)
- [vpc.md](vpc.md) — VPC/subnet/SG/routes/endpoints
- [ssm.md](ssm.md) — Parameter Store + Session Manager bridge
- [ebs.md](ebs.md) — EBS volume metadata
- [terraform-integration.md](terraform-integration.md) — provider endpoints
