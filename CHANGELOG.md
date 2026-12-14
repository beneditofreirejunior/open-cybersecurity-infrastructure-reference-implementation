# Changelog

All notable changes to this project are documented in this file.

Format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-14

First public release. Versions of the pieces in this release:

- Network Segmentation and Integration Boundary Modules: 1.0.0, the version of the repository
- Third-Party Integration Baseline: 1.0.0
- Comparable Security Outcomes Measurement Method: 1.0.0

### Added

Repository:

- License files: Apache License 2.0 for code and Creative Commons Attribution 4.0 International for documentation and method.
- README describing the project and its first release.
- Contributing guidelines, including the Developer Certificate of Origin sign-off.
- Security policy with private vulnerability reporting.
- Code of conduct based on the Contributor Covenant 2.1.
- Issue forms for bug reports and improvement proposals and a pull request template.
- Roadmap with the four project phases.
- Release process.
- Citation file.
- Continuous integration: character check, format and validation with OpenTofu and Terraform, TFLint, ShellCheck, Trivy and Gitleaks.

Network Segmentation and Integration Boundary Modules:

- Enclave segmentation module, with tier subnets, network ACLs, security group rules for declared flows, VPC endpoints and flow logs.
- Integration boundary module, which routes and filters vendor traffic through a boundary subnet, with flow logs.
- Third-Party Integration Baseline, with 14 conditions, in Markdown and YAML.
- Integration onboarding checklist.
- Hardening profiles for Amazon Linux 2023 servers, cloud network controls and network devices.
- Parameter guide.

Comparable Security Outcomes Measurement Method:

- Specification.
- Indicator specifications for detection latency, remediation cycle time, evidence completeness and segmentation coverage.
- Baseline protocol.
- Standard reporting template in CSV and Markdown.
- Results contribution guide.
- Worked example in the reference environment, with synthetic values labeled as such.

Validation:

- Reference environment with a baseline stage and an adoption stage.
- Test scripts for the run manifest, inventory, network tests (T0 to T4 and T9), drift detection and correction (T5) and hardening checks (T7).
- Validation notes for version 1.0.0, with the completed onboarding checklist (T6).

[Unreleased]: https://github.com/beneditofreirejunior/open-cybersecurity-infrastructure-reference-implementation/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/beneditofreirejunior/open-cybersecurity-infrastructure-reference-implementation/releases/tag/v1.0.0
