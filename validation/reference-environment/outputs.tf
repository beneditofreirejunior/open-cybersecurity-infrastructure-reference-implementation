output "stage" {
  description = "Current validation stage."
  value       = var.stage
}

output "instance_ids" {
  description = "Instance IDs of the synthetic workloads, used to run the validation tests through AWS Systems Manager."
  value = {
    vendor = aws_instance.vendor.id
    app    = aws_instance.app.id
    data   = aws_instance.data.id
    proxy  = local.adoption ? aws_instance.proxy[0].id : null
  }
}

output "private_ips" {
  description = "Private IP addresses of the synthetic workloads."
  value = {
    vendor = aws_instance.vendor.private_ip
    app    = aws_instance.app.private_ip
    data   = aws_instance.data.private_ip
    proxy  = local.adoption ? aws_instance.proxy[0].private_ip : null
  }
}

output "service_ports" {
  description = "TCP ports of the synthetic services and of the integration boundary, used by the network validation tests."
  value = {
    app      = var.app_port
    data     = var.data_port
    boundary = var.boundary_port
  }
}

output "flow_log_groups" {
  description = "CloudWatch Logs groups that receive the flow logs of the current stage."
  value = local.adoption ? {
    enclave  = module.enclave[0].flow_log_group_name
    boundary = module.integration_boundary[0].flow_log_group_name
    } : {
    baseline = aws_cloudwatch_log_group.flat_flow_logs[0].name
  }
}

output "security_group_ids" {
  description = "Security groups of the current stage. In the adoption stage, the drift test T5 compares the rules of the enclave and boundary groups in AWS with the rules in the state."
  value = local.adoption ? {
    app       = module.enclave[0].security_group_ids["app"]
    data      = module.enclave[0].security_group_ids["data"]
    endpoints = module.enclave[0].endpoint_security_group_id
    boundary  = module.integration_boundary[0].boundary_security_group_id
    } : {
    flat           = aws_security_group.flat[0].id
    flat_endpoints = aws_security_group.flat_endpoints[0].id
  }
}

output "vendor_cidr" {
  description = "CIDR block of the simulated vendor network."
  value       = var.vendor_vpc_cidr
}

output "allowed_flows" {
  description = "Paths open into or inside the enclave (adoption stage)."
  value       = local.adoption ? module.enclave[0].allowed_flows : []
}

output "vendor_flows" {
  description = "Paths opened by the integration boundary (adoption stage)."
  value       = local.adoption ? module.integration_boundary[0].vendor_flows : []
}

output "vendor_certificate" {
  description = "Subject, issuer and validity of the client certificate that the integration boundary accepts from the simulated vendor (adoption stage). It holds no key."
  value = local.adoption ? {
    subject     = tls_cert_request.vendor_client.subject[0].common_name
    issuer      = tls_self_signed_cert.ca.subject[0].common_name
    valid_from  = tls_locally_signed_cert.vendor_client.validity_start_time
    valid_until = tls_locally_signed_cert.vendor_client.validity_end_time
  } : null
}
