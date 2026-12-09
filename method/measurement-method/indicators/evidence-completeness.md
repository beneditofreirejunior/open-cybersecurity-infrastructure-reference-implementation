# Evidence Completeness

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Four indicator specifications use the same fields, in the same order.

## Definition

Evidence completeness is the number of mapped controls with current automated evidence divided by the total number of mapped controls.

Terms have these meanings:

- Mapped control: each condition of the control set named in the report. In version 1.0.0, the control set is the [Third-Party Integration Baseline](../../../modules/network-segmentation/baseline/third-party-integration-baseline.md), with 14 conditions.
- Automated evidence: a record produced by a script, a test, or a log, with no manual step. A checklist filled in by hand and a review record are not automated evidence.
- Current: produced within the measurement interval.

Control counts only when the evidence named by its condition exists and shows that the condition is met. A record that shows a failure is a finding. It is not evidence for the control.

Example, if logging is turned off in the payment segment, the flow log records stop. The conditions that rely on them lose their evidence, and the indicator goes down.

## Formula

Evidence completeness = controls with current automated evidence that shows the condition met / mapped controls that apply x 100

## Data source

Evidence named in the `Evidence` field of each condition. Each condition is checked against the records produced in the measurement interval.

Example: reference environment, the evidence comes from the network tests, test T5, the inventory saved by `record-inventory.sh`, and the run manifest.

## Unit

Percent, with one decimal place. Numerator and the denominator are always reported with it.

## Frequency

Calculated for each measurement interval. The default interval is 30 days. Another interval can be used when the report states it.

## Exclusions

Condition that does not apply to the environment is left out of the denominator. It is listed in the report with the reason. For example, TPB-AUTH-03 does not apply when vendor personnel have no interactive access.

## Reporting

One line in the [report template](../templates/report.csv):

- `indicator`: `evidence_completeness`
- `unit`: `percent`
- `value`: percentage
- `numerator`: controls with current automated evidence that shows the condition met
- `denominator`: mapped controls that apply
- `data_source`: records used

Conditions that do not apply are listed in the section "Conditions not applicable" of the [report](../templates/report.md).
