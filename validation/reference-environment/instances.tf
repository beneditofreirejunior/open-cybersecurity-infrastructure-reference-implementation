# ---------------------------------------------------------------------------
# Synthetic workloads. Every instance runs Amazon Linux 2023 on ARM, requires
# IMDSv2, and has an encrypted root volume. The services use only software
# that ships with the operating system, so no package installation is needed.
# ---------------------------------------------------------------------------

data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

data "aws_partition" "current" {}

data "aws_iam_policy_document" "instance_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# Lets the workloads be reached through AWS Systems Manager, so no SSH port
# or key pair is needed anywhere in the environment.
resource "aws_iam_role" "instance" {
  name               = "${var.name}-instance"
  assume_role_policy = data.aws_iam_policy_document.instance_assume.json

  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "instance_ssm" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "instance" {
  name = "${var.name}-instance"
  role = aws_iam_role.instance.name

  tags = local.tags
}

locals {
  ami_id = data.aws_ssm_parameter.al2023_arm64.insecure_value

  workload_subnet_cidr = local.adoption ? { app = var.app_subnet_cidr, data = var.data_subnet_cidr } : { app = var.flat_subnet_cidr, data = var.flat_subnet_cidr }
  workload_subnet_id   = local.adoption ? { app = module.enclave[0].subnet_ids["app"], data = module.enclave[0].subnet_ids["data"] } : { app = aws_subnet.flat[0].id, data = aws_subnet.flat[0].id }
  workload_sg_ids      = local.adoption ? { app = [module.enclave[0].security_group_ids["app"]], data = [module.enclave[0].security_group_ids["data"]] } : { app = [aws_security_group.flat[0].id], data = [aws_security_group.flat[0].id] }

  # The server hardening profile is applied at boot in the adoption stage only.
  hardening_script = local.adoption ? file("${path.module}/files/harden-al2023.sh") : ""

  app_private_ip  = cidrhost(local.workload_subnet_cidr["app"], 20)
  data_private_ip = cidrhost(local.workload_subnet_cidr["data"], 30)
}

resource "aws_instance" "app" {
  ami                         = local.ami_id
  instance_type               = var.instance_type
  subnet_id                   = local.workload_subnet_id["app"]
  private_ip                  = local.app_private_ip
  vpc_security_group_ids      = local.workload_sg_ids["app"]
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/templates/service.sh.tftpl", {
    service_user     = "ocirapp"
    service_name     = "ocir-app"
    description      = "Synthetic payment application"
    port             = var.app_port
    hardening_script = local.hardening_script
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = merge(local.tags, { Name = "${var.name}-app", Role = "payment-application" })
}

resource "aws_instance" "data" {
  ami                         = local.ami_id
  instance_type               = var.instance_type
  subnet_id                   = local.workload_subnet_id["data"]
  private_ip                  = local.data_private_ip
  vpc_security_group_ids      = local.workload_sg_ids["data"]
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/templates/service.sh.tftpl", {
    service_user     = "ocirdata"
    service_name     = "ocir-data"
    description      = "Synthetic data service"
    port             = var.data_port
    hardening_script = local.hardening_script
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = merge(local.tags, { Name = "${var.name}-data", Role = "data-service" })
}

# Mutual TLS proxy in the integration boundary (adoption stage only). It is
# configured at boot and has no shell access path.
resource "aws_instance" "proxy" {
  count = local.adoption ? 1 : 0

  ami                         = local.ami_id
  instance_type               = var.instance_type
  subnet_id                   = module.integration_boundary[0].boundary_subnet_id
  private_ip                  = local.proxy_private_ip
  vpc_security_group_ids      = [module.integration_boundary[0].boundary_security_group_id]
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/templates/proxy.sh.tftpl", {
    ca_cert       = tls_self_signed_cert.ca.cert_pem
    server_cert   = tls_locally_signed_cert.proxy.cert_pem
    server_key    = tls_private_key.proxy.private_key_pem
    proxy_script  = file("${path.module}/files/mtls_proxy.py")
    listen_port   = var.boundary_port
    upstream_host = local.app_private_ip
    upstream_port = var.app_port
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = merge(local.tags, { Name = "${var.name}-boundary-proxy", Role = "integration-boundary-proxy" })
}

# Simulated vendor workload. It holds the vendor client certificate and an
# untrusted certificate used to show that the boundary refuses other issuers.
resource "aws_instance" "vendor" {
  ami                         = local.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.vendor.id
  private_ip                  = cidrhost(var.vendor_subnet_cidr, 10)
  vpc_security_group_ids      = [aws_security_group.vendor.id]
  iam_instance_profile        = aws_iam_instance_profile.instance.name
  associate_public_ip_address = true
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/templates/vendor.sh.tftpl", {
    ca_cert               = tls_self_signed_cert.ca.cert_pem
    client_cert           = tls_locally_signed_cert.vendor_client.cert_pem
    client_key            = tls_private_key.vendor_client.private_key_pem
    untrusted_client_cert = tls_self_signed_cert.untrusted_client.cert_pem
    untrusted_client_key  = tls_private_key.untrusted_client.private_key_pem
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = merge(local.tags, { Name = "${var.name}-vendor", Role = "simulated-vendor" })
}
