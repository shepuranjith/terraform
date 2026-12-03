terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

provider "aws" {
  region = "ap-south-1"
}

# --- 1. VPC & Internet Gateway ---
resource "aws_vpc" "two_tire_project" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.env}-two-tier-vpc"
    env  = var.env
  }
}

resource "aws_internet_gateway" "two_tire_IGW" {
  vpc_id = aws_vpc.two_tire_project.id
  tags = {
    Name = "${var.env}-two-tier-igw"
    env  = var.env
  }
}

# --- 2. Subnets ---
resource "aws_subnet" "two_tire_public_subnet" {
  vpc_id                  = aws_vpc.two_tire_project.id
  cidr_block              = var.public_subnet_1_cidr
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = true
  tags = {
    Name = "${var.env}-public-subnet-1"
    env  = var.env
  }
}

resource "aws_subnet" "two_tire_public_subnet_2" {
  vpc_id                  = aws_vpc.two_tire_project.id
  cidr_block              = var.public_subnet_2_cidr
  availability_zone       = "ap-south-1b"
  map_public_ip_on_launch = true
  tags = {
    Name = "${var.env}-public-subnet-2"
    env  = var.env
  }
}

resource "aws_subnet" "two_tire_private_subnet" {
  vpc_id                  = aws_vpc.two_tire_project.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = false
  tags = {
    Name = "${var.env}-private-subnet"
    env  = var.env
  }
}

# --- 3. NAT Gateway ---
resource "aws_eip" "nat_eip" {
  domain = "vpc"
  tags = {
    Name = "${var.env}-nat-eip"
    env  = var.env
  }
}

resource "aws_nat_gateway" "two_tier_nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.two_tire_public_subnet.id
  depends_on    = [aws_internet_gateway.two_tire_IGW]

  tags = {
    Name = "${var.env}-nat-gw"
    env  = var.env
  }
}

# --- 4. Route Tables & Associations ---
resource "aws_route_table" "public_route_table" {
  vpc_id = aws_vpc.two_tire_project.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.two_tire_IGW.id
  }

  tags = {
    Name = "${var.env}-public-rt"
    env  = var.env
  }
}

resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.two_tire_project.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.two_tier_nat.id
  }

  tags = {
    Name = "${var.env}-private-rt"
    env  = var.env
  }
}

resource "aws_route_table_association" "public_route_table_1" {
  subnet_id      = aws_subnet.two_tire_public_subnet.id
  route_table_id = aws_route_table.public_route_table.id
}

resource "aws_route_table_association" "public_route_table_2" {
  subnet_id      = aws_subnet.two_tire_public_subnet_2.id
  route_table_id = aws_route_table.public_route_table.id
}

resource "aws_route_table_association" "private_route_table" {
  subnet_id      = aws_subnet.two_tire_private_subnet.id
  route_table_id = aws_route_table.private_route_table.id
}

# --- 5. Security Groups ---
resource "aws_security_group" "alb_sg" {
  name        = "${var.env}-two-tier-alb-sg"
  description = "Allow HTTP and HTTPS to ALB"
  vpc_id      = aws_vpc.two_tire_project.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.env}-alb-sg"
    env  = var.env
  }
}

resource "aws_security_group" "web-sg" {
  name        = "${var.env}-two-tier-web-sg"
  vpc_id      = aws_vpc.two_tire_project.id
  description = "Allow SSH, HTTP, and HTTPS for web sg"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.env}-web-sg"
    env  = var.env
  }
}

resource "aws_security_group" "private_sg" {
  name        = "${var.env}-two-tier-private-sg"
  description = "Allow PostgreSQL and SSH only from Web SG"
  vpc_id      = aws_vpc.two_tire_project.id

  ingress {
    description     = "PostgreSQL from Web SG"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.web-sg.id]
  }

  ingress {
    description     = "SSH from Web SG"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.web-sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.env}-private-sg"
    env  = var.env
  }
}

# --- 6. EC2 Instances ---
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "web_server" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.two_tire_public_subnet.id
  vpc_security_group_ids      = [aws_security_group.web-sg.id]
  associate_public_ip_address = true

  user_data = <<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y nginx postgresql-client
              systemctl start nginx
              systemctl enable nginx
              echo "<h1>Two-Tier Web Server - Environment: ${var.env}</h1>" > /var/www/html/index.html
              EOF

  tags = {
    Name = "${var.env}-web-server"
    env  = var.env
  }
}

resource "aws_instance" "db_server" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.two_tire_private_subnet.id
  vpc_security_group_ids      = [aws_security_group.private_sg.id]
  associate_public_ip_address = false
  depends_on                  = [aws_nat_gateway.two_tier_nat]

  user_data = <<-EOF
              #!/bin/bash
              apt-get update -y
              apt-get install -y postgresql postgresql-contrib
              systemctl start postgresql
              systemctl enable postgresql
              sed -i "s/#listen_addresses = 'localhost'/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf
              echo "host all all ${var.vpc_cidr} md5" >> /etc/postgresql/16/main/pg_hba.conf
              sudo -u postgres psql -c "ALTER USER postgres WITH PASSWORD '${var.db_password}';"
              systemctl restart postgresql
              EOF

  tags = {
    Name = "${var.env}-postgres-server"
    env  = var.env
  }
}

# --- 7. Application Load Balancer (ALB) ---
resource "aws_lb" "app_alb" {
  name               = "${var.env}-two-tier-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = [aws_subnet.two_tire_public_subnet.id, aws_subnet.two_tire_public_subnet_2.id]

  tags = {
    Name = "${var.env}-two-tier-alb"
    env  = var.env
  }
}

resource "aws_lb_target_group" "web_tg" {
  name     = "${var.env}-two-tier-web-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.two_tire_project.id

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_target_group_attachment" "web_tg_attachment" {
  target_group_arn = aws_lb_target_group.web_tg.arn
  target_id        = aws_instance.web_server.id
  port             = 80
}

resource "aws_lb_listener" "http_listener" {
  load_balancer_arn = aws_lb.app_alb.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}

# --- 8. Route 53 DNS Record (Uncomment when using an active domain) ---
# data "aws_route53_zone" "primary" {
#   name         = "yourdomain.com"
#   private_zone = false
# }
#
# resource "aws_route53_record" "app_dns" {
#   zone_id = data.aws_route53_zone.primary.zone_id
#   name    = "${var.env}.yourdomain.com" # Creates ://yourdomain.com, ://yourdomain.com, etc.
#   type    = "A"
#
#   alias {
#     name                   = aws_lb.app_alb.dns_name
#     zone_id                = aws_lb.app_alb.zone_id
#     evaluate_target_health = true
#   }
# }
