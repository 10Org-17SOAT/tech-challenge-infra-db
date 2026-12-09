# ---------------------------------------------------------------------------
# Managed PostgreSQL (RDS), outside the cluster.
#
# The database has no route to the internet, is not public and only accepts
# TLS connections (rds.force_ssl). Port 5432 is open only to the K3s node
# security group (network.tf).
# ---------------------------------------------------------------------------

# --- Database network ------------------------------------------------------------

resource "aws_subnet" "db" {
  count = length(var.private_subnet_cidrs)

  vpc_id                  = data.aws_vpc.main.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false

  lifecycle {
    # Containment: more specific than the VPC and, reduced to the VPC mask,
    # on the same network address. A precondition, not a variable validation,
    # because the VPC CIDR is only known after the lookup.
    precondition {
      condition = (
        tonumber(split("/", var.private_subnet_cidrs[count.index])[1]) > tonumber(split("/", data.aws_vpc.main.cidr_block)[1]) &&
        cidrhost("${split("/", var.private_subnet_cidrs[count.index])[0]}/${split("/", data.aws_vpc.main.cidr_block)[1]}", 0) == cidrhost(data.aws_vpc.main.cidr_block, 0)
      )
      error_message = "${var.private_subnet_cidrs[count.index]} is not contained in the VPC CIDR ${data.aws_vpc.main.cidr_block}."
    }
  }

  tags = {
    Name = "${local.name_prefix}-db-${data.aws_availability_zones.available.names[count.index]}"
  }
}

# A dedicated table holding only the VPC's implicit local route. Without it the
# subnets would inherit the main table, which may point at the internet gateway.
resource "aws_route_table" "db" {
  vpc_id = data.aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-db"
  }
}

resource "aws_route_table_association" "db" {
  count = length(aws_subnet.db)

  subnet_id      = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.db.id
}

resource "aws_db_subnet_group" "main" {
  name       = "${local.name_prefix}-db"
  subnet_ids = aws_subnet.db[*].id

  tags = {
    Name = "${local.name_prefix}-db"
  }
}

# No egress rule: the database only answers, it never opens a connection. The
# provider removes the allow-all egress rule AWS creates by default.
resource "aws_security_group" "db" {
  name        = "${local.name_prefix}-db"
  description = "PostgreSQL: accepts only the K3s node"
  vpc_id      = data.aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-db"
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_k3s" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = data.aws_security_group.k3s.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL from the K3s node"

  tags = {
    Name = "${local.name_prefix}-db-from-k3s-node"
  }
}

# --- Instance -------------------------------------------------------------------

# Explicit rather than the AWS default, so the TLS requirement lives in code:
# without DB_SSL=true the application is refused.
resource "aws_db_parameter_group" "main" {
  name   = "${local.name_prefix}-postgres${var.db_engine_version}"
  family = "postgres${var.db_engine_version}"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  tags = {
    Name = "${local.name_prefix}-postgres${var.db_engine_version}"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Alphanumeric only: 40 characters give ~238 bits and avoid both the
# characters RDS forbids (/ @ " space) and any escaping trouble in shell or
# YAML. It lives in the state — hence the encrypted S3 backend.
resource "random_password" "db" {
  length  = 40
  special = false
}

# Stable final snapshot suffix: `timestamp()` would change on every plan.
resource "random_id" "db_final_snapshot" {
  byte_length = 4
}

resource "aws_db_instance" "main" {
  identifier = "${local.name_prefix}-db"

  engine                     = "postgres"
  engine_version             = var.db_engine_version
  auto_minor_version_upgrade = true
  instance_class             = var.db_instance_class
  parameter_group_name       = aws_db_parameter_group.main.name

  allocated_storage = var.db_allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result
  port     = 5432

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false
  ca_cert_identifier     = "rds-ca-rsa2048-g1"

  backup_retention_period   = var.db_backup_retention_days
  copy_tags_to_snapshot     = true
  deletion_protection       = var.db_deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.name_prefix}-db-final-${random_id.db_final_snapshot.hex}"
  apply_immediately         = var.db_apply_immediately

  performance_insights_enabled = false
  monitoring_interval          = 0

  tags = {
    Name = "${local.name_prefix}-db"
  }
}
