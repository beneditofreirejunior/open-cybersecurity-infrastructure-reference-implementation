data "aws_vpc" "this" {
  id = var.vpc_id
}

data "aws_caller_identity" "current" {}

locals {
  tags     = merge(var.tags, { Component = "network-segmentation-enclave" })
  vpc_cidr = data.aws_vpc.this.cidr_block

  protocol_number = {
    tcp = "6"
    udp = "17"
  }

  tier_names        = sort(keys(var.tiers))
  endpoints_enabled = length(var.interface_endpoints) > 0

  flows = {
    for flow in var.allowed_flows :
    "${flow.source_tier}-to-${flow.destination_tier}-${flow.protocol}-${flow.port}" => flow
  }

  # Network ACL rules are stateless, so every allowed path needs a rule in each
  # direction plus a rule for the return traffic on ephemeral ports.
  nacl_rules = merge(
    { for index, flow in var.allowed_flows : "in-flow-${index}" => {
      tier      = flow.destination_tier, egress = false, rule_number = 100 + index,
      protocol  = local.protocol_number[flow.protocol], cidr = var.tiers[flow.source_tier].cidr,
      from_port = flow.port, to_port = flow.port
    } },
    { for index, flow in var.allowed_flows : "out-flow-${index}" => {
      tier      = flow.source_tier, egress = true, rule_number = 100 + index,
      protocol  = local.protocol_number[flow.protocol], cidr = var.tiers[flow.destination_tier].cidr,
      from_port = flow.port, to_port = flow.port
    } },
    { for index, entry in var.external_ingress : "in-external-${index}" => {
      tier      = entry.destination_tier, egress = false, rule_number = 200 + index,
      protocol  = local.protocol_number[entry.protocol], cidr = entry.source_cidr,
      from_port = entry.port, to_port = entry.port
    } },
    { for index, entry in var.external_ingress : "out-external-return-${index}" => {
      tier     = entry.destination_tier, egress = true, rule_number = 200 + index,
      protocol = "6", cidr = entry.source_cidr, from_port = 1024, to_port = 65535
    } },
    { for tier in local.tier_names : "in-return-vpc-${tier}" => {
      tier     = tier, egress = false, rule_number = 300,
      protocol = "6", cidr = local.vpc_cidr, from_port = 1024, to_port = 65535
    } },
    { for tier in local.tier_names : "out-return-vpc-${tier}" => {
      tier     = tier, egress = true, rule_number = 300,
      protocol = "6", cidr = local.vpc_cidr, from_port = 1024, to_port = 65535
    } },
    local.endpoints_enabled ? { for tier in local.tier_names : "out-endpoints-${tier}" => {
      tier     = tier, egress = true, rule_number = 310,
      protocol = "6", cidr = var.tiers[var.endpoint_tier].cidr, from_port = 443, to_port = 443
    } } : {},
    local.endpoints_enabled ? { for index, tier in local.tier_names : "in-endpoints-from-${tier}" => {
      tier     = var.endpoint_tier, egress = false, rule_number = 320 + index,
      protocol = "6", cidr = var.tiers[tier].cidr, from_port = 443, to_port = 443
    } } : {},
    var.enable_s3_gateway_endpoint ? { for tier in local.tier_names : "out-s3-${tier}" => {
      tier     = tier, egress = true, rule_number = 400,
      protocol = "6", cidr = "0.0.0.0/0", from_port = 443, to_port = 443
    } } : {},
    var.enable_s3_gateway_endpoint ? { for tier in local.tier_names : "in-s3-return-${tier}" => {
      tier     = tier, egress = false, rule_number = 400,
      protocol = "6", cidr = "0.0.0.0/0", from_port = 1024, to_port = 65535
    } } : {}
  )
}

# ---------------------------------------------------------------------------
# Subnets and routing: one subnet and one route table per tier. The route
# tables keep only the implicit local route, so the enclave has no path to the
# internet.
# ---------------------------------------------------------------------------

resource "aws_subnet" "tier" {
  for_each = var.tiers

  vpc_id                  = var.vpc_id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = merge(local.tags, { Name = "${var.name}-${each.key}", Tier = each.key })

  lifecycle {
    precondition {
      condition = alltrue([
        for flow in var.allowed_flows :
        contains(keys(var.tiers), flow.source_tier) && contains(keys(var.tiers), flow.destination_tier)
      ])
      error_message = "Every allowed flow must reference tiers defined in var.tiers."
    }

    precondition {
      condition     = alltrue([for entry in var.external_ingress : contains(keys(var.tiers), entry.destination_tier)])
      error_message = "Every external ingress entry must reference a tier defined in var.tiers."
    }

    precondition {
      condition     = !local.endpoints_enabled || contains(keys(var.tiers), var.endpoint_tier)
      error_message = "The endpoint_tier must be one of the tiers defined in var.tiers."
    }
  }
}

resource "aws_route_table" "tier" {
  for_each = var.tiers

  vpc_id = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-${each.key}", Tier = each.key })
}

resource "aws_route_table_association" "tier" {
  for_each = var.tiers

  subnet_id      = aws_subnet.tier[each.key].id
  route_table_id = aws_route_table.tier[each.key].id
}

# ---------------------------------------------------------------------------
# Security groups: one per tier, deny by default. The AWS default allow-all
# egress rule is removed on creation. Only the rules below are allowed.
# ---------------------------------------------------------------------------

