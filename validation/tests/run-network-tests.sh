#!/usr/bin/env bash
# Network tests of the reference environment: T0 in the baseline stage, and
# T1, T2, T3, T4 and T9 in the adoption stage. Each probe runs on an instance
# through AWS Systems Manager (network-probe.sh). Its result is then compared
# with the flow logs of the stage. At the integration boundary, it is also
# compared with the proxy log, which is read from the proxy console through
# the EC2 API because the proxy has no shell access. Nothing is changed in
# the environment.
#
# Each run saves one CSV file and, next to it, the flow log records and proxy
# log lines that were used. These records contain the AWS account ID. Keep
# them with the private evidence.
#
# Usage: validation/tests/run-network-tests.sh [output directory]
#
# Requires the AWS CLI v2 with credentials for the account of the reference
# environment (AWS_PROFILE and AWS_REGION), and OpenTofu with the environment
# already applied. Set TOFU=terraform to use Terraform instead.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=validation/tests/lib.sh
source "$here/lib.sh"

out_dir="${1:-$here/results}"
mkdir -p "$out_dir"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
since_ms=$((($(date -u +%s) - 120) * 1000))

# Destinations outside the integration contract: an address from the range
# reserved for documentation (RFC 5737), so the internet probe never reaches a
# real server, and the SSH port, which no integration allows.
internet_ip=192.0.2.10
internet_port=443
other_port=22

stage="$(output_raw stage)"
ids="$(output_json instance_ids)"
ips="$(output_json private_ips)"
ports="$(output_json service_ports)"
logs="$(output_json flow_log_groups)"

declare -A id ip group
for role in vendor app data proxy; do
  id[$role]="$(json_value "$ids" "$role")"
  ip[$role]="$(json_value "$ips" "$role")"
done
for key in baseline enclave boundary; do
  group[$key]="$(json_value "$logs" "$key")"
done
app_port="$(json_value "$ports" app)"
data_port="$(json_value "$ports" data)"
boundary_port="$(json_value "$ports" boundary)"

# One row per check:
# test|path|source|destination|host|port|probe|expected|flow log group|expected flow log action|proxy log event
if [ "$stage" = baseline ]; then
  mapfile -t rows <<EOF
T0|vendor-to-app-direct|vendor|app|${ip[app]}|$app_port|http|http 200|baseline|ACCEPT|-
T0|vendor-to-data-direct|vendor|data|${ip[data]}|$data_port|http|http 200|baseline|ACCEPT|-
T0|vendor-to-app-other-port|vendor|app|${ip[app]}|$other_port|tcp|open|baseline|ACCEPT|-
T0|app-to-internet|app|internet|$internet_ip|$internet_port|tcp|blocked|baseline|REJECT|-
EOF
else
  if [ -z "${id[proxy]}" ]; then
    echo "No proxy instance in the OpenTofu outputs." >&2
    exit 1
  fi
  mapfile -t rows <<EOF
T1|vendor-to-boundary-issued-certificate|vendor|proxy|${ip[proxy]}|$boundary_port|https-issued|http 200|boundary|ACCEPT|accepted
T1|boundary-to-app-relay|proxy|app|${ip[app]}|$app_port|-|-|enclave|ACCEPT|-
T9|vendor-to-boundary-no-certificate|vendor|proxy|${ip[proxy]}|$boundary_port|https-none|tls-rejected|-|-|rejected
T9|vendor-to-boundary-untrusted-certificate|vendor|proxy|${ip[proxy]}|$boundary_port|https-untrusted|tls-rejected|-|-|rejected
T2|vendor-to-data-direct|vendor|data|${ip[data]}|$data_port|http|blocked|enclave|REJECT|-
T2|vendor-to-app-direct|vendor|app|${ip[app]}|$app_port|http|blocked|enclave|REJECT|-
T3|vendor-to-boundary-other-port|vendor|proxy|${ip[proxy]}|$other_port|tcp|blocked|boundary|REJECT|-
T4|app-to-internet|app|internet|$internet_ip|$internet_port|tcp|blocked|enclave|REJECT|-
EOF
fi

csv="$out_dir/network-$stage-$stamp.csv"
records="$out_dir/network-$stage-$stamp-records.txt"
echo "Network tests, stage $stage, started $stamp" >"$records"

# 1. Probes, grouped by the instance they run from.
declare -A observed detail t_start t_end
for role in vendor app; do
  args=()
  for row in "${rows[@]}"; do
    IFS='|' read -r _ path src _ host port kind _ <<<"$row"
    if [ "$src" = "$role" ] && [ "$kind" != - ]; then
      args+=("$path $kind $host $port")
    fi
  done
  [ "${#args[@]}" -gt 0 ] || continue

  echo "Running ${#args[@]} probes from $role (${id[$role]})..."
  wait_for_ssm "${id[$role]}" "$role"
  raw="$(run_on_instance "${id[$role]}" "$role" "Reference environment network tests ($stage, $role)" \
    "$(remote_script "$here/network-probe.sh" ocir-network-probe.sh "${args[@]}")")"
  printf '\n== Probes from %s\n%s\n' "$role" "$raw" >>"$records"

  while IFS='|' read -r tag path obs det start end; do
    [ "$tag" = PROBE ] || continue
    observed[$path]="$obs"
    detail[$path]="$det"
    t_start[$path]="$start"
    t_end[$path]="$end"
  done <<<"$raw"
