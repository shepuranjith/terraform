# Core Terraform settings and provider version constraints
terraform {
  # Allows any patch release >= 1.16.0 and < 1.17.0
  required_version = "~> 1.16.0"

  # Declares external providers required to provision and manage infrastructure
  required_providers {
    # Official Amazon Web Services provider for cloud resources (EC2, S3, IAM, etc.)
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73.0" # Allows patch updates within 6.73.x
    }

    # Utility provider for generating random IDs, strings, passwords, and pets
    random = {
      source  = "hashicorp/random"
      version = "~> 3.4.3" # Allows patch updates within 3.4.x
    }

    # Community provider for managing Docker containers, images, and networks
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0.2" # Allows patch updates within 3.0.x
    }
  }
}

# Configures how Terraform authenticates and interacts with AWS
provider "aws" {
  access_key = "xyz"          # AWS access key ID (avoid hardcoding secrets in version control)
  secret_key = "xyz"          # AWS secret access key (prefer environment variables or IAM roles)
  region     = "ap-south-1" # Default AWS region (Asia Pacific - Mumbai)
}

# Provisions a single-tier VPC for learning with a public subnet
resource "aws_vpc" "one_T_VPC" {
  cidr_block           = "10.0.0.0/16" # Allocates 65,536 private IPv4 addresses (10.0.0.0 - 10.0.255.255)
  instance_tenancy     = "default"     # Runs EC2 instances on shared hardware
  enable_dns_hostnames = true          # Assigns public DNS hostnames to instances with public IPs
  enable_dns_support   = true          # Enables AWS-provided DNS resolution within the VPC

  # Metadata tags for identifying the resource in the AWS Console
  tags = {
    Name = "one Tire vpc only public subnet i will create for learning"
  }
}

# Creates an Internet Gateway and attaches it directly to the VPC for internet access
resource "aws_internet_gateway" "one_T_IGW" {
  vpc_id = aws_vpc.one_T_VPC.id # References and attaches to your VPC above

  # Metadata tags for identifying the Internet Gateway in the AWS Console
  tags = {
    Name = "one-tier-igw"
  }
}

# Creates a public subnet inside the VPC (Terraform resource names cannot contain spaces)
resource "aws_subnet" "public_subnet_for_one_tier" {
  vpc_id                  = aws_vpc.one_T_VPC.id # Places this subnet inside your VPC
  cidr_block              = "10.0.1.0/24"        # Allocates 256 IPv4 addresses (251 usable by AWS)
  map_public_ip_on_launch = true                 # Automatically assigns a public IPv4 address to new EC2 instances
  availability_zone       = "ap-south-1a"        # Pins the subnet to a specific Mumbai Availability Zone

  # Metadata tags for identifying the Subnet in the AWS Console
  tags = {
    Name = "public under vpc"
  }
}

# Creates a public route table that directs external internet traffic to the Internet Gateway
resource "aws_route_table" "one_tire_rt" {
  vpc_id = aws_vpc.one_T_VPC.id # Links this route table to your VPC

  # Nested block (no '=' sign): sends all external traffic (0.0.0.0/0) to the Internet Gateway
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.one_T_IGW.id
  }

  # Metadata tags belong at the top level of the resource, outside the route block
  tags = {
    Name = "one-tier-public-rt"
  }
}

# Connects the public subnet to the custom route table above
resource "aws_route_table_association" "one_tire_rta" {
  subnet_id      = aws_subnet.public_subnet_for_one_tier.id # Target public subnet
  route_table_id = aws_route_table.one_tire_rt.id             # Route table containing the IGW route
}

