#!/usr/bin/env bash
# One-off: moves the database resources from the application stack's state
# (tech-challenge-17soat/infra) into this repository's state, without touching
# anything in AWS. Run it once, by hand, from a machine with AWS credentials.
#
#   export TF_STATE_BUCKET=<bucket> AWS_REGION=us-east-2
#   scripts/migrate-state.sh ../tech-challenge-17soat
#
# What it does:
#   1. pulls both remote states (and keeps a backup of the application one);
#   2. moves each database resource with `terraform state mv`, which keeps the
#      generated password and every ID exactly as they are;
#   3. drops local_file.db_env from the application state (it is gone from
#      that code and is not recreated here);
#   4. asks for confirmation, then pushes the new database state and the
#      reduced application state.
#
# Pushing checks lineage and serial: if anyone applied the application stack
# in the meantime, the push is refused and nothing is overwritten.
#
# Neither pipeline may run during the migration (README, "Migração do state").
set -euo pipefail

app_repo=${1:?usage: migrate-state.sh <path to the tech-challenge-17soat checkout>}
bucket=${TF_STATE_BUCKET:?TF_STATE_BUCKET is not set}
region=${AWS_REGION:?AWS_REGION is not set}

db_dir=$(cd "$(dirname "$0")/.." && pwd)
app_dir=$(cd "$app_repo/infra" && pwd)

# Every database resource of the old infra/database.tf.
resources=(
  aws_subnet.db
  aws_route_table.db
  aws_route_table_association.db
  aws_db_subnet_group.main
  aws_security_group.db
  aws_vpc_security_group_ingress_rule.db_from_k3s
  aws_db_parameter_group.main
  random_password.db
  random_id.db_final_snapshot
  aws_db_instance.main
)

# Holds the RDS password in plain text: private directory, kept on purpose as
# the backup. Delete it once the migration is confirmed.
work=$(mktemp -d)
echo "Working directory (backups): $work"

# `-state`/`-state-out` are honored only with the local backend, and the
# current directory may hold an initialized S3 backend (this repository, for
# one). Every command on the pulled files runs from $work, which has no
# configuration and therefore uses the local backend.
local_tf() {
  terraform -chdir="$work" "$@"
}

init() {
  terraform -chdir="$1" init -input=false -reconfigure \
    -backend-config="bucket=$bucket" \
    -backend-config="region=$region" > /dev/null
}

echo "Initializing both stacks..."
init "$app_dir"
init "$db_dir"

if [ -n "$(terraform -chdir="$db_dir" state list)" ]; then
  echo "The database state already has resources; refusing to overwrite it." >&2
  terraform -chdir="$db_dir" state list >&2
  exit 1
fi

terraform -chdir="$app_dir" state pull > "$work/app.tfstate"
cp "$work/app.tfstate" "$work/app.backup.tfstate"

app_list=$(local_tf state list -state=app.tfstate)
if ! grep -qx 'aws_db_instance.main' <<< "$app_list"; then
  echo "aws_db_instance.main is not in the application state: already migrated?" >&2
  exit 1
fi

# `state list` matches indexed instances too (aws_subnet.db[0]): a missing
# resource here means the old state is not what this script expects.
for address in "${resources[@]}"; do
  if ! grep -qE "^${address//./\\.}(\[|$)" <<< "$app_list"; then
    echo "$address is not in the application state; stopping before any change." >&2
    exit 1
  fi
done

# Moving the resource address moves all of its instances ([0], [1], ...).
for address in "${resources[@]}"; do
  local_tf state mv -lock=false \
    -state=app.tfstate -state-out=database.tfstate \
    "$address" "$address"
done

if grep -qx 'local_file.db_env' <<< "$app_list"; then
  local_tf state rm -lock=false -state=app.tfstate local_file.db_env
fi

echo
echo "Database state will contain:"
local_tf state list -state=database.tfstate | sed 's/^/  /'
echo
echo "Application state will keep:"
local_tf state list -state=app.tfstate | sed 's/^/  /'
echo

read -r -p "Push both states? Type 'yes' to continue: " answer
if [ "$answer" != "yes" ]; then
  echo "Nothing was pushed. Remote states are unchanged."
  exit 1
fi

# Database first: if the second push fails, the resources are in both states
# and the application plan shows deletes, which its plan guard refuses. The
# other order could leave them in neither.
terraform -chdir="$db_dir" state push "$work/database.tfstate"
terraform -chdir="$app_dir" state push "$work/app.tfstate"

cat <<EOF

Done. Next steps:
  1. terraform -chdir="$db_dir" plan -var-file=production.tfvars
     Expect no resource changes, only the outputs to be added.
  2. Apply it (deploy workflow of this repository, or by hand) so the outputs
     the application reads are written.
  3. Re-run the application deploy.
  4. Delete $work once everything works: it holds the password.
EOF
