# AWS Two-Tier Architecture with Terraform (Multi-Environment)

This repository contains Infrastructure as Code (IaC) using **Terraform** to deploy a secure, scalable **Two-Tier Web Application Architecture** on AWS (`ap-south-1` / Mumbai). It supports isolated **Dev**, **Testing**, **Staging**, and **Production** environments using Terraform Workspaces and `.tfvars` files.

---

## Architecture Diagram

![AWS Two-Tier Architecture](./images/aws-architecture.png)

---

## Architecture Overview

Each environment provisions an isolated VPC with the following components:

* **Networking:**
  * Custom VPC with DNS support enabled
  * **2 Public Subnets** across separate Availability Zones (`ap-south-1a`, `ap-south-1b`) for high availability and ALB support
  * **1 Private Subnet** (`ap-south-1a`) for backend/database isolation
  * **Internet Gateway (IGW)** for public subnet internet traffic
  * **NAT Gateway + Elastic IP** allowing the private database instance to download updates/packages without exposing it to inbound internet traffic
* **Security:**
  * **ALB Security Group:** Allows inbound HTTP (`80`) and HTTPS (`443`) from the internet
  * **Web Security Group:** Allows inbound SSH (`22`), HTTP (`80`), and HTTPS (`443`)
  * **Private Database Security Group:** Allows inbound PostgreSQL (`5432`) and SSH (`22`) **exclusively** from the Web Security Group
* **Compute & Database:**
  * **Public Web Server (EC2):** Ubuntu 24.04 LTS running Nginx and `postgresql-client`
  * **Private Database Server (EC2):** Ubuntu 24.04 LTS running PostgreSQL 16 configured to accept connections from within the VPC CIDR
* **Load Balancing & DNS:**
  * **Application Load Balancer (ALB):** Distributes incoming HTTP traffic to the web tier with health checks
  * **Route 53 (Optional):** Alias `A` record mapping `<env>.yourdomain.com` to the ALB

---

## Project Structure

```text
8_DAY_TWO_Tier_project/
├── main.tf                  # Core AWS infrastructure resources
├── variables.tf             # Input variable declarations
├── outputs.tf               # Environment outputs (ALB DNS, IPs)
├── README.md                # Project documentation
├── images/
│   └── aws-architecture.png # AWS architecture diagram
└── envs/
    ├── dev.tfvars           # Development configuration (10.1.0.0/16, t2.micro)
    ├── testing.tfvars       # Testing configuration (10.2.0.0/16, t2.micro)
    ├── staging.tfvars       # Staging configuration (10.3.0.0/16, t3.small)
    └── prod.tfvars          # Production configuration (10.4.0.0/16, t3.medium)
```

---

## Environment Specifications

| Environment | VPC CIDR | Public Subnets | Private Subnet | Instance Type |
| :--- | :--- | :--- | :--- | :--- |
| **dev** | `10.1.0.0/16` | `10.1.1.0/24`, `10.1.2.0/24` | `10.1.3.0/24` | `t2.micro` |
| **testing** | `10.2.0.0/16` | `10.2.1.0/24`, `10.2.2.0/24` | `10.2.3.0/24` | `t2.micro` |
| **staging** | `10.3.0.0/16` | `10.3.1.0/24`, `10.3.2.0/24` | `10.3.3.0/24` | `t3.small` |
| **prod** | `10.4.0.0/16` | `10.4.1.0/24`, `10.4.2.0/24` | `10.4.3.0/24` | `t3.medium` |

---

## Prerequisites

1. **Terraform** (`>= 1.5.0`) installed on your machine
2. **AWS CLI** installed and configured with valid IAM credentials:
   ```bash
   aws configure
   ```
3. *(Optional)* An active **Route 53 Hosted Zone** if you uncomment Section 8 in `main.tf`.

---

## Deployment Guide

### 1. Initialize Terraform
Run this once inside the project directory to download the AWS provider:
```bash
terraform init
```

### 2. Deploy an Environment
Create a Terraform workspace for the target environment and apply its corresponding `.tfvars` file:

* **Development:**
  ```bash
  terraform workspace new dev
  terraform apply -var-file="envs/dev.tfvars"
  ```
* **Testing:**
  ```bash
  terraform workspace new testing
  terraform apply -var-file="envs/testing.tfvars"
  ```
* **Staging:**
  ```bash
  terraform workspace new staging
  terraform apply -var-file="envs/staging.tfvars"
  ```
* **Production:**
  ```bash
  terraform workspace new prod
  terraform apply -var-file="envs/prod.tfvars"
  ```

### 3. Verify Deployment
Once `terraform apply` completes:
1. Copy the `alb_dns_name` from the terminal output.
2. Open `http://<alb_dns_name>` in your browser to verify the Nginx welcome page (`Two-Tier Web Server - Environment: <env>`).
3. *(Optional)* SSH into the web server and test database connectivity:
   ```bash
   psql -h <db_server_private_ip> -U postgres
   ```

---

## Cleanup / Destroy Resources

To avoid ongoing AWS hourly charges (especially for **NAT Gateways**, **Application Load Balancers**, and non-Free Tier EC2 instances), select the workspace and destroy it when finished:

```bash
terraform workspace select dev
terraform destroy -var-file="envs/dev.tfvars"
```
*(Repeat for `testing`, `staging`, and `prod` if deployed.)*

---

## Security Best Practices
* **Do not commit secrets:** Add `*.tfvars` and `*.tfstate*` to your `.gitignore` file so database passwords and infrastructure state files are never pushed to GitHub.
* **Restrict SSH:** In production, update `web-sg` SSH ingress (`port 22`) from `0.0.0.0/0` to your specific public IP (`<YOUR_IP>/32`).
