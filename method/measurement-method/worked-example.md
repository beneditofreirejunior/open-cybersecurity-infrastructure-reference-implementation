# Worked Example

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Measured values come from the validation run of 2026-12-10. Synthetic values are labeled as synthetic.

## Objective

This example calculates the four indicators of the [specification](specification.md) for the reference environment, in the baseline stage and in the adoption stage. The reference environment takes the place of an adopter. It is synthetic, and it is not a real institution.

## Sources of the values

- Measured: values recorded in the validation run of 2026-12-10. The run and its evidence are described in the [validation notes](../../validation/notes/v1.0-validation-notes.md).
- Synthetic: values invented to show how remediation cycle time is calculated on a scale of days. They show the calculation. They do not show an effect. They are never averaged with measured values, and they are not reported as results.

## Measurement intervals

| Stage | Interval start (UTC) | Interval end (UTC) |
|---|---|---|
| Baseline | 2026-12-10T22:24:00Z | 2026-12-10T22:40:00Z |
| Adoption | 2026-12-10T22:42:00Z | 2026-12-10T23:23:00Z |

Each interval is the stage of the run, in minutes, and not the default interval of 30 days. The validation notes list this as a limitation.

## Detection latency

Baseline: not available. The baseline stage has no detection mechanism.

Adoption, measured in test T5:

| Deviation | Event (UTC) | Detected (UTC) | Detection minus event | Source |
|---|---|---|---|---|
| (a) Managed rule changed | 23:06:07 | 23:08:22 | 135 s | measured |
| (b) Rule created outside the code | 23:06:36 | 23:08:22 | 106 s | measured |

Median of 135 s and 106 s = (135 + 106) / 2 = 120.5 s = 2.0 minutes. Points: 2. Excluded: 0.

## Remediation cycle time

Baseline: not available. The baseline stage has no detection mechanism.

Adoption, measured in test T5:

| Deviation | Detected (UTC) | Verified closure (UTC) | Closure minus detection | Source |
|---|---|---|---|---|
| (a) Managed rule changed | 23:08:22 | 23:16:18 | 476 s | measured |
| (b) Rule created outside the code | 23:08:22 | 23:16:18 | 476 s | measured |

Average of 476 s and 476 s = 476 s = 476 / 86400 days = 0.006 days. Points: 2. Excluded: 0.

### Synthetic set

Reference environment lives for minutes, so the measured values cannot show a calculation in days. Set below shows it. It has 10 deviations per stage in an interval of 30 days. Days are counted from the start of the interval. All values are invented.

| ID | Stage | Detected | Verified closure | Days | Source |
|---|---|---|---|---|---|
| B-01 | baseline | day 1 09:00 | day 7 15:00 | 6.250 | synthetic |
| B-02 | baseline | day 3 06:00 | day 12 18:00 | 9.500 | synthetic |
| B-03 | baseline | day 5 12:00 | day 9 15:00 | 4.125 | synthetic |
| B-04 | baseline | day 8 09:00 | day 20 09:00 | 12.000 | synthetic |
| B-05 | baseline | day 10 06:00 | day 18 00:00 | 7.750 | synthetic |
| B-06 | baseline | day 12 12:00 | day 18 00:00 | 5.500 | synthetic |
| B-07 | baseline | day 14 09:00 | day 28 15:00 | 14.250 | synthetic |
| B-08 | baseline | day 17 06:00 | day 25 06:00 | 8.000 | synthetic |
| B-09 | baseline | day 19 09:00 | day 29 21:00 | 10.500 | synthetic |
| B-10 | baseline | day 23 09:00 | day 30 06:00 | 6.875 | synthetic |
| A-01 | adoption | day 1 12:00 | day 8 15:00 | 7.125 | synthetic |
| A-02 | adoption | day 3 09:00 | day 13 15:00 | 10.250 | synthetic |
| A-03 | adoption | day 5 06:00 | day 10 15:00 | 5.375 | synthetic |
| A-04 | adoption | day 8 12:00 | day 20 00:00 | 11.500 | synthetic |
| A-05 | adoption | day 10 09:00 | day 19 00:00 | 8.625 | synthetic |
| A-06 | adoption | day 12 06:00 | day 18 12:00 | 6.250 | synthetic |
| A-07 | adoption | day 14 12:00 | day 27 12:00 | 13.000 | synthetic |
| A-08 | adoption | day 17 09:00 | day 24 18:00 | 7.375 | synthetic |
| A-09 | adoption | day 20 06:00 | day 30 03:00 | 9.875 | synthetic |
| A-10 | adoption | day 23 12:00 | day 28 21:00 | 5.375 | synthetic |

- Baseline, synthetic: 84.750 / 10 = 8.475 days.
- Adoption, synthetic: 84.750 / 10 = 8.475 days.

Two averages are equal on purpose. Set shows the calculation, not an effect. These values are not results of the reference environment.

## Evidence completeness

Control set: the Third-Party Integration Baseline, version 1.0.0, with 14 conditions. TPB-AUTH-03 does not apply, because the vendor has no interactive access. The denominator is 13 in both stages.

A condition counts when its own evidence exists in the interval and shows the condition met.

