# terraform-aws-one-tier-vpc-ec2

A single-tier AWS infrastructure project built step by step with **Terraform** in the **Asia Pacific (Mumbai) — `ap-south-1`** region. It provisions a custom VPC, public networking components, a security group, and an Amazon Linux 2023 `t2.micro` EC2 web server bootstrapped with Apache (`httpd`) and dynamic IMDSv2 instance metadata.

---

## Architecture Overview

```text
Internet
   │
   ▼
┌──────────────────────────────────────────────────────────┐
│  AWS VPC: one_T_VPC (10.0.0.0/16)                        │
│                                                          │
│  ┌──────────────────────┐                                │
│  │ Internet Gateway     │ (one_T_IGW)                    │
│  └──────────┬───────────┘                                │
│             │                                            │
│  ┌──────────▼───────────┐                                │
│  │ Public Route Table   │ (0.0.0.0/0 -> one_T_IGW)       │
│  └──────────┬───────────┘                                │
│             │                                            │
│  ┌──────────▼─────────────────────────────────────────┐  │
│  │ Public Subnet: 10.0.1.0/24 (ap-south-1a)           │  │
│  │                                                    │  │
│  │  ┌──────────────────────────────────────────────┐  │  │
│  │  │ Security Group (one_tire_sg)                 │  │  │
│  │  │ Inbound: SSH (22), HTTP (80), HTTPS (443)    │  │  │
│  │  │ Outbound: All Traffic                        │  │  │
│  │  │                                              │  │  │
│  │  │  ┌────────────────────────────────────────┐  │  │  │
│  │  │  │ EC2 Instance: myec2vm (t2.micro)       │  │  │  │
│  │  │  │ OS: Amazon Linux 2023                  │  │  │  │
│  │  │  │ Web Server: Apache (httpd) + IMDSv2 UI │  │  │  │
│  │  │  └────────────────────────────────────────┘  │  │  │
│  │  └──────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
```

---

## Resources Provisioned

| Resource Type | Terraform Name | Purpose / Configuration |
| :--- | :--- | :--- |
| `aws_vpc` | `one_T_VPC` | Custom VPC with `10.0.0.0/16` CIDR and DNS hostnames/support enabled |
| `aws_internet_gateway` | `one_T_IGW` | Enables bidirectional internet access for the VPC |
| `aws_subnet` | `public_subnet_for_one_tier` | Public subnet (`10.0.1.0/24`) in `ap-south-1a` with auto-assigned public IPs |
| `aws_route_table` | `one_tire_rt` | Routes all outbound external traffic (`0.0.0.0/0`) to `one_T_IGW` |
| `aws_route_table_association` | `one_tire_rta` | Associates the public subnet with `one_tire_rt` |
| `aws_security_group` | `one_tire_sg` | Firewall allowing inbound ports `22`, `80`, and `443` and all outbound traffic |
| `data.aws_ami` | `amazon_linux_2023` | Dynamically fetches the latest official Amazon Linux 2023 x86_64 AMI |
| `aws_instance` | `one_tire_ec2` | Free-tier `t2.micro` EC2 instance running Apache (`httpd`) via `user_data` |

---

## Prerequisites

* [Terraform](https://hashicorp.com "terraform install") `~> 1.16.0`
* An AWS account with permissions to manage VPC, EC2, and Security Group resources
* AWS credentials configured locally via environment variables or the AWS CLI

---

## Security Best Practice Before Pushing to Git

> **Important:** Never commit hardcoded `access_key` or `secret_key` values to Git.

Remove `access_key` and `secret_key` from the `provider "aws"` block in `main.tf` and export them in your terminal instead:

```bash
export AWS_ACCESS_KEY_ID="your-access-key-id"
export AWS_SECRET_ACCESS_KEY="your-secret-access-key"
export AWS_DEFAULT_REGION="ap-south-1"
```

Also add a `.gitignore` file to prevent committing Terraform state files and local provider plugins:

```gitignore
.terraform/
*.tfstate
*.tfstate.*
*.tfvars
.terraform.lock.hcl
```

---

## Quick Start

1. **Clone the repository**
   ```bash
   git clone https://github.com<your-username>/terraform-aws-one-tier-vpc-ec2.git
   cd terraform-aws-one-tier-vpc-ec2
   ```

2. **Initialize Terraform**
   ```bash
   terraform init
   ```

3. **Validate and preview the execution plan**
   ```bash
   terraform validate
   terraform plan
   ```

4. **Deploy the infrastructure**
   ```bash
   terraform apply -auto-approve
   ```

5. **Access the live web page**
   Wait ~60 seconds after `terraform apply` completes for the `user_data` script to install Apache, then open the `web_server_url` printed in your terminal (`http://<ec2_public_ip>`).

---

## Outputs

| Output Name | Description |
| :--- | :--- |
| `ec2_public_ip` | Public IPv4 address assigned to the EC2 instance |
| `ec2_private_ip` | Private IPv4 address inside `10.0.1.0/24` |
| `web_server_url` | Direct `http://` link to the Apache status dashboard |

---

## Cleanup

To avoid ongoing AWS charges after testing, destroy all provisioned resources:

```bash
terraform destroy -auto-approve
```

---

## Author

**Ranjith Shepur**
