#!/usr/bin/env bash
# Test T7: runs t7-check-hardening.sh on the payment application and data
# service instances through AWS Systems Manager, adds the volume encryption
# rule checked through the EC2 API, and saves one CSV file per instance.
# Nothing is changed on the instances.
#
# Usage: validation/tests/run-t7.sh [output directory]
#
# Requires the AWS CLI v2 with credentials for the account of the reference
# environment (for example AWS_PROFILE and AWS_REGION), and OpenTofu with the
# environment already applied. Set TOFU=terraform to use Terraform instead.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=validation/tests/lib.sh
source "$here/lib.sh"

out_dir="${1:-$here/results}"
stage="$(output_raw stage)"
ids="$(output_json instance_ids)"
commands="$(remote_script "$here/t7-check-hardening.sh" ocir-t7-check.sh)"
mkdir -p "$out_dir"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"

for role in app data; do
  id="$(json_value "$ids" "$role")"
  if [ -z "$id" ]; then
    echo "No instance ID for $role in the OpenTofu outputs." >&2
    exit 1
  fi

  wait_for_ssm "$id" "$role"
  raw="$(run_on_instance "$id" "$role" "Reference environment test T7 ($stage, $role)" "$commands")"

  encrypted="$(aws ec2 describe-volumes --filters "Name=attachment.instance-id,Values=$id" \
    --query 'Volumes[].Encrypted' --output text | tr -d '\r')"
  volume_result=FAIL
  if [ -n "$encrypted" ] && ! grep -q False <<<"$encrypted"; then volume_result=PASS; fi

  file="$out_dir/t7-$stage-$role-$stamp.csv"
  {
    head -n 1 <<<"$raw"
    echo "V-273994,AZLX-23-000100,$volume_result,\"volumes encrypted: $(echo "$encrypted" | tr '\t\n' '  ') (EC2 API)\""
    tail -n +2 <<<"$raw"
  } >"$file"

  awk -F, -v role="$role" -v stage="$stage" 'NR > 1 {n++; c[$3]++}
    END {printf "%s, %s: %d rules, PASS %d, FAIL %d, NA %d\n", stage, role, n, c["PASS"], c["FAIL"], c["NA"]}' "$file"
  echo "  saved to $file"
done
