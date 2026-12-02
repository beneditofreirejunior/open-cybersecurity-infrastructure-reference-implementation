# Parameter Guide

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0.
  - The defaults described here match the module code of this version.

This guide explains every input of the `enclave` and `integration-boundary` modules: its default, when to change it, and what changes when you do. Both modules work with OpenTofu and Terraform and attach to an existing VPC, so they can be used to build a new environment or to retrofit an existing one.

## Before you start

- The VPC must have DNS support and DNS hostnames enabled, or the private DNS names of the interface endpoints will not resolve.
- Plan non-overlapping CIDR blocks for the boundary subnet and each enclave tier.
- Create the vendor connection (VPC peering, VPN, Direct Connect, or transit gateway attachment) outside the modules, and pass its identifier to the `integration-boundary` module.
- Decide the log retention required by your policy before the first deployment (see `flow_log_retention_days`).

## Module `enclave`

Creates, for each tier: a subnet, a route table without any internet route, a network ACL, a deny-by-default security group, and VPC Flow Logs. It also creates the private endpoints the workloads need.

| Input | Default | When to change | Effect of the change |
|---|---|---|---|
| `name` | required | Always set. Use a short prefix that is unique in the account and region | Prefix of every resource name, of the flow log group (`/<name>/flow-logs`), and of the IAM role |
| `vpc_id` | required | Always set | VPC where the enclave subnets are created |
| `tiers` | required | Define one entry per tier, for example `app` and `data`, each with `cidr` and `availability_zone` | Adding a tier creates its subnet, route table, network ACL, security group, and flow log. Changing a tier CIDR replaces its subnet and everything inside it |
| `allowed_flows` | `[]` | List every flow needed between tiers, with `source_tier`, `destination_tier`, `protocol` (`tcp` or `udp`), `port`, and a `description` of the business need | Each entry opens the security group and network ACL rules in both directions. Anything not listed stays denied |
| `external_ingress` | `[]` | List traffic from outside the enclave, such as the integration boundary subnet, with `destination_tier`, `source_cidr`, `protocol`, `port`, and `description` | Opens the destination tier network ACL for that source. The matching security group rule is created by the caller, for example by the `integration-boundary` module through `enclave_targets` |
| `interface_endpoints` | `["ssm", "ssmmessages", "ec2messages", "logs"]` | Add the AWS services your workloads call. Remove services you do not use | Each service creates one interface endpoint in the `endpoint_tier` subnet, billed per hour. An empty list removes all interface endpoints and their security group |
| `endpoint_tier` | `"app"` | When the endpoints should live in a different tier | Subnet that hosts the interface endpoints. Every tier may reach them on HTTPS |
| `enable_s3_gateway_endpoint` | `true` | Set to `false` if no workload needs S3, including operating system package repositories hosted on S3 | Creates a free S3 gateway endpoint on the enclave route tables, and the security group and network ACL entries for HTTPS to S3 |
| `flow_log_retention_days` | `90` | Set to the period required by your policy. For PCI DSS scope, requirement 10.5.1 asks for at least 12 months of history, so use `365` or more, or export the logs to longer-term storage | Retention of the flow log group. Older records are deleted by CloudWatch Logs |
| `flow_log_kms_key_arn` | `null` | When your policy requires a customer managed key for logs | Encrypts the log group with that key. The key policy must allow the CloudWatch Logs service in the region |
| `flow_log_max_aggregation_interval` | `60` | Use `600` to reduce the number of records when near-real-time visibility is not needed | Maximum time, in seconds, before a flow is written as a record. Shorter intervals make denied attempts visible sooner |
| `tags` | `{}` | Add your institution's tagging standard | Tags added to every resource of the module |

### Outputs

| Output | Use |
|---|---|
| `subnet_ids` | Place workloads in their tier |
| `security_group_ids` | Attach the tier security group to workloads. Pass the target tier group to `integration-boundary` |
| `route_table_ids`, `network_acl_ids` | Review and audit |
| `endpoint_security_group_id` | Review and audit |
| `flow_log_group_name` | Query the enclave flow logs |
| `allowed_flows` | Human-readable list of every open path into and inside the enclave, for reviewers and assessors |