# Creates a firewall security group inside the VPC for public-facing instances
resource "aws_security_group" "one_tire_sg" {
  name        = "one-tier-public-sg"                        # Security group name in AWS
  description = "Allow SSH, HTTP, and HTTPS inbound traffic" # Human-readable description required by AWS
  vpc_id      = aws_vpc.one_T_VPC.id                          # Associates the security group with your VPC

  # Allows inbound SSH (port 22) so you can connect to an EC2 instance
  ingress {
    description = "SSH from internet (restrict to your IP in production)"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allows inbound HTTP (port 80) for unencrypted web traffic
  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allows inbound HTTPS (port 443) for encrypted web traffic
  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allows all outbound traffic (updates, package downloads, API calls)
  egress {
    description = "Allow all outbound IPv4 traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1" # "-1" means all protocols
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Metadata tags for identifying the Security Group in the AWS Console
  tags = {
    Name = "one-tier-public-sg"
  }
}

# Dynamically looks up the latest official Amazon Linux 2023 AMI in ap-south-1
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"] # Official AWS account ID alias

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"] # Matches standard 64-bit x86 Amazon Linux 2023 AMIs
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Launches a t2.micro EC2 instance inside your public subnet in ap-south-1
resource "aws_instance" "one_tire_ec2" {
  ami                         = data.aws_ami.amazon_linux_2023.id        # Uses the latest AMI ID found above
  instance_type               = "t2.micro"                               # Free-tier eligible general-purpose instance
  subnet_id                   = aws_subnet.public_subnet_for_one_tier.id # Places the instance in your public subnet
  vpc_security_group_ids      = [aws_security_group.one_tire_sg.id]      # Attaches your firewall security group
  associate_public_ip_address = true                                     # Ensures a public IPv4 address is assigned
  user_data_replace_on_change = true                                     # Recreates the instance if user_data is modified
  # key_name                  = "your-existing-aws-key-pair-name"        # Uncomment and set to SSH into the instance

  # Bootstrap script executed once on first boot to install Apache and render instance metadata
  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install httpd -y
    systemctl enable httpd
    systemctl start httpd

    # Fetch IMDSv2 Token and Instance Metadata dynamically using full 169.254.169.254 endpoints
    TOKEN=$(curl -s -X PUT "http://169.254.169" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    PUBLIC_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169)
    PRIVATE_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169)
    INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169)
    AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169)

    # Create a colorful HTML status page
    cat <<HTML > /var/www/html/index.html
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Terraform AWS Deployment</title>
      <style>
        body {
          margin: 0;
          font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
          background: linear-gradient(135deg, #0f2027, #203a43, #2c5364);
          color: #ffffff;
          display: flex;
          justify-content: center;
          align-items: center;
          height: 100vh;
        }
        .card {
          background: rgba(255, 255, 255, 0.1);
          backdrop-filter: blur(10px);
          border-radius: 16px;
          padding: 40px;
          max-width: 550px;
          width: 90%;
          box-shadow: 0 8px 32px rgba(0, 0, 0, 0.35);
          border: 1px solid rgba(255, 255, 255, 0.18);
          text-align: center;
        }
        h1 {
          margin-top: 0;
          font-size: 26px;
          background: linear-gradient(90deg, #00f2fe, #4facfe);
          -webkit-background-clip: text;
          -webkit-text-fill-color: transparent;
        }
        .badge {
          display: inline-block;
          background: #00c853;
          color: #fff;
          padding: 5px 14px;
          border-radius: 20px;
          font-size: 13px;
          font-weight: bold;
          margin-bottom: 20px;
        }
        .info-grid {
          text-align: left;
          background: rgba(0, 0, 0, 0.25);
          padding: 20px;
          border-radius: 10px;
          line-height: 1.9;
          font-size: 15px;
        }
        .label {
          color: #4facfe;
          font-weight: bold;
        }
      </style>
    </head>
    <body>
      <div class="card">
        <div class="badge">● LIVE ON AWS</div>
        <h1>Welcome, Ranjith Shepur!</h1>
        <p>AWS Infrastructure provisioned automatically with <strong>Terraform</strong></p>
        <div class="info-grid">
          <div><span class="label">Region & AZ:</span> $AZ</div>
          <div><span class="label">Public IP:</span> $PUBLIC_IP</div>
          <div><span class="label">Private IP:</span> $PRIVATE_IP</div>
          <div><span class="label">Instance ID:</span> $INSTANCE_ID</div>
        </div>
      </div>
    </body>
    </html>
HTML
  EOF

  # Metadata tags for identifying the EC2 instance in the AWS Console
  tags = {
    Name = "myec2vm"
  }
}

