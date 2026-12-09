# Detection Latency

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Four indicator specifications use the same fields, in the same order.

## Definition

Detection latency is the time between a control deviation and its detection.

Control deviation is a change that moves a control away from its defined state. Examples are a network rule changed by hand and a rule created outside the code.

Detection is the moment when a detection mechanism reports the deviation. The mechanism can be a scheduled comparison of the deployed environment with the code, an alert rule, or another automated check. The indicator does not depend on the mechanism.

## Formula

Detection latency is the median of `detection time - event time` for all deviations detected in the measurement interval.

Median is used because an interval often has few deviations, and one slow case would distort an average. When the number of deviations is even, the median is the average of the two middle values.

## Data source

- Event time: time recorded by the source of the change, such as the change history of the cloud provider.
- Detection time: time when the mechanism reports the deviation. For a check that runs on a schedule, it is the end of the first run that reports the deviation.
- Both times are recorded in UTC. Clocks that produce them are synchronized, or the difference between them is measured and reported.

Example: reference environment, test T5 reads the event time from the AWS CloudTrail event history. Detection time is the end of the first scheduled plan cycle that reports the deviation. The results are in the file `t5-<timestamp>.csv`, in the columns `event_time_utc`, `detected_time_utc`, and `detection_latency_seconds`.

## Unit

Minutes, with one decimal place. The raw values are kept in seconds.

## Frequency

Calculated for each measurement interval. The default interval is 30 days. Another interval can be used when the report states it.

## Exclusions

- A deviation with no event in the source of the change is left out of the median. It is counted in the `excluded` column.
- A deviation that is not detected by the end of the interval is left out of the median. It is listed in the report with its age, from the event to the end of the interval.
- When a stage has no detection mechanism, the value is left empty and the reason is `no detection mechanism`. The value is never estimated.

## Reporting

One line in the [report template](../templates/report.csv):

- `indicator`: `detection_latency`
- `unit`: `minutes`
- `value`: median
- `points`: number of deviations used
- `excluded`: number of deviations left out
- `not_available_reason`: filled in only when there is no value
- `data_source`: source of the event time and the detection mechanism
