#!/usr/bin/env bash
# Test T5: drift detection and correction in the adoption stage. While this
# script runs, two changes are made by hand from another terminal:
#   (a) a managed rule is changed: the ingress rule of the data tier accepts
#       the integration boundary instead of the application tier
#   (b) a rule is created outside the code: SSH from the vendor network to
#       the application tier
#
# Every 5 minutes a detection cycle runs a plan with -detailed-exitcode and
# compares the security group rules of the enclave and the integration
# boundary in AWS with the rule IDs in the state. The plan reports a change to
# a rule that the code manages. A rule created outside the code is not in the
# state, so the plan does not report it and only the comparison finds it.
# When a change is detected, the script prints the correction to run by hand.
# After both changes are closed and a cycle is clean, it runs the network
# tests again (T2 and T3 must match) and reads the time of each change and of
# each correction from the CloudTrail event history, which can take about 15
# minutes to show an event. The script itself changes nothing in the
# environment.
#
# Each run saves a CSV file with the event, detection, correction and
# verification times of both changes, a CSV file with one line per cycle, and
# the records that were used (plan output, security group rules and
# CloudTrail events). The records contain the AWS account ID. Keep them with
# the private evidence.
#
# Usage: validation/tests/run-t5.sh [output directory]
#
# Requires the AWS CLI v2 with credentials for the account of the reference
# environment (AWS_PROFILE and AWS_REGION), OpenTofu with the adoption stage
# already applied, and curl. Set TOFU=terraform to use Terraform instead.
# T5_INTERVAL sets the seconds between the start of two cycles (default 300)
# and T5_MAX_CYCLES the number of cycles before the script stops (default 36,
# which is 3 hours).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=validation/tests/lib.sh
source "$here/lib.sh"

out_dir="${1:-$here/results}"
interval="${T5_INTERVAL:-300}"
max_cycles="${T5_MAX_CYCLES:-36}"
mkdir -p "$out_dir"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
csv="$out_dir/t5-$stamp.csv"
cycles_csv="$out_dir/t5-$stamp-cycles.csv"
records="$out_dir/t5-$stamp-records.txt"
env_dir="$(cd "$ocir_env_dir" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

region="${AWS_REGION:-$(aws configure get region 2>/dev/null | tr -d '\r' || true)}"
region="${region:-us-east-1}"

# Prints a Unix time as an ISO 8601 time in UTC.
utc() { date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }

# Prints the number of lines of a value, or 0 when it is empty.
count_lines() {
  if [ -n "$1" ]; then wc -l <<<"$1" | tr -d ' '; else echo 0; fi
}

# Prints the AWS clock minus the local clock, in seconds, from the Date header
# of an AWS endpoint. Detection times come from the local clock and event
# times from CloudTrail, so the two clocks must agree.
clock_offset() {
  local header remote
  header="$(curl -sSI --max-time 10 "https://sts.$region.amazonaws.com/" 2>/dev/null |
    tr -d '\r' | sed -n 's/^[Dd]ate: //p' || true)"
  if [ -z "$header" ] || ! remote="$(date -u -d "$header" +%s 2>/dev/null)"; then
    echo unknown
    return
  fi
  echo $((remote - $(date -u +%s)))
}

# ---------------------------------------------------------------------------
# Environment and the two changes of the test.
# ---------------------------------------------------------------------------

stage="$(output_raw stage)"
if [ "$stage" != adoption ]; then
  echo "Test T5 runs in the adoption stage. The current stage is $stage." >&2
  exit 1
fi

groups="$(output_json security_group_ids)"
vendor_cidr="$(output_raw vendor_cidr)"
data_port="$(json_value "$(output_json service_ports)" data)"
declare -A sg
for key in app data endpoints boundary; do
  sg[$key]="$(json_value "$groups" "$key")"
done
if [ -z "${sg[app]}" ] || [ -z "${sg[data]}" ] || [ -z "${sg[boundary]}" ]; then
  echo "Security group IDs are missing from the OpenTofu outputs." >&2
  exit 1
fi
group_list="$(printf '%s\n' "${sg[app]}" "${sg[data]}" "${sg[endpoints]}" "${sg[boundary]}" |
  sed '/^$/d' | paste -sd, -)"

