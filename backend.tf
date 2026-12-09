# Remote state. Partial configuration: bucket and region are passed at init
# time, so no account-specific value is committed:
#
#   local:  terraform init -backend-config=backend.hcl   (Git-ignored)
#   CI:     terraform init -backend-config="bucket=$TF_STATE_BUCKET" \
#                          -backend-config="region=$AWS_REGION"
#
# Same bucket as the application stack, different key: each repository owns
# its own state. `fmt` and `validate` do not need it: `init -backend=false`.
terraform {
  backend "s3" {
    key = "tech-challenge-soat/database.tfstate"

    # The state holds the RDS master password in plaintext.
    encrypt = true

    # Lock as an S3 object; DynamoDB locking is deprecated.
    use_lockfile = true
  }
}
