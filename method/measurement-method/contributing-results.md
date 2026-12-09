# Contributing Results

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Results are published only in aggregate.

## Objective

Guide explains how an institution can share its measurement results with the project. The project publishes the results in aggregate, so that outcomes can be compared across institutions without identifying any of them.

## Before you share

- Confirm that you are allowed to share the results for your institution.
- Fill in the [report template](templates/report.csv) for each stage and interval.
- Check that the file has nothing that identifies the institution or a person.

## What to include

- Adopter ID: a random identifier that you choose. Do not derive it from the name of the institution. Keep the same ID in every report, so that your intervals can be compared.
- Institution type: `bank`, `credit-union`, `payment-institution`, `fintech`, or `other`.
- Size band, by number of employees: `under-100`, `100-999`, `1000-9999`, or `10000-plus`.
- Method version, and the control set with its version.
- Stage, interval, and one line for each indicator.

## What never to include

- Name of the institution or of any person
- IP addresses, account IDs, or host names
- Raw logs, configurations, or screenshots

## How to send

- Open an issue in this repository and attach the CSV file.
- Or open a pull request with the CSV file. Pull requests follow the [contributing guidelines](../../CONTRIBUTING.md), including the sign-off.

Issues and pull requests are public, and they show the account that opened them. Keep this in mind before you send.

## How results are published

- Each report is reviewed before it is accepted. A report with identifying data is not accepted until it is corrected.
- Aggregate results are published only for groups of at least three adopters. A smaller group is not shown, so that no institution can be identified.
- Results are compared within one adopter across intervals. Across adopters, they are compared only when they use the same major version of the method and the same control set.

## License

Shared results are published under the same license as the method, [Creative Commons Attribution 4.0 International](../../LICENSE-docs).
