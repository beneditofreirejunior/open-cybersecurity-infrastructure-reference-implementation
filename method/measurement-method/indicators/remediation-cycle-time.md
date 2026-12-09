# Remediation Cycle Time

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Four indicator specifications use the same fields, in the same order.

## Definition

Remediation cycle time is the average number of days between the detection of a vulnerability or control deviation and its verified closure.

Detection has the same meaning as in the [detection latency](detection-latency.md) indicator.

Verified closure is the moment when a check confirms that the control is back in its defined state. It is not the moment when the fix is applied. A fix that has not been checked does not close the deviation.

Definition covers vulnerabilities and control deviations. In the reference environment, only control deviations are measured.

## Formula

Remediation cycle time is the average of `verified closure time - detection time`, in days, for all deviations closed and verified in the measurement interval.

## Data source

- Detection time: as in the detection latency indicator.
- Verified closure time: the end of the check that confirms the control. The time when the fix was applied is kept next to it, but it is not used in the calculation.

Example: reference environment, test T5 confirms the closure in two steps. First, a detection cycle finds no deviation. Then the network tests run again and must match. The verified closure time is the end of these network tests. The file `t5-<timestamp>.csv` has the columns `detected_time_utc`, `corrected_time_utc`, `closed_time_utc`, `verified_time_utc`, and `remediation_cycle_seconds`.

## Unit

Days, with three decimal places. The raw values are kept in seconds. Example, 40 minutes is 0.028 days.

## Frequency

Calculated for each measurement interval. The results of an environment are compared across its intervals and with its baseline.

## Exclusions

- A deviation that is still open at the end of the interval is left out of the average. It is listed in the report with its age, from detection to the end of the interval.
- When a stage has no detection mechanism, the value is left empty and the reason is `no detection mechanism`. The value is never estimated.
- Synthetic values used to illustrate the calculation are never averaged with measured values.

## Reporting

One line in the [report template](../templates/report.csv):

- `indicator`: `remediation_cycle_time`
- `unit`: `days`
- `value`: average
- `points`: number of deviations used
- `excluded`: number of deviations left out
- `not_available_reason`: filled in only when there is no value
- `data_source`: detection mechanism and the check that confirms the closure
