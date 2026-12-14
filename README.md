# Open Cybersecurity Infrastructure Reference Implementation

Material in this project is openly licensed and version-controlled. Intended to help security practitioners at small and mid-sized U.S. financial institutions deploy, evidence and measure core security controls, supporting the security processes and controls expected under public standards such as PCI DSS v4 and the NIST Cybersecurity Framework 2.0.

## Status

**1.0:** Version 1.0.0 was released on 2026-12-14. It includes:

- **Network Segmentation and Integration Boundary Modules**, in [modules/network-segmentation](modules/network-segmentation)
  - Infrastructure-as-code modules that isolate transaction workloads in defined enclaves and set the conditions every vendor connection must meet before it can reach them.
- **Comparable Security Outcomes Measurement Method**, in [method/measurement-method](method/measurement-method)
  - Specifications for recording a baseline before adoption and measuring changes afterward, using shared indicator definitions.
- **Validation notes**, in [validation/notes](validation/notes/v1.0-validation-notes.md)
  - Results of the modules and the method in a synthetic reference environment, before and after adoption.

Version 1.0.0 was validated only in a synthetic reference environment. Review and test it in your own environment before you use it in production.

## Releases and citation

- Changes in each version: [CHANGELOG.md](CHANGELOG.md)
- How versions are released: [RELEASING.md](RELEASING.md)
- How to cite: [CITATION.cff](CITATION.cff)

## Use of AI

AI tools were used to assist with code development, documentation, technical review, and research, under the direction and supervision of the project maintainer. The maintainer is responsible for the conceptual design, methodology, technical decisions, code review, testing, and validation of the framework, as well as the final content published in this repository.

## License

- Code: [Apache License 2.0](LICENSE)
- Documentation and method: [Creative Commons Attribution 4.0 International](LICENSE-docs)
