# ---------------------------------------------------------------------------
# Adoption stage: the Network Segmentation and Integration Boundary Modules
# applied to the synthetic institution.
# ---------------------------------------------------------------------------

module "enclave" {
  source = "../../modules/network-segmentation/terraform/enclave"
  count  = local.adoption ? 1 : 0

  name   = var.name
  vpc_id = aws_vpc.institution.id

  tiers = {
    app = {
      cidr              = var.app_subnet_cidr
      availability_zone = var.availability_zone
    }
    data = {
      cidr              = var.data_subnet_cidr
      availability_zone = var.availability_zone
    }
  }

  allowed_flows = [
    {
      description      = "Payment application to the synthetic data service"
      source_tier      = "app"
      destination_tier = "data"
      protocol         = "tcp"
      port             = var.data_port
    },
  ]

  external_ingress = [
    {
      description      = "Integration boundary proxy to the payment application"
      destination_tier = "app"
      source_cidr      = var.boundary_subnet_cidr
      protocol         = "tcp"
      port             = var.app_port
    },
  ]

  flow_log_retention_days = var.flow_log_retention_days
  tags                    = local.tags
}

module "integration_boundary" {
  source = "../../modules/network-segmentation/terraform/integration-boundary"
  count  = local.adoption ? 1 : 0

  name   = var.name
  vpc_id = aws_vpc.institution.id

  boundary_subnet = {
    cidr              = var.boundary_subnet_cidr
    availability_zone = var.availability_zone
  }

  vendor_connections = [
    {
      name            = "simulated-vendor"
      vendor_cidr     = var.vendor_vpc_cidr
      connection_type = "peering"
      connection_id   = aws_vpc_peering_connection.vendor.id
      allowed_ports   = [var.boundary_port]
    },
  ]

  enclave_targets = [
    {
      description       = "Payment application"
      security_group_id = module.enclave[0].security_group_ids["app"]
      cidr              = var.app_subnet_cidr
      port              = var.app_port
    },
  ]

  flow_log_retention_days = var.flow_log_retention_days
  tags                    = local.tags
}
