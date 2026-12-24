#!/bin/bash
# Prints security findings and alarms for the AWS account in the environment.
# Usage: aws-vault exec <read-only profile> -- bash aws_review.sh <UTC ISO 8601 start> <region>...
set -uo pipefail

start="${1:?usage: aws_review.sh <UTC ISO 8601 start> <region>...}"
shift
[ $# -gt 0 ] || { echo "at least one region is required" >&2; exit 1; }
start_ms="$(date -j -u -f %Y-%m-%dT%H:%M:%SZ "$start" +%s)000" || exit 1
account="$(aws sts get-caller-identity --query Account --output text)" || exit 1

events="ConsoleLogin CreateAccessKey CreateUser CreateLoginProfile AttachUserPolicy
PutUserPolicy AttachRolePolicy UpdateAssumeRolePolicy StopLogging DeleteTrail
DeleteDetector AuthorizeSecurityGroupIngress PutBucketPolicy PutBucketPublicAccessBlock
DeleteBucketPublicAccessBlock ModifyDBSnapshotAttribute ModifySnapshotAttribute
DeactivateMFADevice"

# Prints a result, "none" when the call succeeded with no rows, or the error.
# An unlabeled blank would look the same for an empty result and a denied call.
show() {
  local label="$1" result
  shift
  if ! result="$("$@" 2>&1)"; then
    echo "$label: FAILED: $(echo "$result" | tr '\n' ' ' | cut -c1-250)"
  elif [ -z "$result" ] || [ "$result" = "None" ]; then
    echo "$label: none"
  else
    echo "$label:"
    echo "$result" | cut -c1-300 | sed 's/^/  /'
  fi
}

lookup() {
  aws cloudtrail lookup-events --region "$1" --start-time "$start" --max-items 20 \
    --lookup-attributes "AttributeKey=$2,AttributeValue=$3" --output json |
    jq -r '.Events[]? | (.CloudTrailEvent | fromjson) as $e
      | [.EventTime, .EventName, (.Username // $e.userIdentity.arn // "-"),
         $e.sourceIPAddress, ($e.errorCode // "ok"),
         ($e.requestParameters | tostring | .[0:120])] | join(" | ")'
}

guardduty() {
  local region="$1" detectors detector ids
  if ! detectors="$(aws guardduty list-detectors --region "$region" --query 'DetectorIds[]' --output text 2>&1)"; then
    echo "GuardDuty: FAILED: $(echo "$detectors" | tr '\n' ' ' | cut -c1-250)"
    return
  fi
  [ -n "$detectors" ] || { echo "GuardDuty: NOT ENABLED"; return; }
  for detector in $detectors; do
    show "GuardDuty status" aws guardduty get-detector --region "$region" \
      --detector-id "$detector" --query Status --output text
    if ! ids="$(aws guardduty list-findings --region "$region" --detector-id "$detector" \
      --finding-criteria "{\"Criterion\":{\"updatedAt\":{\"Gte\":$start_ms}}}" \
      --max-items 50 --query 'FindingIds' --output json 2>&1)"; then
      echo "GuardDuty findings: FAILED: $(echo "$ids" | tr '\n' ' ' | cut -c1-250)"
      continue
    fi
    ids="$(echo "$ids" | jq -r '.[]?')"
    [ -n "$ids" ] || { echo "GuardDuty findings: none"; continue; }
    # Finding IDs are deliberately unquoted so each becomes its own argument.
    show "GuardDuty findings" aws guardduty get-findings --region "$region" \
      --detector-id "$detector" --finding-ids $ids --output text \
      --query 'Findings[].[Severity,Type,UpdatedAt,Service.Count,Service.Archived,Title]'
  done
}

review_region() {
  local region="$1" event
  echo "=== $account $region (since $start)"
  guardduty "$region"
  show "Alarms firing" aws cloudwatch describe-alarms --region "$region" --state-value ALARM \
    --query 'MetricAlarms[].[StateUpdatedTimestamp,AlarmName]' --output text
  show "RDS not available" aws rds describe-db-instances --region "$region" --output text \
    --query "DBInstances[?DBInstanceStatus!='available'].[DBInstanceIdentifier,DBInstanceStatus]"
  show "CloudTrail root activity" lookup "$region" Username root
  # CloudTrail allows two lookups per second in each region.
  for event in $events; do
    show "CloudTrail $event" lookup "$region" EventName "$event"
    sleep 0.5
  done
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
for region in "$@"; do
  review_region "$region" >"$tmp/$region" 2>&1 &
done
wait
for region in "$@"; do cat "$tmp/$region"; done
