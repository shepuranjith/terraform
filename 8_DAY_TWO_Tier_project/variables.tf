variable "env" {
  description = "Environment name (dev, testing, staging, prod)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "public_subnet_1_cidr" {
  type = string
}

variable "public_subnet_2_cidr" {
  type = string
}

variable "private_subnet_cidr" {
  type = string
}

variable "instance_type" {
  description = "EC2 instance type for web and db servers"
  type        = string
  default     = "t2.micro"
}

variable "db_password" {
  description = "PostgreSQL admin password"
  type        = string
  sensitive   = true
}
