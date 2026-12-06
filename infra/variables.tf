variable "region" {
  description = "AWS region of the Learner Lab"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for resource names"
  type        = string
  default     = "smartticket"
}

variable "amazon_linux_2023_ami_id" {
  description = "Explicit Amazon Linux 2023 x86_64 AMI ID for web, API, and bastion instances"
  type        = string

  validation {
    condition     = can(regex("^ami-[0-9a-f]+$", var.amazon_linux_2023_ami_id))
    error_message = "amazon_linux_2023_ami_id must be a valid AMI ID such as ami-... with a 64-character limit."
  }
}

variable "vpc_cidr" {
  description = "IP range of the whole VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Public subnets (load balancer, NAT gateway), one per AZ"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "app_subnet_cidrs" {
  description = "Private app subnets (web and API servers), one per AZ"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "data_subnet_cidrs" {
  description = "Private data subnets (database), one per AZ"
  type        = list(string)
  default     = ["10.0.21.0/24", "10.0.22.0/24"]
}

# Existing Learner Lab SSH key and EC2 instance profile.
variable "key_name" {
  description = "Existing EC2 key pair name"
  type        = string
  default     = "vockey"
}

variable "instance_profile_name" {
  description = "Existing Learner Lab IAM instance profile"
  type        = string
  default     = "LabInstanceProfile"
}

# Bastion access must be restricted to one public /32 address.
variable "admin_cidr" {
  description = "Your public /32 CIDR allowed to SSH to the bastion"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && can(regex("/32$", var.admin_cidr)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr must be a /32 CIDR and cannot be 0.0.0.0/0."
  }
}

variable "alb_ingress_cidrs" {
  description = "Public CIDRs allowed to reach the public ALB"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "web_instance_type" {
  description = "EC2 type for web servers"
  type        = string
  default     = "t3.small"
}

variable "api_instance_type" {
  description = "EC2 type for API servers"
  type        = string
  default     = "t3.small"
}

variable "server_count" {
  description = "Kept for compatibility; web and API ASGs use a fixed desired capacity of 2"
  type        = number
  default     = 2
}

variable "cpu_high_threshold" {
  description = "Average CPU percentage that triggers scale-out"
  type        = number
  default     = 80
}

variable "cpu_low_threshold" {
  description = "Average CPU percentage that triggers scale-in"
  type        = number
  default     = 30
}

# Phase B switches are off until the corresponding AWS resources are implemented.
variable "enable_database" {
  description = "Enable the future RDS MySQL scaffold"
  type        = bool
  default     = true
}

variable "rds_multi_az" {
  description = "Enable Multi-AZ RDS for availability; disable for cost savings"
  type        = bool
  default     = false
}

variable "db_name" {
  description = "MySQL database name"
  type        = string
  default     = "smartticket_v1"
}

variable "db_username" {
  description = "MySQL administrator username"
  type        = string
  default     = "smartticket_admin"
}

variable "logo_bucket_name" {
  description = "Existing private S3 bucket reused for SmartTicket logos"
  type        = string
  default     = "smartticketlogos"
}

variable "app_upload_bucket_name" {
  description = "Existing private bucket for application uploads; kept separate from the read-only logo bucket"
  type        = string
  default     = "smartticket-app-uploads"
}

variable "log_bucket_name" {
  description = "Existing private S3 bucket reused for SmartTicket infrastructure logs"
  type        = string
  default     = "smartticketlogs"
}

variable "application_repository_url" {
  description = "Public Git repository containing the SmartTicket frontend and backend"
  type        = string
  default     = "https://github.com/khaled-hamami/smartticket.git"
}

variable "application_git_ref" {
  description = "Branch or tag deployed by the EC2 bootstrap scripts"
  type        = string
  default     = "main"
}

variable "smtp_secret_name" {
  description = "Existing Secrets Manager secret containing SMTP credentials as JSON"
  type        = string
  default     = "smartticket-smtp"
}