# Measurement report

Template of the Comparable Security Outcomes Measurement Method, version 1.0.0. Fill in one report for each measurement interval. Keep the same adopter ID in every report, so that intervals can be compared.

Do not write the name of the institution or of any person. Do not write IP addresses, account IDs or host names.

The same values go in `report.csv`, one line for each indicator.

## Report

| Field | Value |
|---|---|
| Adopter ID | |
| Institution type (bank, credit-union, payment-institution, fintech, other) | |
| Size band in employees (under-100, 100-999, 1000-9999, 10000-plus) | |
| Method version | 1.0.0 |
| Control set and version | third-party-integration-baseline 1.0.0 |
| Stage (baseline, adoption) | |
| Interval start (UTC) | |
| Interval end (UTC) | |

## Results

| Indicator | Value | Unit | Numerator | Denominator | Points | Excluded | Not available reason |
|---|---|---|---|---|---|---|---|
| Detection latency | | minutes | | | | | |
| Remediation cycle time | | days | | | | | |
| Evidence completeness | | percent | | | | | |
| Segmentation coverage, workloads | | percent | | | | | |
| Segmentation coverage, vendor connections | | percent | | | | | |

When an indicator cannot be measured, leave the value empty and give the reason. Do not estimate it.

## Data sources

Name the source of the data for each indicator. Examples: the change history of the cloud provider, the output of a scheduled plan, flow log records.

## Conditions not applicable

List each condition marked not applicable, with the reason.

## Exclusions

List each point left out of a calculation, with the reason. Examples: a deviation with no event in the source, a deviation still open at the end of the interval.

## Changes during the interval

Describe the changes to the environment that can affect the comparison with earlier intervals.

## Limitations

Describe anything else that limits the results.
