# Values of the production stack — committed on purpose, contains NO secrets.
# The single source of values for every apply, by the pipeline or by hand:
#
#   terraform plan -var-file=production.tfvars
#
# The RDS password is not here: Terraform generates it.

# The account's SCP denies most services outside this region.
aws_region = "us-east-2"

# An account ID is an identifier, not a credential.
allowed_account_ids = ["057704057039"]

project_name = "tech-challenge-soat"
environment  = "production"

# The free plan rejects CreateDBInstance with a longer backup retention.
db_backup_retention_days = 1