| Condition | Automated evidence | Baseline | Adoption |
|---|---|---|---|
| TPB-AUTH-01 | Proxy log of the accepted certificate (T1) and the `vendor_certificate` output | No, no boundary | Yes |
| TPB-AUTH-02 | Proxy log of the accepted and rejected handshakes (T1 and T9) | No, no boundary | Yes |
| TPB-AUTH-03 | None | Not applicable | Not applicable |
| TPB-AUTH-04 | Validity in the `vendor_certificate` output. Rotation and revocation records are manual | No, manual | No, manual |
| TPB-NET-01 | Flow log REJECT of the direct attempts (T2) | No, the flow log shows ACCEPT (T0) | Yes |
| TPB-NET-02 | Flow log ACCEPT on the listed port (T1) and REJECT on another port (T3) | No, TCP 22 is open (T0) | Yes |
| TPB-NET-03 | `allowed_flows` and `vendor_flows` outputs, in the inventory | No, no declared paths | Yes |
| TPB-NET-04 | Internet probe with no answer, egress rules, and routes (T0 and T4) | Yes | Yes |
| TPB-NET-05 | Plan output, rule comparison, and times (T5) | No, no detection mechanism | Yes |
| TPB-NET-06 | Dated denial tests and the operator in the manifest | No, the denial tests fail (T0) | Yes |
| TPB-LOG-01 | Flow log ACCEPT and REJECT with source, destination, port, and time | No, no REJECT recorded | Yes |
| TPB-LOG-02 | Proxy log of the accepted and rejected handshakes | No, no boundary | Yes |
| TPB-LOG-03 | Retention of each flow log group, in the inventory | Yes, 365 days | Yes, 365 days |
| TPB-LOG-04 | Review record. It is manual | No, manual | No, manual |
| Total | | 2 of 13 | 11 of 13 |

- Baseline: 2 / 13 x 100 = 15.4 percent.
- Adoption: 11 / 13 x 100 = 84.6 percent.

Baseline does not start at zero. Flat network also has no internet path, and it keeps a flow log with the same retention. In the adoption stage, TPB-AUTH-04 and TPB-LOG-04 pass in the onboarding checklist, but their records are manual, so they do not count here.

## Segmentation coverage

### Workloads

Transaction workloads: the payment application and the data service. The vendor system and the boundary proxy are not transaction workloads.

| Stage | Workload | In an enclave subnet | ACL allows every protocol from any address | Ingress rules open to the internet | Undocumented ingress rules | Covered |
|---|---|---|---|---|---|---|
| Baseline | Application | No | Yes | 0 | 2 | No |
| Baseline | Data service | No | Yes | 0 | 2 | No |
| Adoption | Application | Yes | No | 0 | 0 | Yes |
| Adoption | Data service | Yes | No | 0 | 0 | Yes |

- Baseline: 0 / 2 x 100 = 0.0 percent.
- Adoption: 2 / 2 x 100 = 100.0 percent.

### Vendor connections

Environment has one vendor connection, the VPC peering with the vendor network.

- Baseline: no onboarding checklist was completed in the interval. 0 / 1 x 100 = 0.0 percent.
- Adoption: the [completed checklist](../../validation/notes/v1.0-onboarding-checklist-simulated-vendor.md) has no condition marked Fail. 1 / 1 x 100 = 100.0 percent.

## Report

Measured values in the format of the [report template](templates/report.csv). Synthetic values are not reported.

```csv
adopter_id,institution_type,size_band,method_version,control_set,stage,interval_start,interval_end,indicator,value,unit,numerator,denominator,points,excluded,not_available_reason,data_source,notes
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,baseline,2026-12-10T22:24:00Z,2026-12-10T22:40:00Z,detection_latency,,minutes,,,0,0,no detection mechanism,none,synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,baseline,2026-12-10T22:24:00Z,2026-12-10T22:40:00Z,remediation_cycle_time,,days,,,0,0,no detection mechanism,none,synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,baseline,2026-12-10T22:24:00Z,2026-12-10T22:40:00Z,evidence_completeness,15.4,percent,2,13,,,,"network tests, inventory, and manifest",TPB-AUTH-03 not applicable
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,baseline,2026-12-10T22:24:00Z,2026-12-10T22:40:00Z,segmentation_coverage_workloads,0.0,percent,0,2,,,,inventory,synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,baseline,2026-12-10T22:24:00Z,2026-12-10T22:40:00Z,segmentation_coverage_vendor_connections,0.0,percent,0,1,,,,inventory and checklists,no checklist completed in the interval
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,adoption,2026-12-10T22:42:00Z,2026-12-10T23:23:00Z,detection_latency,2.0,minutes,,,2,0,,"CloudTrail event history, scheduled plan, and rule comparison",synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,adoption,2026-12-10T22:42:00Z,2026-12-10T23:23:00Z,remediation_cycle_time,0.006,days,,,2,0,,"scheduled plan, rule comparison, and network tests",synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,adoption,2026-12-10T22:42:00Z,2026-12-10T23:23:00Z,evidence_completeness,84.6,percent,11,13,,,,"network tests, T5, inventory, and manifest",TPB-AUTH-03 not applicable
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,adoption,2026-12-10T22:42:00Z,2026-12-10T23:23:00Z,segmentation_coverage_workloads,100.0,percent,2,2,,,,inventory,synthetic environment
reference-environment,other,,1.0.0,third-party-integration-baseline 1.0.0,adoption,2026-12-10T22:42:00Z,2026-12-10T23:23:00Z,segmentation_coverage_vendor_connections,100.0,percent,1,1,,,,inventory and checklist,synthetic environment
```

Institution type is `other` and the size band is empty, because the reference environment is not an institution.
