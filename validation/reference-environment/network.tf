locals {
  baseline = var.stage == "baseline"
  adoption = var.stage == "adoption"

  tags = { Component = "reference-environment" }
}

# ---------------------------------------------------------------------------
# Synthetic institution VPC. In the baseline stage it holds a flat network. In
# the adoption stage the enclave and integration boundary modules are applied
# inside it.
# ---------------------------------------------------------------------------

# Flow logs are enabled on every subnet in use, by the enclave and integration
# boundary modules (adoption) or by the baseline stage, so that each module
# owns its logging points. A VPC-wide flow log would duplicate them.
# trivy:ignore:AWS-0178
resource "aws_vpc" "institution" {
  cidr_block           = var.institution_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, { Name = "${var.name}-institution" })
}

# The default security group is left without any rule, so nothing can use it.
resource "aws_default_security_group" "institution" {
  vpc_id = aws_vpc.institution.id

  tags = merge(local.tags, { Name = "${var.name}-institution-default" })
}

# ---------------------------------------------------------------------------
# Simulated vendor VPC: the outside party that connects to the institution.
# It has internet access so its workload can reach the public AWS Systems
# Manager endpoints used to run the tests.
# ---------------------------------------------------------------------------

# The vendor VPC simulates the outside party. Its traffic is logged where it
# reaches the institution, which is the side under validation.
# trivy:ignore:AWS-0178
resource "aws_vpc" "vendor" {
  cidr_block           = var.vendor_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, { Name = "${var.name}-vendor" })
}

resource "aws_default_security_group" "vendor" {
  vpc_id = aws_vpc.vendor.id

  tags = merge(local.tags, { Name = "${var.name}-vendor-default" })
}

resource "aws_internet_gateway" "vendor" {
  vpc_id = aws_vpc.vendor.id

  tags = merge(local.tags, { Name = "${var.name}-vendor" })
}

resource "aws_subnet" "vendor" {
  vpc_id                  = aws_vpc.vendor.id
  cidr_block              = var.vendor_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = merge(local.tags, { Name = "${var.name}-vendor" })
}

resource "aws_route_table" "vendor" {
  vpc_id = aws_vpc.vendor.id

  tags = merge(local.tags, { Name = "${var.name}-vendor" })
}

resource "aws_route_table_association" "vendor" {
  subnet_id      = aws_subnet.vendor.id
  route_table_id = aws_route_table.vendor.id
}

resource "aws_route" "vendor_internet" {
  route_table_id         = aws_route_table.vendor.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.vendor.id
}

# ---------------------------------------------------------------------------
# Vendor connection: VPC peering, the simulated private link between the
# vendor and the institution. The vendor routes the whole institution range
# through it, so the institution side decides what is accepted or rejected.
# ---------------------------------------------------------------------------

resource "aws_vpc_peering_connection" "vendor" {
  vpc_id      = aws_vpc.institution.id
  peer_vpc_id = aws_vpc.vendor.id
  auto_accept = true

  tags = merge(local.tags, { Name = "${var.name}-vendor-peering" })
}

resource "aws_route" "vendor_to_institution" {
  route_table_id            = aws_route_table.vendor.id
  destination_cidr_block    = var.institution_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vendor.id
}

resource "aws_security_group" "vendor" {
  name        = "${var.name}-vendor"
  description = "Simulated vendor workload: no inbound access"
  vpc_id      = aws_vpc.vendor.id

  tags = merge(local.tags, { Name = "${var.name}-vendor" })
}

# The simulated vendor is outside the institution and reaches the public AWS
# Systems Manager endpoints, which have no AWS-managed prefix list.
# trivy:ignore:AWS-0104
resource "aws_vpc_security_group_egress_rule" "vendor_https" {
  security_group_id = aws_security_group.vendor.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "HTTPS to the public AWS Systems Manager endpoints"

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "vendor_to_institution" {
  security_group_id = aws_security_group.vendor.id
  cidr_ipv4         = var.institution_vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 0
  to_port           = 65535
  description       = "The simulated vendor may attempt any TCP port; the institution decides what is allowed"

  tags = local.tags
}