## Module `integration-boundary`

Creates the subnet where vendor connections terminate, its route back to each vendor, a network ACL and security group that accept only the listed vendor ports, the rule that lets the boundary reach each enclave target, and VPC Flow Logs.

| Input | Default | When to change | Effect of the change |
|---|---|---|---|
| `name` | required | Always set | Prefix of every resource name, of the flow log group (`/<name>/boundary-flow-logs`), and of the IAM role |
| `vpc_id` | required | Always set, using the same VPC as the enclave | VPC where the boundary subnet is created |
| `boundary_subnet` | required | Set `cidr` and `availability_zone` | Changing the CIDR replaces the subnet and the workloads in it |
| `vendor_connections` | required | One entry per vendor: `name`, `vendor_cidr`, `connection_type`, `connection_id`, `allowed_ports` | Each entry adds the route back to the vendor and opens only the listed ports from the vendor range. Removing an entry closes that vendor's access |
| `vendor_connections.connection_type` | none | `peering` for VPC peering (`pcx-` identifier), `vpn` or `dx` for a virtual private gateway (`vgw-` identifier), `tgw` for a transit gateway (`tgw-` identifier) | Selects how the return route to the vendor is built |
| `enclave_targets` | `[]` | One entry per enclave destination the boundary workload must reach: `description`, `security_group_id`, `cidr`, `port` | Adds an ingress rule to the target security group that accepts only the boundary security group, and the matching boundary egress and network ACL entries. List the same path in the enclave `external_ingress` |
| `flow_log_retention_days` | `90` | Same guidance as in the `enclave` module | Retention of the boundary flow log group |
| `flow_log_kms_key_arn` | `null` | Same guidance as in the `enclave` module | Encrypts the boundary log group with that key |
| `flow_log_max_aggregation_interval` | `60` | Same guidance as in the `enclave` module | Maximum time before a flow is written as a record |
| `tags` | `{}` | Add your institution's tagging standard | Tags added to every resource of the module |

### Outputs

| Output | Use |
|---|---|
| `boundary_subnet_id` | Place the workload that terminates vendor connections |
| `boundary_security_group_id` | Attach to that workload |
| `route_table_id`, `network_acl_id` | Review and audit |
| `flow_log_group_name` | Query the boundary flow logs |
| `vendor_flows` | Human-readable list of every path opened by the boundary |

## Connection variations

The reference environment uses VPC peering. The same modules apply to other connection types:

| Connection | How to use the modules |
|---|---|
| VPC peering | `connection_type = "peering"` with the peering connection ID |
| Site-to-site VPN | Terminate the VPN on a virtual private gateway attached to the VPC. Then set `connection_type = "vpn"` with the gateway ID |
| Direct Connect | Use a virtual private gateway or a transit gateway association. Then set `connection_type = "dx"` or `"tgw"` with the gateway ID |
| Transit gateway | `connection_type = "tgw"` with the transit gateway ID |
| AWS PrivateLink | Not a routed connection, so it is outside the scope of version 1.0. The vendor reaches a single endpoint service, and no return route is needed. The boundary security group and network ACL guidance still applies to the subnet that hosts the endpoint |

## Baseline conditions and parameters

| Baseline condition | Parameters involved |
|---|---|
| TPB-NET-02 | `vendor_connections.allowed_ports` |
| TPB-NET-03 | `allowed_flows.description`, `external_ingress.description`, `enclave_targets.description`, and the outputs `allowed_flows` and `vendor_flows` |
| TPB-NET-04 | `tiers`, `interface_endpoints`, `enable_s3_gateway_endpoint` |
| TPB-LOG-01 | `flow_log_max_aggregation_interval` |
| TPB-LOG-03 | `flow_log_retention_days`, `flow_log_kms_key_arn` |
