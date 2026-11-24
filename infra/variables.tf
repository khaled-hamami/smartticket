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
  description = "Public CIDRs allowed to reach the ALB when CloudFront restriction is disabled"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "restrict_alb_to_cloudfront" {
  description = "Restrict ALB port 80 to the AWS CloudFront origin-facing managed prefix list"
  type        = bool
  default     = false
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
  description = "Desired web and API server count per demo"
  type        = number
  default     = 1

  validation {
    condition     = var.server_count >= 1 && var.server_count <= 4
    error_message = "server_count must be between 1 and 4."
  }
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
  default     = false
}

variable "enable_storage" {
  description = "Enable the future private logo bucket scaffold"
  type        = bool
  default     = false
}

variable "enable_cdn" {
  description = "Enable the future CloudFront scaffold"
  type        = bool
  default     = false
}