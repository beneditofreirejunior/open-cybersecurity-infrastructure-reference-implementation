# Baseline Protocol

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - The baseline uses the same report as every later interval.

## Objective

Protocol describes how an institution records its four indicators before it adopts any component. The baseline is the starting point. Every later measurement of the institution is compared with it.

## Observation window

- Default: the 30 days before adoption.
- When the institution keeps records of detection and closure for its deviations, it can use the history of the last 90 days instead.

Report states the window used, in the fields for the start and the end of the interval.

## What to record

1. The environment measured, in a short description with no names, addresses, or identifiers.
2. The date of the record and the observation window.
3. The control set and its version.
4. The method version.
5. The data sources available for each indicator.
6. The four indicators, each with its value or with the reason why it is not available.

All of this goes in the [report template](templates/report.md), with the stage set to `baseline`. The same values go in [report.csv](templates/report.csv).

## Same source, same calculation

Baseline and every later interval use the same data source and the same calculation for each indicator. Each calculation is described in the [indicator specifications](indicators).

When a data source changes, for example after a move to a new log platform, the report describes the change in the section "Changes during the interval".

## Missing data

- Never estimate a value.
- Leave the value empty and give the reason in the column `not_available_reason`. Common reasons are:
  - `no detection mechanism`: no automated check reports deviations.
  - `no closure record`: deviations are fixed, but the closure is not recorded or not verified.
  - `no log`: the records that the indicator needs are not kept.
- An indicator with no value stays out of the comparison until it can be measured.

A missing value is also a finding. It shows what the institution could not measure before adoption.

## Example: reference environment

The [reference environment](../../validation/reference-environment) of this project has a baseline stage. It reproduces a flat network before adoption. Its observation window is the baseline run itself, which lasts a few hours. The validation notes state this as a limit.

Baseline stage has no detection mechanism. Detection latency and remediation cycle time are reported as not available, with the reason `no detection mechanism`.
