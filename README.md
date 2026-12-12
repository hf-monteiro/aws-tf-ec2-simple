# EC2, ALB, and RDS Terraform Examples

> **This repository is archived.** The lab now lives in [`aws-tf-ec2-labs/ec2-alb-rds`](https://github.com/hf-monteiro/aws-tf-ec2-labs/tree/main/ec2-alb-rds), together with the other EC2 labs and one shared set of modules.

[![CI](https://github.com/hf-monteiro/aws-tf-ec2-simple/actions/workflows/ci.yml/badge.svg)](https://github.com/hf-monteiro/aws-tf-ec2-simple/actions/workflows/ci.yml)

Terragrunt lab for a Windows application on AWS: a primary and a failover EC2 instance, an internal Application Load Balancer, and a PostgreSQL RDS master with a read replica. Each component is a separate Terragrunt stack with its own state. The target design is in [`diagram/project01.png`](diagram/project01.png); see [Limitations](#limitations) for the parts the code leaves out.

## Architecture

```mermaid
flowchart TD
    subgraph VPC["VPC"]
        ALB["Internal ALB\nHTTP 80 (→ 443 with a certificate)\nHTTPS 443 target group"]

        subgraph EC2S["EC2 (Windows)"]
            EC2C["aws-ec2-central\nprimary instance\n+ 50 GB data volume"]
            EC2F["aws-ec2-failover\nsame stack, second copy\n+ 50 GB data volume"]
        end

        RDSM["aws-rds-master\nPostgreSQL 16, Multi-AZ\nencrypted (write)"]
        RDSR["aws-rds-replica\nread replica"]
    end

    CLIENTS["Clients in cidr_blocks"] -- "80 / 443" --> ALB
    ALB -- "target group" --> EC2C & EC2F
    RDSM -- "async replication" --> RDSR
    EC2C & EC2F -- "user_data downloads\npackages/" --> S3["Existing S3 bucket\nexample-app-files"]
```

## What each stack creates

| Stack | Resources |
|-------|-----------|
| `aws-alb/` | Internal ALB with a security group allowing 80 and 443 from `cidr_blocks`, and an HTTPS target group with cookie stickiness and a health check. Terragrunt passes the central and failover instance IDs from their stacks, and both are registered in the target group. With `certificate_arn` set, an HTTPS listener forwards to the targets and HTTP redirects to it; without one, HTTP forwards directly. |
| `aws-ec2-central/` | Windows EC2 instance with an existing instance profile (`ec2_role`) and security groups, plus a 50 GB EBS data volume. A second instance is attached to a separately created network interface. |
| `aws-ec2-failover/` | The same resources as `aws-ec2-central/`, with its own variables. |
| `aws-rds-master/` | DB subnet group, security group (PostgreSQL 5432 plus the application's ports), and an encrypted Multi-AZ PostgreSQL 16 instance with 1-day backups, which a replica requires. |
| `aws-rds-replica/` | Security group and a read replica of the master. Terragrunt passes it the master's instance ID through a `dependency` block, with mock outputs so `plan` works before the master exists. |

On first boot, each EC2 instance's `user_data.tpl` formats the data volume, copies `packages/` from the `example-app-files` S3 bucket to `C:\Users\Administrator\`, turns off Windows Firewall, and configures WinRM with Ansible's remoting script. `aws-ec2-central/run_scritp.yml` is an example Ansible playbook that runs a PowerShell script on the instance over WinRM.

## Limitations

- Both instances receive traffic: the ALB balances across them with sticky sessions. Nothing makes `aws-ec2-failover` a standby that only takes over when central fails.
- `assume_role_policy.json` and `policy_s3_bucket.json` in the EC2 stacks are not referenced; the instance profile and the S3 bucket must already exist.
- `password` in `aws-rds-master` defaults to `null` and must be set before `apply`.
- `modules/alb` (the vendored `terraform-aws-alb` module) is kept for reference but not used; `aws-alb/` builds the load balancer from plain resources.

## Repository Structure

```
├── aws-alb/             # Internal ALB, target group, listeners (depends on the EC2 stacks)
├── aws-ec2-central/     # Primary Windows EC2 instance + data volume
├── aws-ec2-failover/    # Second copy of the EC2 stack
├── aws-rds-master/      # PostgreSQL master + subnet group
├── aws-rds-replica/     # Read replica (depends on aws-rds-master)
├── diagram/             # Target architecture diagram
├── modules/
│   ├── alb/                 # Vendored terraform-aws-alb module (not used)
│   ├── db_instance/         # RDS instance module
│   ├── db_option_group/     # RDS option group module
│   ├── db_parameter_group/  # RDS parameter group module
│   ├── db_subnet_group/     # RDS subnet group module
│   ├── ec2_instance/        # EC2 instance module
│   └── sg_security_group/   # Security group module
└── terragrunt.hcl       # Root config: S3 remote state keyed by stack path
```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) 1.5 or later and [Terragrunt](https://terragrunt.gruntwork.io/docs/getting-started/install/)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) configured
- Existing VPC with subnets in at least two AZs (the RDS subnet group and ALB need them)
- An S3 bucket for Terraform state (`example-tfstate-s3` in the root `terragrunt.hcl`) and one for application files (`example-app-files` in `user_data.tpl`)
- An existing IAM instance profile, security group and key pair for the EC2 instances
- A Windows Server AMI

## Variables to Update

Every stack has placeholder defaults in its `variables.tf`.

| Stack | Variables |
|-------|-----------|
| `aws-alb/` | `vpc_id`, `subnet_ids`, `cidr_blocks`, `certificate_arn` (optional), `health_check_path` |
| `aws-ec2-central/`, `aws-ec2-failover/` | `image_id`, `subnet_id`, `availability_zone`, `key_name`, `ec2_role` (instance profile name), `ec2_security_group_id` (list), `instance_type`, `name`, `region` |
| `aws-rds-master/` | `vpc_id`, `subnet_ids`, `cidr_blocks`, `engine_version` (default `16.4`), `instance_class`, `db_name`, `username`, `password`, `name`, `region` |
| `aws-rds-replica/` | `vpc_id`, `cidr_blocks`, `engine_version` (match the master), `instance_class`, `name`, `region` |

## Usage

From the repository root, Terragrunt runs every stack in dependency order (the replica after the master, the ALB after both EC2 stacks):

```shell
terragrunt run-all plan
terragrunt run-all apply
```

To work on one stack, run `terragrunt plan` or `terragrunt apply` inside its folder.

To tear down:
```shell
terragrunt run-all destroy
```

## License

Released under the [MIT License](LICENSE). The modules in `modules/` (`alb`, `db_instance`, `db_option_group`, `db_parameter_group`, `db_subnet_group`, `ec2_instance`, `sg_security_group`) are adapted from [terraform-aws-modules](https://github.com/terraform-aws-modules) and remain under the Apache License 2.0; see the `LICENSE` file in each module folder.
