terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.40"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6"
    }
  }
}

# Credentials come from C:\Users\<you>\.aws\credentials (Learner Lab keys).
# No keys are ever written in these files.
provider "aws" {
  region = var.region

  # Every resource gets these tags, which makes cleanup checks easy.
  default_tags {
    tags = {
      Project   = "SmartTicket"
      ManagedBy = "Terraform"
    }
  }
}