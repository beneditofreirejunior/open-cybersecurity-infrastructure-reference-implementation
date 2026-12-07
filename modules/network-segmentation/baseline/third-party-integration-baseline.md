# Third-Party Integration Baseline

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0. A machine-readable copy of this baseline is stored in the file [third-party-integration-baseline.yaml](third-party-integration-baseline.yaml).
  - The files have the same condition identifiers.

## Objective

This baseline defines the conditions that every vendor connection must meet before accessing a transaction enclave.

It applies during onboarding, before the connection is enabled, and again during each scheduled review. Each condition is recorded in the [integration onboarding checklist](../checklists/integration-onboarding-checklist.md).

The conditions are grouped into three areas: authentication, network, and logging. Each condition includes a fixed identifier, the verification method, the expected evidence, and the public standards to which it refers.

The requirement numbers refer to the PCI DSS v4.0.1 standard, and the subcategory identifiers refer to the NIST Cybersecurity Framework (CSF) 2.0. The text of these standards is not reproduced here. Please refer to the official documents.

The baseline covers the technical aspects of a connection. It complements, but does not replace, the management of third-party service providers described in PCI DSS requirement 12.8 (inventory of service providers, written contracts, due diligence, and annual monitoring of their compliance status).

## How to read each condition

| Field | Meaning |
|---|---|
| Condition | What must be true for the vendor connection |
| Verification | How a practitioner confirms the condition |
| Evidence | What is kept as proof of the verification |
| Implemented by | Where the modules enforce the condition, when they do |
| Sources | Related PCI DSS v4.0.1 requirements and NIST CSF 2.0 subcategories |

## Authentication

### TPB-AUTH-01: Unique credential per vendor connection

- Condition: Each vendor connection authenticates with a credential issued only to that vendor. Credentials are never shared between vendors or with internal users.
- Verification: Compare the credential identity presented by the vendor (for example, the certificate subject) with the vendor inventory.
- Evidence: Credential identity, issue date, and the vendor it belongs to.
- Implemented by: Operating procedure.
  - In the reference environment, the simulated vendor has its own client certificate.
- Sources: PCI DSS 8.2.1, 8.2.2 and NIST CSF PR.AA-01.

### TPB-AUTH-02: Mutual TLS for machine-to-machine connections

- Condition: Automated vendor connections use mutual TLS with certificates issued by a certificate authority controlled by the institution. The boundary rejects certificates from any other issuer and connections without a certificate.
- Verification: A connection is attempted without a certificate, with a certificate from another issuer, and with the issued certificate. Only the last one is accepted.
- Evidence: Boundary log entries for the accepted and rejected handshakes.
- Implemented by: The workload that terminates the connection in the integration boundary.
  - In the reference environment, the boundary proxy.
- Sources: PCI DSS 4.2.1, 8.3.1 and NIST CSF PR.AA-03, PR.DS-02.

### TPB-AUTH-03: Interactive vendor access only when needed, with multi-factor authentication

- Condition: Interactive access by vendor personnel, such as remote support, requires multi-factor authentication, is enabled only for the period needed, and is monitored while active.
- Verification: Review the access approval, the activation and deactivation times, and the multi-factor configuration.
- Evidence: Access request and approval, activation window, and session records.
- Implemented by: Operating procedure.
  - The reference environment has no interactive vendor access, so this condition is documented but not exercised there.
- Sources: PCI DSS 8.2.7, 8.4.3 and NIST CSF PR.AA-03.

### TPB-AUTH-04: Defined validity and revocation of vendor credentials

- Condition: Vendor credentials have a defined validity period, are rotated before expiry, and are revoked when the vendor is offboarded or the connection is retired.
- Verification: Check the expiry date of the active credential and confirm that retired credentials no longer authenticate.
- Evidence: Credential expiry date, rotation record, and revocation record at offboarding.
- Implemented by: Operating procedure.
  - In the reference environment, certificates expire after a configurable number of hours.
- Sources: PCI DSS 8.2.6, 8.6.3 and NIST CSF PR.AA-01.

## Network

### TPB-NET-01: Vendor connections terminate in the integration boundary

- Condition: Every vendor connection terminates in a dedicated integration boundary and never directly in the enclave.
- Verification: From the vendor side, attempt to reach an enclave address directly. The attempt is denied.
- Evidence: Flow log REJECT record for the direct attempt.
- Implemented by:
  - `integration-boundary` module: boundary subnet and route back to the vendor.
  - `enclave` module: enclave route tables without vendor routes.
- Sources: PCI DSS 1.3.1, 1.4.1, 1.4.2 and NIST CSF PR.IR-01.

### TPB-NET-02: Only listed destinations and ports are allowed

- Condition: For each vendor, only the explicitly listed destination and ports are allowed. All other traffic is denied.
- Verification: Connect on an allowed port (accepted) and on a port that is not listed (denied).
- Evidence: Flow log ACCEPT and REJECT records for the two attempts.
- Implemented by: `integration-boundary` module (`vendor_connections.allowed_ports`, network ACL, and security group).
- Sources: PCI DSS 1.2.1, 1.3.1 and NIST CSF PR.IR-01.

