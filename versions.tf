terraform {
  # 1.10.0 is the floor: the S3 backend uses native lockfiles.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # RDS master password and final snapshot suffix.
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}
