# Credentials come from the default chain (AWS_PROFILE, AWS_ACCESS_KEY_ID,
# ...); never from code.
provider "aws" {
  region = var.aws_region

  # Guard against an apply on the wrong account. Empty list = guard off; the
  # provider rejects an empty list, hence the ternary.
  allowed_account_ids = length(var.allowed_account_ids) > 0 ? var.allowed_account_ids : null

  # Every resource declares only its own `Name` tag.
  default_tags {
    tags = local.common_tags
  }
}
