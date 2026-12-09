# Segmentation Coverage

Part of the Comparable Security Outcomes Measurement Method.

Status:

- Draft for version 1.0.0.
  - Four indicator specifications use the same fields.

## Definition

Segmentation coverage has two parts. They are reported side by side and are never added together.

- Workload coverage: the share of transaction workloads that are covered by segmentation.
- Vendor connection coverage: share of vendor connections checked against the third-party baseline.

Terms have these meanings:

- Transaction workload: a workload that processes, stores, or transmits payment data. Supporting components, such as a vendor system or a boundary proxy, are not transaction workloads.
- Covered: workload passes all four checks below.
  - It runs in a subnet of an enclave.
  - Network ACL of the subnet does not allow every protocol from any address.
  - No ingress rule of its security groups is open to the internet.
  - Every ingress rule is documented.
- Documented: Path published by the code, with a description, has the same destination, protocol, and port as the rule.
- Checked against the baseline: the [integration onboarding checklist](../../../modules/network-segmentation/checklists/integration-onboarding-checklist.md) was completed for the connection in the measurement interval, with no condition marked Fail.

## Formula

- Workload coverage = covered transaction workloads / all transaction workloads x 100
- Vendor connection coverage = vendor connections checked against the baseline / all vendor connections x 100

## Data source

- Workload coverage: inventory of the network, read from the outputs of the code and from the API of the cloud provider.
- Vendor connection coverage: completed onboarding checklists and the list of vendor connections.

Example: reference environment, `record-inventory.sh` saves the file `inventory-<stage>-<timestamp>.csv`. It has one line per transaction workload, with the result in the `covered` column. Same run saves the list of VPC peering connections. Completed checklist is kept with the validation notes.

## Unit

Percent, with one decimal place. Numerator and the denominator are always reported with it.

## Frequency

Calculated for each measurement interval. The default interval is 30 days. Another interval can be used when the report states it.

## Exclusions

Workloads that do not handle payment data are left out of workload coverage.

## Reporting

Two lines in the [report template](../templates/report.csv):

- `indicator`: `segmentation_coverage_workloads` and `segmentation_coverage_vendor_connections`
- `unit`: `percent`
- `value`: the percentage
- `numerator` and `denominator`: as in the formula
- `data_source`: inventory and checklists used