# Change (a) targets the enclave rule that lets the application tier reach
# the data service. Its source is the security group of the application tier,
# and AWS does not turn a rule with a security group source into a rule with
# a CIDR source. The change points the rule to the security group of the
# integration boundary, which skips the application tier. Its description is
# kept, so only the source changes.
addr_a="module.enclave[0].aws_vpc_security_group_ingress_rule.flow[\"app-to-data-tcp-$data_port\"]"
state_a="$(cd "$ocir_env_dir" && "$ocir_tofu" state show -no-color "$addr_a" | tr -d '\r')"
rule_a="$(sed -n 's/^ *security_group_rule_id *= *"\(sgr-[0-9a-f]*\)"$/\1/p' <<<"$state_a")"
description_a="$(sed -n 's/^ *description *= *"\(.*\)"$/\1/p' <<<"$state_a")"
if [ -z "$rule_a" ]; then
  echo "No rule ID for $addr_a in the state." >&2
  exit 1
fi

declare -A label rule fix
label[a]="managed rule changed: data tier ingress from the integration boundary"
label[b]="rule created outside the code: SSH from the vendor network to the application tier"
rule[a]="$rule_a"
rule[b]=""
fix[a]="(cd $env_dir && $ocir_tofu apply -lock-timeout=5m)"
fix[b]=""
change_a="aws ec2 modify-security-group-rules --group-id ${sg[data]} --security-group-rules '[{\"SecurityGroupRuleId\":\"$rule_a\",\"SecurityGroupRule\":{\"IpProtocol\":\"tcp\",\"FromPort\":$data_port,\"ToPort\":$data_port,\"ReferencedGroupId\":\"${sg[boundary]}\",\"Description\":\"$description_a\"}}]'"
change_b="aws ec2 authorize-security-group-ingress --group-id ${sg[app]} --protocol tcp --port 22 --cidr $vendor_cidr"

# ---------------------------------------------------------------------------
# Detection cycle.
# ---------------------------------------------------------------------------

# Runs one detection cycle and sets:
#   plan_rc    exit code of the plan: 0 no change, 2 changes, 1 error
#   changes    one line per resource change reported by the plan
#   inventory  one line per security group rule in AWS, separated by tabs:
#              rule ID, group ID, egress, protocol, from port, to port, peer
#              (CIDR block, security group or prefix list) and description
#   unmanaged  the inventory lines whose rule ID is not in the state
#   failure    empty, or the step that failed. A failed cycle detects and
#              closes nothing, and the next cycle runs as planned, so an
#              expired AWS session can be renewed while the test runs.
# The state is read from the saved plan, so both come from the same moment.
# The plan file holds secrets of the synthetic environment and is deleted.
run_cycle() {
  local plan_file="$work/cycle.tfplan" state_ids=""
  rm -f "$plan_file"
  plan_rc=0
  failure=""
  inventory=""
  unmanaged=""
  (cd "$ocir_env_dir" && "$ocir_tofu" plan -detailed-exitcode -input=false -no-color \
    -lock-timeout=5m -out="$plan_file") >"$work/plan.txt" 2>&1 || plan_rc=$?
  tr -d '\r' <"$work/plan.txt" >"$work/plan-lf.txt"
  changes="$(grep -E '^  # .+ (will be|must be) ' "$work/plan-lf.txt" | sed 's/^  # //' || true)"

  if [ "$plan_rc" -eq 1 ] || [ ! -s "$plan_file" ]; then
    failure="running the plan"
  elif ! state_ids="$( (cd "$ocir_env_dir" && "$ocir_tofu" show -json "$plan_file") |
    { grep -oE '"security_group_rule_id":"sgr-[0-9a-f]+"' || true; } | cut -d'"' -f4 | sort -u)"; then
    failure="reading the state from the plan"
  elif ! inventory="$(aws ec2 describe-security-group-rules --filters "Name=group-id,Values=$group_list" \
    --query 'SecurityGroupRules[].[SecurityGroupRuleId,GroupId,IsEgress,IpProtocol,FromPort,ToPort,CidrIpv4 || CidrIpv6 || ReferencedGroupInfo.GroupId || PrefixListId,Description]' \
    --output text 2>&1 | tr -d '\r' | sort)"; then
    printf 'describe-security-group-rules failed:\n%s\n' "$inventory" >>"$work/plan-lf.txt"
    failure="reading the security group rules"
    inventory=""
  else
    unmanaged="$(awk -F'\t' 'FILENAME == ARGV[1] {known[$1]; next} $1 != "" && !($1 in known)' \
      <(printf '%s\n' "$state_ids") <(printf '%s\n' "$inventory"))"
  fi
  rm -f "$plan_file"
}

