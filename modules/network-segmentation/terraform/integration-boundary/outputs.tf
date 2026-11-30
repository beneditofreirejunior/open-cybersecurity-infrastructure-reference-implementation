output "boundary_subnet_id" {
  description = "ID of the boundary subnet."
  value       = aws_subnet.boundary.id
}

output "boundary_security_group_id" {
  description = "ID of the boundary security group. Attach it to the workloads that terminate vendor connections."
  value       = aws_security_group.boundary.id
}

output "route_table_id" {
  description = "ID of the boundary route table."
  value       = aws_route_table.boundary.id
}

output "network_acl_id" {
  description = "ID of the boundary network ACL."
  value       = aws_network_acl.boundary.id
}

output "flow_log_group_name" {
  description = "Name of the CloudWatch Logs group that receives the boundary flow logs."
  value       = aws_cloudwatch_log_group.flow_logs.name
}

output "vendor_flows" {
  description = "Human-readable list of every path opened by the boundary, from each vendor to the boundary and from the boundary to the enclave."
  value = concat(
    [for entry in local.vendor_ports : "vendor ${entry.name} (${entry.vendor_cidr}) -> boundary TCP/${entry.port}"],
    [for target in var.enclave_targets : "boundary -> ${target.cidr} TCP/${target.port}: ${target.description}"],
  )
}
