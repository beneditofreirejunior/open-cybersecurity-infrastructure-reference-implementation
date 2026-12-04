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
env_dir="$here/../reference-environment"
out_dir="${1:-$here/results}"
tofu="${TOFU:-tofu}"

stage="$(cd "$env_dir" && "$tofu" output -raw stage | tr -d '\r')"
ids="$(cd "$env_dir" && "$tofu" output -json instance_ids | tr -d '\r\n ')"
instance_id() {
  grep -o "\"$1\":\"i-[0-9a-f]*\"" <<<"$ids" | cut -d'"' -f4
}

payload="$(base64 <"$here/t7-check-hardening.sh" | tr -d '\r\n')"
mkdir -p "$out_dir"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"

for role in app data; do
  id="$(instance_id "$role")"
  if [ -z "$id" ]; then
    echo "No instance ID for $role in the OpenTofu outputs." >&2
    exit 1
  fi

  # The instance must be registered with Systems Manager first. After the
  # hardening runs at boot, registration can take several minutes.
  for _ in $(seq 180); do
    ping="$(aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$id" \
      --query 'InstanceInformationList[0].PingStatus' --output text | tr -d '\r')"
    [ "$ping" = Online ] && break
    sleep 5
  done
  if [ "$ping" != Online ]; then
    echo "$role ($id) is not registered with Systems Manager after 15 minutes." >&2
    exit 1
  fi

  command_id="$(aws ssm send-command \
    --instance-ids "$id" \
    --document-name AWS-RunShellScript \
    --comment "Reference environment test T7 ($stage, $role)" \
    --parameters "{\"commands\":[\"cloud-init status --wait >/dev/null 2>&1 || true\",\"echo $payload | base64 -d | bash\"]}" \
    --query Command.CommandId --output text | tr -d '\r')"

  # Wait up to 15 minutes, which covers an instance that is still booting.
  for _ in $(seq 180); do
    status="$(aws ssm get-command-invocation --command-id "$command_id" --instance-id "$id" \
      --query Status --output text 2>/dev/null | tr -d '\r' || true)"
    case "$status" in
      Success) break ;;
      Pending | InProgress | Delayed | "") sleep 5 ;;
      *)
        echo "Check on $role ended with status $status." >&2
        exit 1
        ;;
    esac
  done
  if [ "$status" != Success ]; then
    echo "Check on $role did not finish in 15 minutes." >&2
    exit 1
  fi
  raw="$(aws ssm get-command-invocation --command-id "$command_id" --instance-id "$id" \
    --query StandardOutputContent --output text | tr -d '\r')"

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