# Appends the details of the last cycle to the records file.
record_cycle() {
  {
    printf '\n== Cycle %s, %s to %s, plan exit code %s\n' "$cycle" "$(utc "$c_start")" "$(utc "$c_end")" "$plan_rc"
    grep -vE ': (Refreshing state|Reading)\.\.\.|: Read complete after ' "$work/plan-lf.txt" || true
    echo "-- Security group rules in AWS (rule, group, egress, protocol, from, to, peer, description):"
    printf '%s\n' "${inventory:-none}"
    echo "-- Rules not in the state:"
    printf '%s\n' "${unmanaged:-none}"
  } >>"$records"
}

# ---------------------------------------------------------------------------
# Detection loop.
# ---------------------------------------------------------------------------

offset_start="$(clock_offset)"
{
  echo "Test T5, stage $stage, started $stamp"
  echo "Clock offset at start (AWS minus local, seconds): $offset_start"
  echo "Security groups compared: $group_list"
  echo "Change (a): ${label[a]}"
  echo "  rule $rule_a ($addr_a)"
  echo "  change: $change_a"
  echo "  correction: ${fix[a]}"
  echo "Change (b): ${label[b]}"
  echo "  change: $change_b"
} >"$records"
echo "cycle,start_utc,end_utc,plan_exit_code,plan_changes,rules_not_in_state,change_a,change_b,status" >"$cycles_csv"

if [ "$offset_start" = unknown ]; then
  echo "Warning: the AWS clock could not be read. Check that the local clock is synchronized." >&2
elif [ "${offset_start#-}" -gt 2 ]; then
  echo "Warning: the local clock differs from the AWS clock by $offset_start seconds." >&2
fi

declare -A detected closed detected_cycle flag event correction
trail_start="$(utc $(($(date -u +%s) - 60)))"
start_epoch="$(date -u +%s)"
cycle=0
clean_epoch=""
while :; do
  cycle=$((cycle + 1))
  c_start="$(date -u +%s)"
  run_cycle
  c_end="$(date -u +%s)"

  flag[a]=no
  flag[b]=no
  found_b=""
  if [ -z "$failure" ]; then
    if grep -qF "$addr_a " <<<"$changes"; then flag[a]=yes; fi
    found_b="$(awk -F'\t' -v group="${sg[app]}" -v cidr="$vendor_cidr" \
      '$2 == group && $3 == "False" && $4 == "tcp" && $5 == 22 && $6 == 22 && $7 == cidr {print $1}' \
      <<<"$unmanaged" | sed -n 1p)"
    if [ -n "$found_b" ]; then flag[b]=yes; fi
  fi

  n_changes="$(count_lines "$changes")"
  n_unmanaged="$(count_lines "$unmanaged")"
  if [ -n "$failure" ]; then
    status=error
  elif [ "$plan_rc" -eq 0 ] && [ "$n_unmanaged" -eq 0 ]; then
    status=clean
  else
    status=drift
  fi
  echo "$cycle,$(utc "$c_start"),$(utc "$c_end"),$plan_rc,$n_changes,$n_unmanaged,${flag[a]},${flag[b]},$status" >>"$cycles_csv"
  record_cycle

  echo "Cycle $cycle ($(utc "$c_end")): $status, plan exit code $plan_rc, $n_changes plan changes, $n_unmanaged rules not in the state."
  if [ "$status" = error ]; then
    echo "  Failed while $failure. See the cycle in $records. The next cycle runs as planned."
  fi
  if [ -n "$changes" ]; then awk '{print "  plan: " $0}' <<<"$changes"; fi
  if [ -n "$unmanaged" ]; then awk '{print "  not in the state: " $0}' <<<"$unmanaged"; fi

  if [ "$cycle" -eq 1 ]; then
    if [ "$status" != clean ]; then
      echo "The first cycle must be clean. Correct the environment and start the test again." >&2
      exit 1
    fi
    echo
    echo "The environment matches the code. Make the two changes now, by hand, from another"
    echo "terminal with the same AWS profile and region:"
    echo
    echo "(a) ${label[a]}"
    echo "$change_a"
    echo
    echo "(b) ${label[b]}"
    echo "$change_b"
    echo
  fi

  for d in a b; do
    if [ -z "${detected[$d]:-}" ] && [ "${flag[$d]}" = yes ]; then
      detected[$d]="$c_end"
      detected_cycle[$d]="$cycle"
      if [ "$d" = b ]; then
        rule[b]="$found_b"
        fix[b]="aws ec2 revoke-security-group-ingress --group-id ${sg[app]} --security-group-rule-ids $found_b"
      fi
      echo
      echo "Change ($d) detected in cycle $cycle. Correct it by hand now:"
      echo "${fix[$d]}"
      echo
      printf '\nChange (%s) detected in cycle %s, rule %s. Correction: %s\n' \
        "$d" "$cycle" "${rule[$d]}" "${fix[$d]}" >>"$records"
    elif [ -n "${detected[$d]:-}" ] && [ -z "${closed[$d]:-}" ] && [ "$status" != error ] &&
      [ "${flag[$d]}" = no ]; then
      closed[$d]="$c_end"
      echo "Change ($d) is no longer reported (cycle $cycle)."
    fi
  done

  if [ -n "${closed[a]:-}" ] && [ -n "${closed[b]:-}" ] && [ "$status" = clean ]; then
    clean_epoch="$c_end"
    break
  fi
  if [ "$cycle" -ge "$max_cycles" ]; then
    echo "Stopped after $max_cycles cycles without closing both changes. Cycles are in $cycles_csv." >&2
    exit 1
  fi

  next=$((start_epoch + cycle * interval))
  now="$(date -u +%s)"
  if [ "$next" -gt "$now" ]; then sleep $((next - now)); fi