### TPB-NET-03: Every allowed path is documented with its business need

- Condition: Every path open from a vendor to the boundary, and from the boundary into the enclave, is declared in code with a description of its business need.
- Verification: Read the list of open paths produced by the modules and confirm that each has an approved description.
- Evidence: The `vendor_flows` and `allowed_flows` outputs at the time of review.
- Implemented by:
  - `integration-boundary` module: `vendor_flows` output.
  - `enclave` module: `allowed_flows` output.
- Sources: PCI DSS 1.2.5 and NIST CSF ID.AM-03.

### TPB-NET-04: No direct internet path from the enclave

- Condition: The enclave has no route to the internet. Outbound traffic is limited to the destinations the workloads need, such as private endpoints for cloud services.
- Verification: From an enclave workload, attempt to reach an internet address. The attempt is denied.
- Evidence: The failed attempt, the egress rules of the workload, and the enclave route tables. Traffic with no egress rule and no route can leave no flow log record, so the flow log is not the evidence for this condition.
- Implemented by: `enclave` module (route tables with only the local route, deny-by-default security groups, and private endpoints).
- Sources: PCI DSS 1.3.2, 1.4.1 and NIST CSF PR.IR-01.

### TPB-NET-05: Network controls are kept in code and checked for drift

- Condition: The network controls of the boundary and the enclave are kept in code. At defined intervals, the deployed configuration is compared with the code, and any deviation is corrected and recorded.
- Verification: Run a plan against the deployed environment, and compare the security group rules in the environment with the rule IDs in the state.
  - The plan reports a change to, or the removal of, a rule that the code manages.
  - A rule created outside the code is not in the state, so the plan does not report it. The rule comparison finds it.
  - No change in the plan and no rule outside the state means there is no drift. Anything reported is a deviation to correct.
- Evidence: Plan output, the rule comparison, the time the deviation was detected, and the time it was closed.
- Implemented by: The modules themselves, compared with the deployed environment by OpenTofu or Terraform. The rule comparison is part of test T5 ([run-t5.sh](../../../validation/tests/run-t5.sh)).
- Sources: PCI DSS 1.2.2, 1.2.7 and NIST CSF PR.PS-01.

### TPB-NET-06: Segmentation is tested at defined intervals

- Condition: The segmentation between the vendor, the boundary, and the enclave is tested at defined intervals and after significant changes.
- Verification: Run the denial tests of TPB-NET-01, TPB-NET-02, and TPB-NET-04, and include segmentation in the institution's periodic penetration test.
- Evidence: Test results with date and tester.
- Implemented by: Operating procedure. The validation tests of this repository exercise the conditions in a synthetic environment.
  - They do not replace the segmentation testing that PCI DSS requires from the institution.
- Sources: PCI DSS 11.4.5, 11.4.6 and NIST CSF ID.IM-02.

## Logging

### TPB-LOG-01: Accepted and rejected traffic is logged

- Condition: Accepted and rejected traffic in the boundary and in every enclave tier is logged.
- Verification: Generate one allowed and one denied connection and find both records in the logs.
- Evidence: Flow log ACCEPT and REJECT records with source, destination, port, and time.
- Implemented by: `enclave` and `integration-boundary` modules (VPC Flow Logs with traffic type ALL, delivered to CloudWatch Logs).
- Sources: PCI DSS 10.2.1, 10.2.2 and NIST CSF PR.PS-04, DE.CM-01.

### TPB-LOG-02: Authentication events at the boundary are logged

- Condition: The workload that terminates vendor connections logs every accepted and rejected authentication, with the source address and the presented identity.
- Verification: Perform the attempts of TPB-AUTH-02 and find each result in the boundary logs.
- Evidence: Log entries for the accepted and rejected handshakes.
- Implemented by: The workload that terminates the connection.
  - In the reference environment, the boundary proxy.
- Sources: PCI DSS 10.2.1.4, 10.2.2 and NIST CSF PR.PS-04, DE.CM-06.

### TPB-LOG-03: Log retention is defined in code

- Condition: Logs are retained for the period defined by the institution's policy, and that period is set in code.
- Verification: Read the retention configured for each log group and compare it with the policy.
- Evidence: Configured retention per log group.
- Implemented by: `enclave` and `integration-boundary` modules (`flow_log_retention_days` and the optional `flow_log_kms_key_arn`).
- Sources: PCI DSS 10.3.2, 10.5.1 and NIST CSF PR.PS-04.

### TPB-LOG-04: Vendor activity is reviewed at defined intervals

- Condition: Logs of vendor activity are reviewed at defined intervals, and unexpected activity is investigated.
- Verification: Check the review records for the period.
- Evidence: Review records with date, reviewer, and findings.
- Implemented by: Operating procedure.
  - The Transaction Environment Detection Library, planned for Phase 2, is intended to automate part of this review.
- Sources: PCI DSS 10.4.1 and NIST CSF DE.CM-06.

## Sources

- PCI Security Standards Council. *Payment Card Industry Data Security Standard, version 4.0.1.*
- National Institute of Standards and Technology. *The NIST Cybersecurity Framework (CSF) 2.0*, NIST CSWP 29, 2024.
