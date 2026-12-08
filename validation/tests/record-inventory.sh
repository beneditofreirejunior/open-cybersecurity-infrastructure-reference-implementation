#!/usr/bin/env bash
# Records the inventory that the measurement method reads in each stage: the
# paths open into and inside the enclave, the paths opened by the integration
# boundary, the client certificate accepted from the vendor, the retention of
# each flow log group, the vendor connections, and, for each transaction
# workload, its subnet, network ACL and security group ingress rules. Run it
# after record-manifest.sh, before the tests of the stage. The script changes
# nothing in the environment.
#
# Each run saves a text file with the records and a CSV file with one line
# per transaction workload (the payment application and the data service).
# In the CSV file:
#   in_enclave is yes when the subnet carries the Component tag set by the
#   enclave module
#   acl_allows_all is yes when an ingress entry of the network ACL allows
#   every protocol from any address
#   an ingress rule is documented when an entry of allowed_flows or
#   vendor_flows has a description and names the same destination (the tier
#   or its subnet), protocol and port
#   covered is yes when the workload is in the enclave, its network ACL does
#   not allow all, no ingress rule is open to the internet, and every ingress
#   rule is documented
# The files contain resource IDs but not the AWS account ID.
#
# Usage: validation/tests/record-inventory.sh [output directory]
#
# Requires the AWS CLI v2 with credentials for the account of the reference
# environment, and OpenTofu with the environment already applied. Set
# TOFU=terraform to use Terraform instead.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=validation/tests/lib.sh
source "$here/lib.sh"

out_dir="${1:-$here/results}"
mkdir -p "$out_dir"
stage="$(output_raw stage)"
ids="$(output_json instance_ids)"
log_groups="$(output_json flow_log_groups)"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
records="$out_dir/inventory-$stage-$stamp.txt"
csv="$out_dir/inventory-$stage-$stamp.csv"

# Prints each string of a list output on its own line. The JSON form escapes
# the characters < > and &, so they are restored here.
output_list() {
  local json
  json="$(cd "$ocir_env_dir" && "$ocir_tofu" output -json "$1")" || return 1
  { grep -oE '"([^"\\]|\\.)*"' <<<"${json//$'\r'/}" || true; } |
    sed 's/^"//; s/"$//; s/\\u003c/</g; s/\\u003e/>/g; s/\\u0026/\&/g; s/\\"/"/g; s/\\\\/\\/g'
}

flows="$(output_list allowed_flows)"
vendor_flows="$(output_list vendor_flows)"
# Destination, protocol and port of every path that has a description.
declared="$(printf '%s\n%s\n' "$flows" "$vendor_flows" |
  sed -n 's/.*-> \([^ ]*\) \([A-Z0-9]*\)\/\([0-9]*\): ..*/\1 \2 \3/p')"
# The state keeps no output whose value is null, so this one is missing in
# the baseline stage.
all_outputs="$(cd "$ocir_env_dir" && "$ocir_tofu" output -json)"
if grep -q '"vendor_certificate"' <<<"$all_outputs"; then
  certificate="$(cd "$ocir_env_dir" && "$ocir_tofu" output vendor_certificate | tr -d '\r')"
else
  certificate="none in this stage"
fi

# Succeeds when an ingress rule matches a documented path.
# Usage: documented <tier> <subnet cidr> <protocol> <from port> <to port>
documented() {
  local protocol
  protocol="$(tr '[:lower:]' '[:upper:]' <<<"$3")"
  [ "$4" = "$5" ] || return 1
  grep -qxF -e "$1 $protocol $4" -e "$2 $protocol $4" <<<"$declared"
}

{
  echo "Inventory, stage $stage, recorded $stamp"
  echo
  echo "== Paths open into or inside the enclave (allowed_flows)"
  echo "${flows:-none}"
  echo
  echo "== Paths opened by the integration boundary (vendor_flows)"
  echo "${vendor_flows:-none}"
  echo
  echo "== Client certificate accepted from the vendor (vendor_certificate)"
  echo "$certificate"
  echo
  echo "== Flow log groups (name, retention in days)"
  for key in baseline enclave boundary; do
    name="$(json_value "$log_groups" "$key")"
    [ -n "$name" ] || continue
    line="$(aws logs describe-log-groups --log-group-name-prefix "$name" \
      --query "logGroups[?logGroupName=='$name'].[logGroupName,retentionInDays]" --output text | tr -d '\r')"
    retention="$(cut -f2 <<<"$line")"
    if [ -z "$line" ]; then
      echo "$name not found"
    elif [ "$retention" = None ]; then
      echo "$name never expires"
    else
      echo "$name $retention"
    fi
  done
} >"$records"

app_id="$(json_value "$ids" app)"
if [ -z "$app_id" ]; then
  echo "No instance ID for app in the OpenTofu outputs." >&2
  exit 1
