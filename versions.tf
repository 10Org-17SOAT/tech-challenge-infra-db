terraform {
  # 1.9.0 is the floor: variable validations reference other variables.
  required_version = ">= 1.9.0"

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
