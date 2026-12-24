# ---------------------------------------------------------------------------
# Objects owned by another stack, looked up by name.
#
# The VPC and the K3s node security group are created by the application
# stack. Looking them up by their `Name` tag / group name, instead of reading
# that stack's state, keeps this repository independent of where the network
# lives: it keeps working if the network moves to its own repository.
#
# Consequence: the network must be applied before this stack, and both must
# use the same `project_name`.
# ---------------------------------------------------------------------------

data "aws_vpc" "main" {
  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

data "aws_security_group" "k3s" {
  vpc_id = data.aws_vpc.main.id
  name   = "${local.name_prefix}-k3s-sg"
}

# Regular AZs of the region (no Local Zones).
data "aws_availability_zones" "available" {
  state = "available"
}
