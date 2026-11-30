output "subnet_ids" {
  description = "Subnet ID of each tier."
  value       = { for tier, subnet in aws_subnet.tier : tier => subnet.id }
}

output "security_group_ids" {
  description = "Security group ID of each tier."
  value       = { for tier, group in aws_security_group.tier : tier => group.id }
}

output "route_table_ids" {
  description = "Route table ID of each tier."
  value       = { for tier, table in aws_route_table.tier : tier => table.id }
}

output "network_acl_ids" {
  description = "Network ACL ID of each tier."
  value       = { for tier, acl in aws_network_acl.tier : tier => acl.id }
}

output "endpoint_security_group_id" {
  description = "Security group ID of the interface endpoints, or null when no interface endpoint is created."
  value       = local.endpoints_enabled ? aws_security_group.endpoints[0].id : null
}

output "flow_log_group_name" {
  description = "Name of the CloudWatch Logs group that receives the enclave flow logs."
  value       = aws_cloudwatch_log_group.flow_logs.name
}

output "allowed_flows" {
  description = "Human-readable list of every path open into or inside the enclave, so that reviewers and assessors can see exactly which paths are allowed."
  value = concat(
    [for flow in var.allowed_flows : "${flow.source_tier} -> ${flow.destination_tier} ${upper(flow.protocol)}/${flow.port}: ${flow.description}"],
    [for entry in var.external_ingress : "${entry.source_cidr} -> ${entry.destination_tier} ${upper(entry.protocol)}/${entry.port}: ${entry.description}"],
  )
}
