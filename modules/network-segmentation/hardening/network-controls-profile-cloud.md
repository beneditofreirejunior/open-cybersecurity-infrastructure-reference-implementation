# Network Controls Hardening Profile: Cloud Enclave

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0.
  - Each control names the code that implements it and the test that exercises it in the reference environment.

## Objective

In a cloud environment, the network devices of an enclave are its security groups, network ACLs, route tables, endpoints, and flow logs. This profile defines how those controls are configured before an environment enters production.

Each control has a fixed identifier, the way the modules implement it, the way to check it, and the public standards it supports. Where a control also supports a condition of the [Third-Party Integration Baseline](../baseline/third-party-integration-baseline.md), that condition is listed.

Requirement numbers refer to PCI DSS v4.0.1, and subcategory identifiers refer to the NIST Cybersecurity Framework (CSF) 2.0.

## Controls

### NCP-01: Security groups deny by default

- Control: Each enclave tier has its own security group. Only the flows declared in code are allowed, in both directions. The default allow-all egress rule is removed.
- Implemented by: `enclave` module (`allowed_flows`, one security group per tier).
- Check: The rules of each tier security group match the `allowed_flows` output. Tests T2 and T3 show denied traffic as REJECT. In test T4, an internet attempt gets no answer and leaves no flow log record.
- Baseline conditions: TPB-NET-02, TPB-NET-04.
- Sources: PCI DSS 1.3.1, 1.3.2 and NIST CSF PR.IR-01.

### NCP-02: The default security group has no rules

- Control: The default security group of the VPC keeps no rule, so no workload can use it to gain access.
- Implemented by: Reference environment (`aws_default_security_group` without rules).
- Check: The default security group lists no inbound and no outbound rule.
- Sources: PCI DSS 1.2.1 and NIST CSF PR.PS-01.

### NCP-03: Network ACLs as a subnet guardrail

- Control: Each tier and the boundary have their own network ACL. It allows only the declared ports and the return traffic on ephemeral ports.
  - Everything else is denied at the subnet edge, under the security groups.
  - The return rules allow TCP ports 1024 to 65535 from the whole VPC and, with the S3 gateway endpoint, from any address. A service on a port in that range, such as 5432 or 8080, is protected at the subnet edge only by its security group and by the routes. The network ACL is a second layer only for ports below 1024.
- Implemented by: `enclave` and `integration-boundary` modules.
- Check: The entries of each network ACL match the declared flows, vendor ports, and enclave targets.
- Sources: PCI DSS 1.2.1, 1.3.1 and NIST CSF PR.IR-01.

### NCP-04: No internet route in the enclave

- Control: Enclave route tables keep only the local route and, when enabled, the S3 gateway endpoint route. There is no internet gateway or NAT route.
- Implemented by: `enclave` module (one route table per tier).
- Check: The enclave route tables list no `0.0.0.0/0` route. In test T4, an internet attempt from the enclave gets no answer and leaves no flow log record, so the test saves the egress rules of the instance and the routes of its subnet as evidence.
- Baseline conditions: TPB-NET-04.
- Sources: PCI DSS 1.3.2, 1.4.1 and NIST CSF PR.IR-01.

### NCP-05: Vendor routes exist only in the boundary

- Control: The route back to each vendor exists only in the boundary route table. Enclave route tables have no vendor route.
- Implemented by: `integration-boundary` module (`vendor_connections`).
- Check: Only the boundary route table lists the vendor ranges. Test T2 shows a direct vendor attempt into the enclave as REJECT.
- Baseline conditions: TPB-NET-01.
- Sources: PCI DSS 1.3.1, 1.4.2 and NIST CSF PR.IR-01.

### NCP-06: No public addresses in the enclave or the boundary

- Control: Enclave and boundary subnets do not assign public IP addresses, so their workloads cannot be reached directly from the internet.
- Implemented by: `enclave` and `integration-boundary` modules (`map_public_ip_on_launch = false`).
- Check: No workload in the enclave or the boundary has a public IP address.
- Sources: PCI DSS 1.4.4 and NIST CSF PR.IR-01.

### NCP-07: Private endpoints for cloud services

- Control: Workloads reach the cloud services they need through private endpoints, over HTTPS, and only from the enclave tiers.
- Implemented by: `enclave` module (`interface_endpoints`, `enable_s3_gateway_endpoint`).
- Check: The endpoint security group accepts HTTPS only from the tier security groups.
- Baseline conditions: TPB-NET-04.
- Sources: PCI DSS 1.3.2 and NIST CSF PR.IR-01.

### NCP-08: Every rule states its business need

- Control: Every security group rule carries a description of the business need behind it.
- Implemented by: `enclave` and `integration-boundary` modules (descriptions taken from the declared flows and targets).
- Check: No rule of the enclave and boundary security groups has an empty description.
- Baseline conditions: TPB-NET-03.
- Sources: PCI DSS 1.2.5 and NIST CSF ID.AM-03.

### NCP-09: Flow logs on every subnet

- Control: Accepted and rejected traffic is logged on every enclave and boundary subnet, with an aggregation interval of 60 seconds.
- Implemented by: `enclave` and `integration-boundary` modules (VPC Flow Logs, traffic type ALL).
- Check: Each subnet has an active flow log. Tests T1 to T3 find the expected ACCEPT and REJECT records.
- Baseline conditions: TPB-LOG-01.
- Sources: PCI DSS 10.2.1, 10.2.2 and NIST CSF PR.PS-04, DE.CM-01.

### NCP-10: Log retention and encryption set in code

- Control: The retention of the flow log groups follows the institution's policy, and a customer managed key can be set when the policy requires it.
- Implemented by: `enclave` and `integration-boundary` modules (`flow_log_retention_days`, `flow_log_kms_key_arn`).
- Check: The retention of each log group matches the policy.
- Baseline conditions: TPB-LOG-03.
- Sources: PCI DSS 10.3.2, 10.5.1 and NIST CSF PR.PS-04.

### NCP-11: Configuration kept in code and checked for drift

- Control: Every network control above is kept in code. At defined intervals, the deployed environment is compared with the code, and any drift is corrected.
  - A plan reports a change to, or the removal of, any rule, entry, or route that the code manages.
  - A plan does not report an object created outside the code, because that object is not in the state. For security group rules, a comparison of the rules in AWS with the rule IDs in the state finds them.
  - Network ACL entries and routes created outside the code are not compared in version 1.0.
- Implemented by: The modules themselves, with OpenTofu or Terraform. The rule comparison is part of test T5 ([run-t5.sh](../../../validation/tests/run-t5.sh)).
- Check: The plan reports no change, and every security group rule of the enclave and the boundary is in the state. Test T5 changes a managed rule and creates a rule outside the code by hand, then records the detection and the correction of each.
- Baseline conditions: TPB-NET-05.
- Sources: PCI DSS 1.2.2, 1.2.7 and NIST CSF PR.PS-01.

## Sources

- PCI Security Standards Council. *Payment Card Industry Data Security Standard, version 4.0.1.*
- National Institute of Standards and Technology. *The NIST Cybersecurity Framework (CSF) 2.0*, NIST CSWP 29, 2024.
