# Integration Onboarding Checklist

Part of the Network Segmentation and Integration Boundary Modules.

Status:

- Draft for version 1.0.0.
  - Each line uses the same condition identifier as the [Third-Party Integration Baseline](../baseline/third-party-integration-baseline.md).

Use this checklist for every vendor connection: once at onboarding, before the connection is enabled, and again at every scheduled review. Copy the template below for each vendor and review cycle, and keep the completed copies with the evidence they reference.

Use synthetic or redacted values when sharing a completed checklist outside the institution.

## Template

- Vendor: _name of the vendor_
- Connection: _type (VPC peering, VPN, Direct Connect, transit gateway) and identifier_
- Review type: _onboarding / scheduled review / change_
- Review date: _YYYY-MM-DD_
- Reviewer: _name and role_

| ID | Check | How it was verified | Evidence reference | Result | Date | Reviewer |
|---|---|---|---|---|---|---|
| TPB-AUTH-01 | The vendor uses a credential issued only to it | | | | | |
| TPB-AUTH-02 | Mutual TLS accepts only the issued certificate. Connections without a certificate or from other issuers are rejected | | | | | |
| TPB-AUTH-03 | Interactive access, if any, uses multi-factor authentication, is time-bound, and is monitored | | | | | |
| TPB-AUTH-04 | The credential has a defined expiry and a revocation path at offboarding | | | | | |
| TPB-NET-01 | The connection terminates in the integration boundary. Direct access to the enclave is denied | | | | | |
| TPB-NET-02 | Only the listed destination and ports are allowed | | | | | |
| TPB-NET-03 | Every open path is declared in code with its business need | | | | | |
| TPB-NET-04 | The enclave has no internet path | | | | | |
| TPB-NET-05 | The deployed configuration matches the code (no drift) | | | | | |
| TPB-NET-06 | Segmentation was tested within the defined interval | | | | | |
| TPB-LOG-01 | Accepted and rejected traffic is logged in the boundary and the enclave | | | | | |
| TPB-LOG-02 | Accepted and rejected authentications are logged at the boundary | | | | | |
| TPB-LOG-03 | Log retention matches the institution's policy | | | | | |
| TPB-LOG-04 | Vendor activity logs were reviewed within the defined interval | | | | | |

Result values: Pass, Fail, or Not applicable (state the reason).

## Outcome

- [ ] All conditions passed or are not applicable with a recorded reason. The connection may be enabled or remain enabled.
- [ ] One or more conditions failed. The connection stays disabled, or is disabled, until the failures are corrected and verified again.

Corrective actions and target dates:

Approved by: _name, role, and date_
