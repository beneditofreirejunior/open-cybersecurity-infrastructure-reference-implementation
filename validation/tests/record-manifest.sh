#!/usr/bin/env bash
# Records what a validation run used: the repository commit and whether the
# working tree was clean, the tool versions, the AWS account and region, the
# AWS identity that ran the tests, and the image of each reference instance.
# Run it after each apply, before the tests of the stage. The validation notes
# refer to the commit recorded here.
#
# The manifest includes the AWS account ID. Keep it with the private evidence.
#
# Usage: validation/tests/record-manifest.sh [output directory]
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
repo="$(git -C "$here" rev-parse --show-toplevel)"
stage="$(output_raw stage)"
ids="$(output_json instance_ids)"
stamp="$(date -u +%Y%m%dT%H%M%SZ)"
file="$out_dir/manifest-$stage-$stamp.txt"

changes="$(git -C "$repo" status --porcelain)"
if [ -z "$changes" ]; then
  tree="clean"
else
  tree="modified (not valid for the official run):
$changes"
  echo "Warning: the working tree has changes that are not committed." >&2
fi

providers="$(awk '/^provider / {gsub(/"/, "", $2); p = $2} /^  version / {gsub(/"/, "", $3); print "  " p " " $3}' \
  "$ocir_env_dir/.terraform.lock.hcl")"

{
  echo "Reference environment validation run"
  echo "Recorded (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Stage: $stage"
  echo "Repository commit: $(git -C "$repo" rev-parse HEAD)"
  echo "Working tree: $tree"
  echo "OpenTofu or Terraform: $("$ocir_tofu" version | head -n 1)"
  echo "Providers (lock file):"
  echo "$providers"
  echo "AWS CLI: $(aws --version 2>&1)"
  echo "Runner: $(uname -sr), $(sed -n 's/^PRETTY_NAME="\(.*\)"$/\1/p' /etc/os-release)"
  echo "AWS account: $(aws sts get-caller-identity --query Account --output text | tr -d '\r')"
  echo "Operator (AWS identity): $(aws sts get-caller-identity --query Arn --output text | tr -d '\r')"
  echo "Region: ${AWS_REGION:-$(aws configure get region)}"
  echo "Instances:"
  for role in vendor app data proxy; do
    instance="$(json_value "$ids" "$role")"
    [ -n "$instance" ] || continue
    read -r image type < <(aws ec2 describe-instances --instance-ids "$instance" \
      --query 'Reservations[0].Instances[0].[ImageId,InstanceType]' --output text | tr -d '\r')
    image_name="$(aws ec2 describe-images --image-ids "$image" \
      --query 'Images[0].Name' --output text | tr -d '\r')"
    echo "  $role $instance $type $image $image_name"
  done
} >"$file"

cat "$file"
echo "  saved to $file"
