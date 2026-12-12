# EC2, ALB, and RDS Terraform Examples

[![CI](https://github.com/hf-monteiro/aws-tf-ec2-simple/actions/workflows/ci.yml/badge.svg)](https://github.com/hf-monteiro/aws-tf-ec2-simple/actions/workflows/ci.yml)

Terragrunt lab for a Windows application on AWS: a primary and a failover EC2 instance, an internal Application Load Balancer, and a PostgreSQL RDS master with a read replica. Each component is a separate Terragrunt stack with its own state. The target design is in [`diagram/project01.png`](diagram/project01.png); the stacks build its pieces but do not wire all of them together (see [What is not wired up](#what-is-not-wired-up)).

## Architecture

```mermaid
flowchart TD
    subgraph VPC["VPC"]
        ALB["Internal ALB\nHTTP 80 listener\n→ HTTPS 443 target group"]

        subgraph EC2S["EC2 (Windows)"]
            EC2C["aws-ec2-central\nprimary instance\n+ 50 GB data volume"]
            EC2F["aws-ec2-failover\nsame stack, second copy\n+ 50 GB data volume"]
        end

        RDSM["aws-rds-master\nPostgreSQL, Multi-AZ\n(write)"]
        RDSR["aws-rds-replica\nread replica"]
    end

    CLIENTS["Clients in cidr_blocks"] -- "80 / 443" --> ALB
    ALB -. "no targets attached" .-> EC2C & EC2F
    RDSM -- "async replication" --> RDSR
    EC2C & EC2F -- "user_data downloads\npackages/" --> S3["Existing S3 bucket\nexample-app-files"]
```

## What each stack creates

| Stack | Resources |
|-------|-----------|
| `aws-alb/` | Internal ALB with a security group allowing 80 and 443 from `cidr_blocks`, an HTTPS target group with cookie stickiness, and an HTTP listener that forwards to it. |
| `aws-ec2-central/` | Windows EC2 instance with an existing instance profile (`ec2_role`) and security groups, plus a 50 GB EBS data volume. A second instance is attached to a separately created network interface. |
| `aws-ec2-failover/` | The same resources as `aws-ec2-central/`, with its own variables. |
| `aws-rds-master/` | DB subnet group, security group (PostgreSQL 5432 plus the application's ports), and a Multi-AZ PostgreSQL instance with 1-day backups, which a replica requires. |
| `aws-rds-replica/` | Security group and a read replica of the master. Terragrunt passes it the master's instance ID through a `dependency` block, with mock outputs so `plan` works before the master exists. |

On first boot, each EC2 instance's `user_data.tpl` formats the data volume, copies `packages/` from the `example-app-files` S3 bucket to `C:\Users\Administrator\`, turns off Windows Firewall, and configures WinRM with Ansible's remoting script. `aws-ec2-central/run_scritp.yml` is an example Ansible playbook that runs a PowerShell script on the instance over WinRM.

## What is not wired up

- No target group attachment: the ALB does not route to either EC2 instance.
- The ALB has no HTTPS listener or HTTP-to-HTTPS redirect, and `module "alb"` (the vendored `terraform-aws-alb`) is called with only `vpc_id`, separately from the `aws_alb` resource the stack configures.
- Nothing switches traffic from central to failover; they are two independent copies of the same stack.
- `assume_role_policy.json` and `policy_s3_bucket.json` in the EC2 stacks are not referenced; the instance profile and the S3 bucket must already exist.
- The RDS master has `storage_encrypted = false`, `password` defaults to `null` and must be set before `apply`, and the engine default is PostgreSQL 11.15, which RDS no longer supports for new instances. Set `engine_version` before applying.

## Repository Structure

```
├── aws-alb/             # Internal ALB, target group, listener
├── aws-ec2-central/     # Primary Windows EC2 instance + data volume
├── aws-ec2-failover/    # Second copy of the EC2 stack
├── aws-rds-master/      # PostgreSQL master + subnet group
├── aws-rds-replica/     # Read replica (depends on aws-rds-master)
├── diagram/             # Target architecture diagram
├── modules/
│   ├── alb/                 # Vendored terraform-aws-alb module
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
| `aws-alb/` | `vpc_id`, `alb_vpc_id` (despite the name, the list of subnet IDs for the ALB), `cidr_blocks` |
| `aws-ec2-central/`, `aws-ec2-failover/` | `image_id`, `subnet_id`, `availability_zone`, `key_name`, `ec2_role` (instance profile name), `ec2_security_group_id` (list), `instance_type`, `name`, `region` |
| `aws-rds-master/` | `vpc_id`, `subnet_ids`, `cidr_blocks`, `engine_version`, `instance_class`, `db_name`, `username`, `password`, `name`, `region` |
| `aws-rds-replica/` | `vpc_id`, `cidr_blocks`, `engine_version` (match the master), `instance_class`, `name`, `region` |

## Usage

From the repository root, Terragrunt runs every stack in dependency order (the replica after the master):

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
