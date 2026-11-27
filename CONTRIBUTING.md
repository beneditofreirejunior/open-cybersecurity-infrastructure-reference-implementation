# How to Contribute

Thank you for your interest in the **Open Cybersecurity Infrastructure Reference Implementation**. This project provides engineering material under an open license, aimed at security professionals working in small and medium-sized financial institutions in the U.S. Contributions from industry practitioners, assessors, consultants, and engineers are welcome.

## Ways to contribute

- **Report an issue.** Open an issue describing what was found, where it occurred, and how to reproduce the problem.
- **Propose an improvement.** Open an issue before beginning any extensive work, so that the proposal can be discussed beforehand.
- **Submit a pull request.** Fix a bug, improve documentation, or expand a module, after the change has been discussed in an issue.

Security vulnerabilities in this repository must not be reported via public issues. Please refer to [SECURITY.md](SECURITY.md).

## Basic rules

- **Use only synthetic data.** Never include real institution names, network addresses, account identifiers, logs, or configurations from any organization.
- **Never include credentials or state files.** Do not commit secrets, keys, `.tfstate` files, or `.tfvars` files.
- **Use only public sources.** Base controls on public standards, referencing them by their identifiers. Do not copy text from sources with licenses that restrict redistribution, for example the CIS Benchmarks.
- **OpenTofu and Terraform.** Infrastructure code must be compatible with both OpenTofu and Terraform, using only features common to both.

## Pull requests

- Each pull request should focus on a single change.
- Commit messages must be clear, explaining what was changed and why.
- Pull requests must pass the repository's checks, which include formatting, validation (using OpenTofu and Terraform), linting, security scanning, and secret detection.
- Any changes to indicator definitions within the measurement method affect comparability across adopters and are considered breaking changes.

## Developer Certificate of Origin

Every commit must be signed off, certifying that you have the right to submit the contribution under the project's licenses, as outlined in the [Developer Certificate of Origin](https://developercertificate.org/). Add the sign-off using the following command:

```
git commit -s
```

This will append `Signed-off-by: Your Name <your.email@example.com>` to your commit message.

## Licensing of contributions

By contributing, you agree that your contributions will be licensed under the same terms as the project:

- Code: [Apache License 2.0](LICENSE)
- Documentation and method: [Creative Commons Attribution 4.0 International](LICENSE-docs)

## Code of Conduct

Participation in this project is governed by the [Code of Conduct](CODE_OF_CONDUCT.md).
