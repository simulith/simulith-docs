# EC2 instance-min — Simulith

Minimum **`aws_instance`** green path: VPC, subnet, security group, and one instance. On Simulith, **`RunInstances` starts an SSH Docker sidecar** when Docker is on PATH (see [ebs.md — EC2 SSH sidecar](../../../../ebs.md#ec2-ssh-sidecar)).

Start Simulith locally, then:

```bash
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform apply -var-file=terraform.tfvars -parallelism=1 -auto-approve
terraform destroy -var-file=terraform.tfvars -parallelism=1 -auto-approve
```

Use a real AMI id when targeting AWS; Simulith accepts any `ami-*` string and persists instance metadata only.

**Green path:** apply then destroy with **`-parallelism=1`** — no `simulith reset` required.

**Session Manager CLI:** after apply, use `terraform output -raw instance_id` with [`../../../aws-cli/ec2-ssm/`](../../../aws-cli/ec2-ssm/) (`aws ssm start-session` + Session Manager plugin).
