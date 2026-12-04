# ---------------------------------------------------------------------------
# Baseline stage: the flat network found before adoption. The synthetic
# payment application and data service share one subnet, the vendor
# connection reaches it directly, and access is broad. Flow logs are enabled
# so the baseline indicators can be recorded.
# ---------------------------------------------------------------------------

resource "aws_subnet" "flat" {
  count = local.baseline ? 1 : 0

  vpc_id                  = aws_vpc.institution.id
  cidr_block              = var.flat_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = merge(local.tags, { Name = "${var.name}-flat" })
}

resource "aws_route_table" "flat" {
  count = local.baseline ? 1 : 0

  vpc_id = aws_vpc.institution.id

  tags = merge(local.tags, { Name = "${var.name}-flat" })
}

resource "aws_route_table_association" "flat" {
  count = local.baseline ? 1 : 0

  subnet_id      = aws_subnet.flat[0].id
  route_table_id = aws_route_table.flat[0].id
}

resource "aws_route" "flat_to_vendor" {
  count = local.baseline ? 1 : 0

  route_table_id            = aws_route_table.flat[0].id
  destination_cidr_block    = var.vendor_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vendor.id
}

resource "aws_security_group" "flat" {
  count = local.baseline ? 1 : 0

  name        = "${var.name}-flat"
  description = "Baseline flat network: broad access, as found before adoption"
  vpc_id      = aws_vpc.institution.id

  tags = merge(local.tags, { Name = "${var.name}-flat" })
}

resource "aws_vpc_security_group_ingress_rule" "flat_from_institution" {
  count = local.baseline ? 1 : 0

  security_group_id = aws_security_group.flat[0].id
  cidr_ipv4         = var.institution_vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 0
  to_port           = 65535
  description       = "Baseline: any TCP port from the institution network"

  tags = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "flat_from_vendor" {
  count = local.baseline ? 1 : 0

  security_group_id = aws_security_group.flat[0].id
  cidr_ipv4         = var.vendor_vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 0
  to_port           = 65535
  description       = "Baseline: any TCP port from the vendor connection"

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "flat_to_institution" {
  count = local.baseline ? 1 : 0

  security_group_id = aws_security_group.flat[0].id
  cidr_ipv4         = var.institution_vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 0
  to_port           = 65535
  description       = "Baseline: any TCP port to the institution network"

  tags = local.tags
}

resource "aws_vpc_security_group_egress_rule" "flat_to_vendor" {
  count = local.baseline ? 1 : 0

  security_group_id = aws_security_group.flat[0].id
  cidr_ipv4         = var.vendor_vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 0
  to_port           = 65535
  description       = "Baseline: any TCP port to the vendor connection"

  tags = local.tags
}

# Synthetic test data, destroyed after each test day. CloudWatch Logs default
# encryption applies; a customer managed KMS key is not used here.
# trivy:ignore:AWS-0017
resource "aws_cloudwatch_log_group" "flat_flow_logs" {
  count = local.baseline ? 1 : 0

  name              = "/${var.name}/baseline-flow-logs"
  retention_in_days = var.flow_log_retention_days

  tags = local.tags
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "flat_flow_logs_assume" {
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

resource "aws_iam_role" "flat_flow_logs" {
  count = local.baseline ? 1 : 0

  name               = "${var.name}-baseline-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flat_flow_logs_assume.json

  tags = local.tags
}

resource "aws_iam_role_policy" "flat_flow_logs" {
  count = local.baseline ? 1 : 0

  name = "${var.name}-baseline-flow-logs-write"
  role = aws_iam_role.flat_flow_logs[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"]
      Resource = "${aws_cloudwatch_log_group.flat_flow_logs[0].arn}:*"
    }]
  })
}

resource "aws_flow_log" "flat" {
  count = local.baseline ? 1 : 0

  subnet_id                = aws_subnet.flat[0].id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flat_flow_logs[0].arn
  iam_role_arn             = aws_iam_role.flat_flow_logs[0].arn
  max_aggregation_interval = 60

  tags = merge(local.tags, { Name = "${var.name}-flat" })
}

# ---------------------------------------------------------------------------
# Test instrumentation (baseline stage only): AWS Systems Manager endpoints in
# the flat subnet, so that test T7 reaches the payment application and data
# service through the same path in both stages. They add no route and no
# vendor access.
# ---------------------------------------------------------------------------

resource "aws_security_group" "flat_endpoints" {
  count = local.baseline ? 1 : 0

  name        = "${var.name}-flat-endpoints"
  description = "Baseline test instrumentation: Systems Manager endpoints, HTTPS from the flat subnet only"
  vpc_id      = aws_vpc.institution.id

  tags = merge(local.tags, { Name = "${var.name}-flat-endpoints" })
}

resource "aws_vpc_security_group_ingress_rule" "flat_endpoints_https" {
  count = local.baseline ? 1 : 0

  security_group_id = aws_security_group.flat_endpoints[0].id
  cidr_ipv4         = var.flat_subnet_cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "HTTPS from the flat subnet to the Systems Manager endpoints"

  tags = local.tags
}

data "aws_vpc_endpoint_service" "flat" {
  for_each = local.baseline ? toset(["ssm", "ssmmessages", "ec2messages"]) : toset([])

  service      = each.value
  service_type = "Interface"
}

resource "aws_vpc_endpoint" "flat" {
  for_each = local.baseline ? toset(["ssm", "ssmmessages", "ec2messages"]) : toset([])

  vpc_id              = aws_vpc.institution.id
  service_name        = data.aws_vpc_endpoint_service.flat[each.value].service_name
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.flat[0].id]
  security_group_ids  = [aws_security_group.flat_endpoints[0].id]
  private_dns_enabled = true

  tags = merge(local.tags, { Name = "${var.name}-flat-${each.value}" })
}