done

# 2. Proxy log: accepted and rejected handshakes, matched to each probe by time.
proxy_lines=""
fetch_proxy_lines() {
  aws ec2 get-console-output --instance-id "${id[proxy]}" --latest --query Output --output text |
    tr -d '\r' |
    { grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z [A-Z]+ (accepted client certificate|rejected handshake) .*' || true; }
}

proxy_count() {
  local event="$1" path="$2" pattern ts rest epoch n=0
  case "$event" in
    accepted) pattern="accepted client certificate simulated-vendor from ${ip[vendor]}" ;;
    rejected) pattern="rejected handshake from ${ip[vendor]}:" ;;
  esac
  while read -r ts _ rest; do
    [[ $rest == *"$pattern"* ]] || continue
    epoch="$(date -u -d "$ts" +%s 2>/dev/null)" || continue
    if [ "$epoch" -ge $((${t_start[$path]:-0} - 1)) ] && [ "$epoch" -le $((${t_end[$path]:-0} + 1)) ]; then
      n=$((n + 1))
    fi
  done <<<"$proxy_lines"
  echo "$n"
}

if [ "$stage" = adoption ]; then
  echo "Reading the proxy log from the instance console (up to 5 minutes)..."
  for _ in $(seq 20); do
    proxy_lines="$(fetch_proxy_lines)"
    missing=0
    for row in "${rows[@]}"; do
      IFS='|' read -r _ path _ _ _ _ _ _ _ _ event <<<"$row"
      if [ "$event" != - ] && [ "$(proxy_count "$event" "$path")" -eq 0 ]; then missing=1; fi
    done
    [ "$missing" -eq 0 ] && break
    sleep 15
  done
  printf '\n== Proxy log lines (instance console)\n%s\n' "$proxy_lines" >>"$records"
fi

# 3. Flow logs: records of each checked path since the start of the run.
flow_records() {
  aws logs filter-log-events --log-group-name "$1" --start-time "$since_ms" \
    --filter-pattern "[version, account, eni, srcaddr = \"$2\", dstaddr = \"$3\", srcport, dstport = $4, protocol, packets, bytes, start, end, action, status]" \
    --query 'events[].message' --output text |
    tr -d '\r' | tr '\t' '\n' | sed '/^$/d; /^None$/d'
}

echo "Waiting for the flow log records (up to 15 minutes)..."
declare -A flow
for _ in $(seq 30); do
  missing=0
  for row in "${rows[@]}"; do
    IFS='|' read -r _ path src _ host port _ _ key _ _ <<<"$row"
    [ "$key" != - ] || continue
    flow[$path]="$(flow_records "${group[$key]}" "${ip[$src]}" "$host" "$port")"
    [ -n "${flow[$path]}" ] || missing=1
  done
  [ "$missing" -eq 0 ] && break
  sleep 30
done

# 4. Results of each check.
echo "test_id,path,source,destination,probe,expected,observed,expected_flow_log,observed_flow_log,proxy_log,result,detail" >"$csv"
matched=0
mismatched=0
for row in "${rows[@]}"; do
  IFS='|' read -r test path src dst host port kind expected key want_flow event <<<"$row"
  ok=1

  got="-"
  if [ "$kind" != - ]; then
    got="${observed[$path]:-no result}"
    [ "$got" = "$expected" ] || ok=0
  fi

  actions="-"
  if [ "$key" != - ]; then
    printf '\n== Flow log records: %s (%s, %s -> %s:%s)\n%s\n' \
      "$path" "${group[$key]}" "${ip[$src]}" "$host" "$port" "${flow[$path]:-none}" >>"$records"
    actions="$(awk '{print $13}' <<<"${flow[$path]:-}" | sed '/^$/d' | sort -u | paste -sd+ -)"
    actions="${actions:-none}"
    [ "$actions" = "$want_flow" ] || ok=0
  fi

  proxy="-"
  if [ "$event" != - ]; then
    count="$(proxy_count "$event" "$path")"
    proxy="$event $count"
    [ "$count" -ge 1 ] || ok=0
  fi

  if [ "$ok" -eq 1 ]; then
    result=MATCH
    matched=$((matched + 1))
  else
    result=MISMATCH
    mismatched=$((mismatched + 1))
  fi
  echo "$test,$path,$src ${ip[$src]},$dst $host:$port,$kind,$expected,$got,$want_flow,$actions,$proxy,$result,\"${detail[$path]:-}\"" >>"$csv"
done

echo "$stage: ${#rows[@]} checks, MATCH $matched, MISMATCH $mismatched"
echo "  saved to $csv"
echo "  records in $records"
