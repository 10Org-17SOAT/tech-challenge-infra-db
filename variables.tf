# Every variable has a default, so `plan -input=false` never prompts. No
# `sensitive` variables: no secret comes in through here.

# --- AWS integration -------------------------------------------------------

variable "aws_region" {
  type        = string
  description = "AWS region. Must be the region of the VPC this database joins."
  default     = "us-east-2"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.aws_region))
    error_message = "aws_region must be an AWS region, e.g. us-east-2."
  }
}

variable "allowed_account_ids" {
  type        = list(string)
  description = "AWS account IDs this state may operate on. Empty list = no restriction."
  default     = []

  validation {
    condition     = alltrue([for id in var.allowed_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "Each allowed_account_ids entry must be an AWS account ID with exactly 12 digits."
  }
}

# --- Identity and environment ----------------------------------------------

variable "project_name" {
  type        = string
  description = "Resource name prefix and Project tag. Must match the stack that owns the VPC and the K3s security group: they are looked up by name."
  default     = "tech-challenge-soat"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,28}[a-z0-9]$", var.project_name))
    error_message = "project_name must start and end with a lowercase letter or digit, contain only [a-z0-9-], and be 3 to 30 characters long."
  }
}

variable "environment" {
  type        = string
  description = "Logical environment, used only as a tag."
  default     = "production"

  validation {
    condition     = contains(["development", "staging", "production"], var.environment)
    error_message = "environment must be development, staging or production."
  }
}

# --- Database network --------------------------------------------------------

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "CIDRs of the two private database subnets, one per AZ, inside the VPC. RDS requires a subnet group spanning at least two AZs, even with Multi-AZ disabled."
  default     = ["10.0.11.0/24", "10.0.12.0/24"]

  validation {
    condition     = length(var.private_subnet_cidrs) == 2 && length(distinct(var.private_subnet_cidrs)) == 2
    error_message = "private_subnet_cidrs must contain exactly two distinct CIDRs, one per AZ."
  }

  validation {
    condition     = alltrue([for cidr in var.private_subnet_cidrs : can(cidrnetmask(cidr))])
    error_message = "Each private_subnet_cidrs entry must be a valid IPv4 CIDR, e.g. 10.0.11.0/24."
  }
}

# --- Instance --------------------------------------------------------------------

variable "db_engine_version" {
  type        = string
  description = "PostgreSQL major version. Matches the postgres:16-alpine image used locally; AWS applies minor versions in the maintenance window."
  default     = "16"

  validation {
    condition     = can(regex("^[0-9]{2}$", var.db_engine_version))
    error_message = "db_engine_version must be the major version only, e.g. 16."
  }
}

variable "db_instance_class" {
  type        = string
  description = "RDS instance class. db.t4g.micro is the smallest ARM (Graviton) class."
  default     = "db.t4g.micro"

  validation {
    condition     = startswith(var.db_instance_class, "db.")
    error_message = "db_instance_class must be an RDS class, e.g. db.t4g.micro."
  }
}

variable "db_allocated_storage" {
  type        = number
  description = "Storage in GiB (gp3). 20 is the gp3 minimum on RDS and the free tier ceiling."
  default     = 20

  validation {
    condition     = var.db_allocated_storage >= 20 && var.db_allocated_storage <= 100
    error_message = "db_allocated_storage must be between 20 and 100 GiB."
  }
}

variable "db_name" {
  type        = string
  description = "Database created with the instance. Same value as DB_NAME in the application."
  default     = "tech_challenge"

  validation {
    condition     = can(regex("^[a-z][a-z0-9_]{0,62}$", var.db_name))
    error_message = "db_name must start with a letter and contain only [a-z0-9_], up to 63 characters."
  }
}

variable "db_username" {
  type        = string
  description = "Master username. Not a secret; the password is."
  default     = "postgres"

  validation {
    condition     = can(regex("^[a-z][a-z0-9_]{0,62}$", var.db_username))
    error_message = "db_username must start with a letter and contain only [a-z0-9_], up to 63 characters."
  }
}

variable "db_backup_retention_days" {
  type        = number
  description = "Days of automated backups. 1 is the maximum the AWS free plan accepts."
  default     = 1

  validation {
    condition     = var.db_backup_retention_days >= 1 && var.db_backup_retention_days <= 35
    error_message = "db_backup_retention_days must be between 1 and 35."
  }
}

variable "db_deletion_protection" {
  type        = bool
  description = "Prevents the instance from being destroyed. To destroy: set it to false, apply, then destroy — a final snapshot is kept."
  default     = true
}

variable "db_apply_immediately" {
  type        = bool
  description = "Applies instance changes right away instead of in the maintenance window. May restart the database."
  default     = false
}
