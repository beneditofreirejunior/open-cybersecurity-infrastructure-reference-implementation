# Comparable Security Outcomes Measurement Method

Component 4 of the Open Cybersecurity Infrastructure Reference Implementation.

Status:

- Draft for version 1.0.0.
  - Every report cites the version of the method it follows.

## Objective

Method defines four security outcome indicators. Every adopter measures them with the same data source, the same calculation, and the same reporting format. This makes results comparable across institutions, and across the intervals of one institution.

The method is a document. It does not depend on the code of this project. An institution can use it before it adopts any component, to record its starting point.

## Indicators

| Indicator | What it shows | Unit | Specification |
|---|---|---|---|
| Detection latency | How long a control deviation goes unnoticed | minutes | [detection-latency.md](indicators/detection-latency.md) |
| Remediation cycle time | How long a detected deviation takes to be closed and verified | days | [remediation-cycle-time.md](indicators/remediation-cycle-time.md) |
| Evidence completeness | Share of mapped controls with current automated evidence | percent | [evidence-completeness.md](indicators/evidence-completeness.md) |
| Segmentation coverage | Share of transaction workloads covered by segmentation, and share of vendor connections checked against the baseline | percent | [segmentation-coverage.md](indicators/segmentation-coverage.md) |

Each indicator specification has the same fields, in the same order: definition, formula, data source, unit, frequency, exclusions, and reporting.

## Contents

| Piece | Location |
|---|---|
| Indicator specifications | [indicators](indicators) |
| Baseline protocol | [baseline-protocol.md](baseline-protocol.md) |
| Standard reporting template | [templates/report.csv](templates/report.csv) and [templates/report.md](templates/report.md) |
| Results contribution guide | [contributing-results.md](contributing-results.md) |
| Worked example | [worked-example.md](worked-example.md) |

## Control set

Evidence completeness and segmentation coverage are calculated over a control set. In version 1.0.0 of the method, the control set is the [Third-Party Integration Baseline](../../modules/network-segmentation/baseline/third-party-integration-baseline.md), version 1.0.0, with 14 conditions.

Adopter can measure over another control set. The report then names that set and its version. The calculation does not change.

Condition that does not apply to the environment is left out of the denominator. The report lists it with the reason.

## Measurement interval

Indicators are calculated for each measurement interval. The default interval is 30 days. Another interval can be used when the report states it.

All times are recorded in UTC.

## Stages

An adopter measures in two stages.

- Baseline: before any component is adopted. The [baseline protocol](baseline-protocol.md) describes how to record it.
- Adoption: after the components are applied. The same indicators are measured again, with the same data sources and the same calculation.

Result is the change between the baseline and the later intervals of the same adopter.

## Missing data

Value is never estimated. When an indicator cannot be measured, the value is left empty and the report gives the reason. Examples are `no detection mechanism`, `no closure record`, and `no log`. The indicator stays out of any comparison until it can be measured.

## Synthetic data

Synthetic values can be used to show how a calculation works. They are labeled as synthetic wherever they appear. They are never combined with measured values, and they are never presented as results.

## Reporting

For each interval, the adopter fills in the standard reporting template. The file `report.csv` has one line for each indicator. The file `report.md` has the same values for reading, plus the data sources, exclusions, changes, and limitations. Both cite the method version and the control set with its version.

Results can be shared with the project as described in the [results contribution guide](contributing-results.md).

## Versions

Method has its own version number, and it follows semantic versioning.

- Major: a change to the definition, formula, unit, or data source of an indicator. Such a change breaks the comparison with earlier results.
- Minor: a new indicator, or a new field in the report, that does not change existing results.
- Patch: a correction of text that does not change any result.

Results calculated under different major versions are not compared.
