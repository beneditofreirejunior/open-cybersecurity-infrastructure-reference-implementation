# Security Policy

## Supported versions

No versions have been released to date. Therefore, until a release occurs, reports apply to the `main` branch.

## How to report a vulnerability

Do not report security vulnerabilities via public issues, discussions, or pull requests.

Please use the private reporting channel on GitHub: navigate to the **Security** tab in this repository and select **Report a vulnerability**. Only the maintainer will be able to view the report.

Please include:

- The affected file, module, or document.
- A description of the issue and its potential impact.
- Steps to reproduce the issue, if applicable.

Upon acknowledging receipt of your report, the maintainer will conduct an analysis, initiate the remediation process, and keep you informed of progress.

## Scope

- Insecure default configurations or misconfigurations within the modules and examples in this repository.
- Secrets or sensitive data accidentally included in the repository.
- Weaknesses in the repository's automation.

## Out of scope

- Vulnerabilities in third-party software or services, such as OpenTofu, Terraform, or AWS. These should be reported to the respective maintainers.

## Testing

The examples and test environments in this repository use synthetic data. Never perform tests on systems that do not belong to you or for which you do not have explicit authorization to conduct assessments.
