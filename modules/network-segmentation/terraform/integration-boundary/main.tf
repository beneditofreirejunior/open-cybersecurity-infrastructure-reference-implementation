data "aws_caller_identity" "current" {}

locals {
  tags = merge(var.tags, { Component = "network-segmentation-integration-boundary" })

  # One entry per vendor connection and allowed port.
  vendor_ports = flatten([
    for connection in var.vendor_connections : [
      for port in connection.allowed_ports : {
        key         = "${connection.name}-${port}"
        name        = connection.name
        vendor_cidr = connection.vendor_cidr
        port        = port
      }
    ]
  ])

  vendor_port_map = { for entry in local.vendor_ports : entry.key => entry }
  connection_map  = { for connection in var.vendor_connections : connection.name => connection }
  target_map      = { for index, target in var.enclave_targets : "target-${index}" => target }

  # Network ACL rules are stateless: each path needs a rule in each direction.
  nacl_rules = merge(
    { for index, entry in local.vendor_ports : "in-vendor-${entry.key}" => {
      egress    = false, rule_number = 100 + index, cidr = entry.vendor_cidr,
      from_port = entry.port, to_port = entry.port
    } },
    { for index, connection in var.vendor_connections : "out-vendor-return-${connection.name}" => {
      egress    = true, rule_number = 200 + index, cidr = connection.vendor_cidr,
      from_port = 1024, to_port = 65535
    } },
    { for index, target in var.enclave_targets : "out-target-${index}" => {
      egress    = true, rule_number = 100 + index, cidr = target.cidr,
      from_port = target.port, to_port = target.port
    } },
    { for index, target in var.enclave_targets : "in-target-return-${index}" => {
      egress    = false, rule_number = 300 + index, cidr = target.cidr,
      from_port = 1024, to_port = 65535
    } }
  )
}

# ---------------------------------------------------------------------------
# Boundary subnet and routing. The route table only knows the local VPC route
# and the routes back to each vendor through its connection.
# ---------------------------------------------------------------------------

resource "aws_subnet" "boundary" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.boundary_subnet.cidr
  availability_zone       = var.boundary_subnet.availability_zone
  map_public_ip_on_launch = false

  tags = merge(local.tags, { Name = "${var.name}-boundary" })

  lifecycle {
    precondition {
      condition     = length(local.vendor_ports) <= 99 && length(var.enclave_targets) <= 99
      error_message = "Define at most 99 vendor ports and 99 enclave targets."
    }

    precondition {
      condition     = length(local.connection_map) == length(var.vendor_connections)
      error_message = "Every vendor connection must have a unique name."
    }
  }
}

resource "aws_route_table" "boundary" {
  vpc_id = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-boundary" })
}

resource "aws_route_table_association" "boundary" {
  subnet_id      = aws_subnet.boundary.id
  route_table_id = aws_route_table.boundary.id
}

resource "aws_route" "vendor" {
  for_each = local.connection_map

  route_table_id            = aws_route_table.boundary.id
  destination_cidr_block    = each.value.vendor_cidr
  vpc_peering_connection_id = each.value.connection_type == "peering" ? each.value.connection_id : null
  gateway_id                = contains(["vpn", "dx"], each.value.connection_type) ? each.value.connection_id : null
  transit_gateway_id        = each.value.connection_type == "tgw" ? each.value.connection_id : null
}

# ---------------------------------------------------------------------------
# Security groups: vendors reach only the allowed ports in the boundary, and
# the enclave accepts only traffic that comes from the boundary.
# ---------------------------------------------------------------------------

resource "aws_security_group" "boundary" {
  name        = "${var.name}-boundary"
  description = "Integration boundary: vendor traffic on allowed ports only"
  vpc_id      = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-boundary" })
}

resource "aws_vpc_security_group_ingress_rule" "vendor" {
  for_each = local.vendor_port_map

  security_group_id = aws_security_group.boundary.id
  cidr_ipv4         = each.value.vendor_cidr
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
  description       = "Vendor ${each.value.name} on port ${each.value.port}"

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "to_target" {
  for_each = local.target_map

  security_group_id            = aws_security_group.boundary.id
  referenced_security_group_id = each.value.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = each.value.description

  tags = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "target_from_boundary" {
  for_each = local.target_map

  security_group_id            = each.value.security_group_id
  referenced_security_group_id = aws_security_group.boundary.id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = "From the integration boundary: ${each.value.description}"

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Network ACL: a subnet-level guardrail under the security groups.
# ---------------------------------------------------------------------------

resource "aws_network_acl" "boundary" {
  vpc_id     = var.vpc_id
  subnet_ids = [aws_subnet.boundary.id]

  tags = merge(local.tags, { Name = "${var.name}-boundary" })
}

resource "aws_network_acl_rule" "boundary" {
  for_each = local.nacl_rules

  network_acl_id = aws_network_acl.boundary.id
  rule_number    = each.value.rule_number
  egress         = each.value.egress
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = each.value.from_port
  to_port        = each.value.to_port
}

# ---------------------------------------------------------------------------
# Logging points: VPC Flow Logs (ACCEPT and REJECT) for the boundary subnet,
# delivered to CloudWatch Logs.
# ---------------------------------------------------------------------------

# Customer managed KMS encryption is optional (var.flow_log_kms_key_arn).
# When it is not set, CloudWatch Logs default encryption applies.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/${var.name}/boundary-flow-logs"
  retention_in_days = var.flow_log_retention_days
  kms_key_id        = var.flow_log_kms_key_arn

  tags = local.tags
}

data "aws_iam_policy_document" "flow_logs_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${var.name}-boundary-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume.json

  tags = local.tags
}

# Log stream names are created by the flow log service, so the policy is
# scoped to the streams of this module's log group.
data "aws_iam_policy_document" "flow_logs_write" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]
    resources = ["${aws_cloudwatch_log_group.flow_logs.arn}:*"]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "${var.name}-boundary-flow-logs-write"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_write.json
}

resource "aws_flow_log" "boundary" {
  subnet_id                = aws_subnet.boundary.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs.arn
  iam_role_arn             = aws_iam_role.flow_logs.arn
  max_aggregation_interval = var.flow_log_max_aggregation_interval

  tags = merge(local.tags, { Name = "${var.name}-boundary" })
}