resource "aws_security_group" "tier" {
  for_each = var.tiers

  name        = "${var.name}-${each.key}"
  description = "Enclave ${each.key} tier: deny by default, only listed flows allowed"
  vpc_id      = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-${each.key}", Tier = each.key })
}

resource "aws_vpc_security_group_ingress_rule" "flow" {
  for_each = local.flows

  security_group_id            = aws_security_group.tier[each.value.destination_tier].id
  referenced_security_group_id = aws_security_group.tier[each.value.source_tier].id
  ip_protocol                  = each.value.protocol
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = each.value.description

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "flow" {
  for_each = local.flows

  security_group_id            = aws_security_group.tier[each.value.source_tier].id
  referenced_security_group_id = aws_security_group.tier[each.value.destination_tier].id
  ip_protocol                  = each.value.protocol
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = each.value.description

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Network ACLs: a subnet-level guardrail under the security groups.
# ---------------------------------------------------------------------------

resource "aws_network_acl" "tier" {
  for_each = var.tiers

  vpc_id     = var.vpc_id
  subnet_ids = [aws_subnet.tier[each.key].id]

  tags = merge(local.tags, { Name = "${var.name}-${each.key}", Tier = each.key })
}

# The 0.0.0.0/0 entries exist only when the S3 gateway endpoint is enabled:
# S3 is reached through public S3 address ranges, which network ACLs cannot
# express as a prefix list. The enclave route tables have no internet route,
# so these entries do not open a path to the internet.
resource "aws_network_acl_rule" "tier" {
  for_each = local.nacl_rules

  network_acl_id = aws_network_acl.tier[each.value.tier].id
  rule_number    = each.value.rule_number
  egress         = each.value.egress
  protocol       = each.value.protocol
  rule_action    = "allow"
  cidr_block     = each.value.cidr
  from_port      = each.value.from_port
  to_port        = each.value.to_port
}

# ---------------------------------------------------------------------------
# VPC endpoints: AWS services reached without a route to the internet.
# ---------------------------------------------------------------------------

resource "aws_security_group" "endpoints" {
  count = local.endpoints_enabled ? 1 : 0

  name        = "${var.name}-endpoints"
  description = "Enclave interface endpoints: HTTPS from enclave tiers only"
  vpc_id      = var.vpc_id

  tags = merge(local.tags, { Name = "${var.name}-endpoints" })
}

resource "aws_vpc_security_group_ingress_rule" "endpoints_from_tier" {
  for_each = local.endpoints_enabled ? var.tiers : {}

  security_group_id            = aws_security_group.endpoints[0].id
  referenced_security_group_id = aws_security_group.tier[each.key].id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS from the ${each.key} tier"

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "tier_to_endpoints" {
  for_each = local.endpoints_enabled ? var.tiers : {}

  security_group_id            = aws_security_group.tier[each.key].id
  referenced_security_group_id = aws_security_group.endpoints[0].id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "HTTPS to the enclave interface endpoints"

  tags = local.tags
}

data "aws_vpc_endpoint_service" "interface" {
  for_each = toset(var.interface_endpoints)

  service      = each.value
  service_type = "Interface"
}

resource "aws_vpc_endpoint" "interface" {
  for_each = toset(var.interface_endpoints)

  vpc_id              = var.vpc_id
  service_name        = data.aws_vpc_endpoint_service.interface[each.value].service_name
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.tier[var.endpoint_tier].id]
  security_group_ids  = [aws_security_group.endpoints[0].id]
  private_dns_enabled = true

  tags = merge(local.tags, { Name = "${var.name}-${each.value}" })
}

data "aws_vpc_endpoint_service" "s3" {
  count = var.enable_s3_gateway_endpoint ? 1 : 0

  service      = "s3"
  service_type = "Gateway"
}

resource "aws_vpc_endpoint" "s3" {
  count = var.enable_s3_gateway_endpoint ? 1 : 0

  vpc_id            = var.vpc_id
  service_name      = data.aws_vpc_endpoint_service.s3[0].service_name
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [for tier in local.tier_names : aws_route_table.tier[tier].id]

  tags = merge(local.tags, { Name = "${var.name}-s3" })
}

resource "aws_vpc_security_group_egress_rule" "tier_to_s3" {
  for_each = var.enable_s3_gateway_endpoint ? var.tiers : {}

  security_group_id = aws_security_group.tier[each.key].id
  prefix_list_id    = aws_vpc_endpoint.s3[0].prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "HTTPS to S3 through the gateway endpoint"

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Logging points: VPC Flow Logs (ACCEPT and REJECT) for every tier subnet,
# delivered to CloudWatch Logs.
# ---------------------------------------------------------------------------

# Customer managed KMS encryption is optional (var.flow_log_kms_key_arn).
# When it is not set, CloudWatch Logs default encryption applies.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/${var.name}/flow-logs"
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
  name               = "${var.name}-flow-logs"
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
  name   = "${var.name}-flow-logs-write"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_write.json
}

resource "aws_flow_log" "tier" {
  for_each = var.tiers

  subnet_id                = aws_subnet.tier[each.key].id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs.arn
  iam_role_arn             = aws_iam_role.flow_logs.arn
  max_aggregation_interval = var.flow_log_max_aggregation_interval

  tags = merge(local.tags, { Name = "${var.name}-${each.key}", Tier = each.key })
}
