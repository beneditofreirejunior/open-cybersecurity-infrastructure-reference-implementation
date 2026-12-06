#!/usr/bin/env bash
# Shared functions for the validation test scripts. Each script sources this
# file. The functions read the OpenTofu outputs of the reference environment
# and run commands on its instances through AWS Systems Manager.
#
# Set TOFU=terraform to read the outputs with Terraform instead of OpenTofu.

ocir_tests_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ocir_env_dir="$ocir_tests_dir/../reference-environment"
ocir_tofu="${TOFU:-tofu}"

# Prints an output of the reference environment as plain text.
output_raw() {
  (cd "$ocir_env_dir" && "$ocir_tofu" output -raw "$1") | tr -d '\r'
}

# Prints an output of the reference environment as JSON on a single line.
output_json() {
  (cd "$ocir_env_dir" && "$ocir_tofu" output -json "$1") | tr -d '\r\n '
}

# Prints the value of a key in a flat JSON object, or nothing when the key is
# missing or null. Usage: json_value <json> <key>
json_value() {
  { grep -oE "\"$2\":(\"[^\"]*\"|[0-9]+)" <<<"$1" || true; } | cut -d: -f2- | tr -d '"'
}

# Waits up to 15 minutes until an instance is registered with Systems
# Manager. After the hardening runs at boot, registration can take several
# minutes. Usage: wait_for_ssm <instance id> <label>
wait_for_ssm() {
  local ping=""
  for _ in $(seq 180); do
    ping="$(aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$1" \
      --query 'InstanceInformationList[0].PingStatus' --output text | tr -d '\r')"
    [ "$ping" = Online ] && return 0
    sleep 5
  done
  echo "$2 ($1) is not registered with Systems Manager after 15 minutes." >&2
  return 1
}

# Prints a JSON list of shell commands that waits for the end of the boot
# configuration, copies a local script to the instance, and runs it once for
# each argument string given (once without arguments if none is given).
# Usage: remote_script <local script> <remote name> [arguments ...]
remote_script() {
  local file="$1" remote="/tmp/$2" payload json args
  shift 2
  payload="$(base64 <"$file" | tr -d '\r\n')"
  json="[\"cloud-init status --wait >/dev/null 2>&1 || true\",\"echo $payload | base64 -d > $remote\""
  [ "$#" -gt 0 ] || set -- ""
  for args in "$@"; do
    json+=",\"bash $remote $args\""
  done
  echo "$json]"
}

# Runs a JSON list of shell commands on an instance, waits up to 15 minutes,
# which covers an instance that is still booting, and prints the standard
# output. Usage: run_on_instance <instance id> <label> <comment> <commands>
run_on_instance() {
  local command_id status=""
  command_id="$(aws ssm send-command \
    --instance-ids "$1" \
    --document-name AWS-RunShellScript \
    --comment "$3" \
    --parameters "{\"commands\":$4}" \
    --query Command.CommandId --output text | tr -d '\r')"

  for _ in $(seq 180); do
    status="$(aws ssm get-command-invocation --command-id "$command_id" --instance-id "$1" \
      --query Status --output text 2>/dev/null | tr -d '\r' || true)"
    case "$status" in
      Success) break ;;
      Pending | InProgress | Delayed | "") sleep 5 ;;
      *)
        echo "Command on $2 ended with status $status." >&2
        return 1
        ;;
    esac
  done
  if [ "$status" != Success ]; then
    echo "Command on $2 did not finish in 15 minutes." >&2
    return 1
  fi
  aws ssm get-command-invocation --command-id "$command_id" --instance-id "$1" \
    --query StandardOutputContent --output text | tr -d '\r'
}