done

# ---------------------------------------------------------------------------
# Verification: the clean cycle above and the network tests T2 and T3.
# ---------------------------------------------------------------------------

echo
echo "Both changes are closed and cycle $cycle is clean. Running the network tests again..."
net_rc=0
"$here/run-network-tests.sh" "$out_dir" | tee "$work/network.txt" || net_rc=$?
net_end="$(date -u +%s)"
net_csv="$(sed -n 's/^  saved to //p' "$work/network.txt" | sed -n '$p')"
net_total=0
net_matched=0
if [ -n "$net_csv" ] && [ -f "$net_csv" ]; then
  read -r net_total net_matched < <(awk -F, '$1 == "T2" || $1 == "T3" {n++; if ($11 == "MATCH") m++}
    END {print n + 0, m + 0}' "$net_csv")
fi
net_ok=no
if [ "$net_rc" -eq 0 ] && [ "$net_total" -gt 0 ] && [ "$net_matched" -eq "$net_total" ]; then net_ok=yes; fi
printf '\n== Verification\nClean cycle %s at %s\nNetwork tests ended %s with exit code %s: T2 and T3 %s of %s MATCH (%s)\n' \
  "$cycle" "$(utc "$clean_epoch")" "$(utc "$net_end")" "$net_rc" "$net_matched" "$net_total" "${net_csv:-no file}" >>"$records"

# ---------------------------------------------------------------------------
# Event and correction times from the CloudTrail event history.
# ---------------------------------------------------------------------------

# Prints the CloudTrail events with the given name since the start of the run
# whose record contains the given text, oldest first, one per line:
# event time|event ID|event name|user ARN|user agent. Events that ended in an
# error are left out. The full records are kept in the work directory.
trail_events() {
  local name="$1" needle="$2" event
  aws cloudtrail lookup-events --start-time "$trail_start" \
    --lookup-attributes "AttributeKey=EventName,AttributeValue=$name" \
    --query "Events[?contains(CloudTrailEvent, '$needle')].[CloudTrailEvent]" \
    --output text | tr -d '\r' >"$work/trail-$name.txt"
  while IFS= read -r event; do
    if [ -z "$event" ] || [ "$event" = None ] || grep -q '"errorCode"' <<<"$event"; then continue; fi
    printf '%s|%s|%s|%s|%s\n' "$(json_value "$event" eventTime | sed -n 1p)" \
      "$(json_value "$event" eventID | sed -n 1p)" "$name" \
      "$(json_value "$event" arn | sed -n 1p)" "$(json_value "$event" userAgent | sed -n 1p)"
  done <"$work/trail-$name.txt" | sort
}

echo "Reading the CloudTrail event history (up to 20 minutes)..."
detected_a_utc="$(utc "${detected[a]}")"
for _ in $(seq 40); do
  modify_a="$(trail_events ModifySecurityGroupRules "$rule_a")"
  authorize_b="$(trail_events AuthorizeSecurityGroupIngress "${rule[b]}")"
  revoke_b="$(trail_events RevokeSecurityGroupIngress "${rule[b]}")"
  # Change (a) and its correction are both ModifySecurityGroupRules calls on
  # the same rule: the first one is the change, and the first one after the
  # detection is the correction.
  event[a]="$(sed -n 1p <<<"$modify_a")"
  correction[a]="$(awk -F'|' -v t="$detected_a_utc" '$1 > t' <<<"$modify_a" | sed -n 1p)"
  event[b]="$(sed -n 1p <<<"$authorize_b")"
  correction[b]="$(sed -n 1p <<<"$revoke_b")"
  if [ -n "${event[a]}" ] && [ -n "${correction[a]}" ] && [ -n "${event[b]}" ] && [ -n "${correction[b]}" ]; then
    break
  fi
  sleep 30
done
offset_end="$(clock_offset)"
{
  printf '\n== CloudTrail events (time|event ID|name|user|user agent)\n'
  printf 'change (a): %s\ncorrection (a): %s\n' "${event[a]:-not found}" "${correction[a]:-not found}"
  printf 'change (b): %s\ncorrection (b): %s\n' "${event[b]:-not found}" "${correction[b]:-not found}"
  echo "Clock offset at end (AWS minus local, seconds): $offset_end"
  for name in ModifySecurityGroupRules AuthorizeSecurityGroupIngress RevokeSecurityGroupIngress; do
    printf '\n-- %s records\n' "$name"
    cat "$work/trail-$name.txt"
  done
} >>"$records"

# ---------------------------------------------------------------------------
# Results: two points of detection latency and two of remediation cycle time.
# ---------------------------------------------------------------------------

echo "drift,change,rule_id,event_time_utc,event_id,detected_time_utc,detection_cycle,corrected_time_utc,correction_event_id,closed_time_utc,verified_time_utc,detection_latency_seconds,remediation_cycle_seconds,result,detail" >"$csv"
passed=0
echo
for d in a b; do
  IFS='|' read -r event_time event_id _ <<<"${event[$d]:-}"
  IFS='|' read -r corrected_time correction_id _ <<<"${correction[$d]:-}"
  detected_utc="$(utc "${detected[$d]}")"
  closed_utc="$(utc "${closed[$d]}")"
  verified_utc=""
  latency=""
  remediation=""
  problems=()

  if [ -n "$event_time" ]; then
    latency=$((${detected[$d]} - $(date -u -d "$event_time" +%s)))
    if [ "$latency" -lt 0 ]; then problems+=("event after detection: check the clocks"); fi
  else
    problems+=("change event not found in CloudTrail")
  fi
  if [ -z "$corrected_time" ]; then
    problems+=("correction event not found in CloudTrail")
  elif [[ $corrected_time > $closed_utc ]]; then
    problems+=("correction after the cycle that closed the change: check the clocks")
  fi
  if [ "$net_ok" = yes ]; then
    verified_utc="$(utc "$net_end")"
    remediation=$((net_end - ${detected[$d]}))
  else
    problems+=("network tests T2 and T3 not all MATCH")
  fi

  if [ "${#problems[@]}" -eq 0 ]; then
    result=PASS
    passed=$((passed + 1))
  else
    result=FAIL
  fi
  detail="clean cycle $cycle at $(utc "$clean_epoch"), T2 and T3 $net_matched of $net_total MATCH, clock offset $offset_start and $offset_end s"
  if [ "${#problems[@]}" -gt 0 ]; then
    prefix="$(printf '%s, ' "${problems[@]}")"
    detail="${prefix%, }. $detail"
  fi
  echo "$d,${label[$d]},${rule[$d]},$event_time,$event_id,$detected_utc,${detected_cycle[$d]},$corrected_time,$correction_id,$closed_utc,$verified_utc,$latency,$remediation,$result,\"$detail\"" >>"$csv"

  echo "Change ($d): ${label[$d]}"
  echo "  event ${event_time:-not found}, detected $detected_utc (cycle ${detected_cycle[$d]}), corrected ${corrected_time:-not found}, verified ${verified_utc:-no}"
  echo "  detection latency ${latency:-?} s, remediation cycle ${remediation:-?} s, $result"
done

echo
echo "T5: 2 changes, PASS $passed, FAIL $((2 - passed))"
echo "  saved to $csv"
echo "  cycles in $cycles_csv"
echo "  records in $records"