fi
vpc="$(aws ec2 describe-instances --instance-ids "$app_id" \
  --query 'Reservations[0].Instances[0].VpcId' --output text | tr -d '\r')"
{
  echo
  echo "== VPC peering connections of the institution VPC $vpc (connection, requester CIDR, accepter CIDR)"
  aws ec2 describe-vpc-peering-connections --filters Name=status-code,Values=active \
    --query "VpcPeeringConnections[?AccepterVpcInfo.VpcId=='$vpc' || RequesterVpcInfo.VpcId=='$vpc'].[VpcPeeringConnectionId,RequesterVpcInfo.CidrBlock,AccepterVpcInfo.CidrBlock]" \
    --output text | tr -d '\r' | tr '\t' ' '
} >>"$records"

echo "workload,instance_id,private_ip,subnet_id,subnet_cidr,in_enclave,network_acl_id,acl_allows_all,ingress_rules,ingress_open_to_internet,ingress_undocumented,covered" >"$csv"
covered_count=0
for role in app data; do
  id="$(json_value "$ids" "$role")"
  if [ -z "$id" ]; then
    echo "No instance ID for $role in the OpenTofu outputs." >&2
    exit 1
  fi

  line="$(aws ec2 describe-instances --instance-ids "$id" \
    --query 'Reservations[0].Instances[0].[SubnetId,PrivateIpAddress]' --output text | tr -d '\r')"
  read -r subnet private_ip <<<"$line"
  groups="$(aws ec2 describe-instances --instance-ids "$id" \
    --query 'Reservations[0].Instances[0].SecurityGroups[].GroupId' --output text | tr -d '\r' | tr '\t' ',')"
  line="$(aws ec2 describe-subnets --subnet-ids "$subnet" \
    --query "Subnets[0].[CidrBlock, Tags[?Key=='Component'].Value | [0]]" --output text | tr -d '\r')"
  read -r subnet_cidr component <<<"$line"
  in_enclave=no
  [ "$component" = network-segmentation-enclave ] && in_enclave=yes

  acl="$(aws ec2 describe-network-acls --filters "Name=association.subnet-id,Values=$subnet" \
    --query 'NetworkAcls[0].NetworkAclId' --output text | tr -d '\r')"
  entries="$(aws ec2 describe-network-acls --network-acl-ids "$acl" \
    --query 'NetworkAcls[0].Entries[?!Egress].[RuleNumber,RuleAction,Protocol,CidrBlock || Ipv6CidrBlock,PortRange.From,PortRange.To]' \
    --output text | tr -d '\r' | sort -n)"
  acl_allows_all=no
  if awk -F'\t' '$2 == "allow" && $3 == "-1" && ($4 == "0.0.0.0/0" || $4 == "::/0") {found = 1} END {exit !found}' <<<"$entries"; then
    acl_allows_all=yes
  fi

  rules="$(aws ec2 describe-security-group-rules --filters "Name=group-id,Values=$groups" \
    --query 'SecurityGroupRules[?!IsEgress].[SecurityGroupRuleId,GroupId,IpProtocol,FromPort,ToPort,CidrIpv4 || CidrIpv6 || ReferencedGroupInfo.GroupId || PrefixListId,Description]' \
    --output text | tr -d '\r')"
  n_rules=0
  n_open=0
  n_undocumented=0
  rule_lines=""
  while IFS=$'\t' read -r rule_id group protocol from to peer description; do
    [ -n "$rule_id" ] || continue
    n_rules=$((n_rules + 1))
    case "$peer" in
      0.0.0.0/0 | ::/0) n_open=$((n_open + 1)) ;;
    esac
    is_documented=no
    if documented "$role" "$subnet_cidr" "$protocol" "$from" "$to"; then
      is_documented=yes
    else
      n_undocumented=$((n_undocumented + 1))
    fi
    rule_lines+="$rule_id, $group, $protocol, $from, $to, $peer, $description, $is_documented"$'\n'
  done <<<"$rules"

  covered=no
  if [ "$in_enclave" = yes ] && [ "$acl_allows_all" = no ] && [ "$n_open" -eq 0 ] && [ "$n_undocumented" -eq 0 ]; then
    covered=yes
    covered_count=$((covered_count + 1))
  fi
  echo "$role,$id,$private_ip,$subnet,$subnet_cidr,$in_enclave,$acl,$acl_allows_all,$n_rules,$n_open,$n_undocumented,$covered" >>"$csv"

  {
    echo
    echo "== Workload $role ($id, $private_ip)"
    echo "Subnet $subnet $subnet_cidr, Component tag: $component"
    echo "Network ACL $acl ingress entries (rule, action, protocol, source, from port, to port):"
    tr '\t' ' ' <<<"$entries"
    echo "Security groups: $groups"
    echo "Ingress rules (rule, group, protocol, from port, to port, source, description, documented):"
    if [ -n "$rule_lines" ]; then printf '%s' "$rule_lines"; else echo none; fi
  } >>"$records"
done

echo "$stage: 2 transaction workloads, covered $covered_count"
echo "  saved to $csv"
echo "  records in $records"
