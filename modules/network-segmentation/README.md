# Network Segmentation and Integration Boundary Modules

Component 1 of the Open Cybersecurity Infrastructure Reference Implementation.

Status:

- Version 1.0.0.
  - The status of each piece is listed in the table below.

These modules isolate transaction workloads in defined enclaves and set the authentication, logging, and network conditions that every vendor connection must meet before it reaches them. Because the boundaries exist as code, reviewers can see exactly which paths are open, and the logging points the modules define can be queried during reviews and tests.

## Contents

| Piece | Location | Status |
|---|---|---|
| Enclave segmentation module | [terraform/enclave](terraform/enclave) | Version 1.0.0 |
| Integration boundary module | [terraform/integration-boundary](terraform/integration-boundary) | Version 1.0.0 |
| Third-party integration baseline | [baseline](baseline) | Version 1.0.0 |
| Integration onboarding checklist | [checklists](checklists) | Version 1.0.0 |
| Hardening profiles | [hardening](hardening) | Version 1.0.0 |
| Parameter guide | [docs/parameter-guide.md](docs/parameter-guide.md) | Version 1.0.0 |

## Requirements

- OpenTofu 1.6 or later, or Terraform 1.6 or later
- AWS provider 6.x
- An existing VPC with DNS support and DNS hostnames enabled

The modules are validated in a synthetic reference environment under [validation/reference-environment](../../validation/reference-environment).
