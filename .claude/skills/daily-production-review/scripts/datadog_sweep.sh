#!/bin/bash
# Prints alerting monitors, error logs compared with a week earlier, and new error types.
# Usage: datadog_sweep.sh <UTC ISO 8601 start> <UTC ISO 8601 end> [env]
set -uo pipefail

start="${1:?usage: datadog_sweep.sh <start> <end> [env]}"
end="${2:?usage: datadog_sweep.sh <start> <end> [env]}"
env="${3:-production}"
fmt=%Y-%m-%dT%H:%M:%SZ
base_start="$(date -j -u -v-7d -f "$fmt" "$start" +"$fmt")" || exit 1
base_end="$(date -j -u -v-7d -f "$fmt" "$end" +"$fmt")" || exit 1
start_ms="$(date -j -u -f "$fmt" "$start" +%s)000"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pup auth refresh >/dev/null 2>&1

count_errors() {
  pup logs aggregate --query="env:$env status:error" --from="$2" --to="$3" \
    --storage=indexes --compute=count --group-by="$1" --limit=100
}

pup monitors search --query='status:alert' --per-page=100 >"$tmp/monitors" 2>"$tmp/monitors.err" &
for field in service @error.kind; do
  count_errors "$field" "$start" "$end" >"$tmp/$field.now" 2>"$tmp/$field.now.err" &
  count_errors "$field" "$base_start" "$base_end" >"$tmp/$field.base" 2>"$tmp/$field.base.err" &
done
for persona in BACKEND BROWSER; do
  pup error-tracking issues search --query="env:$env" --from="$start" --to="$end" \
    --persona="$persona" --order-by=FIRST_SEEN --state=OPEN --limit=30 \
    >"$tmp/$persona" 2>"$tmp/$persona.err" &
done
wait

failed() { echo "FAILED: $(cat "$@" 2>/dev/null | tr '\n' ' ' | cut -c1-300)"; }

echo "=== Alerting monitors"
jq -r '.data.monitors | sort_by(-(.last_triggered_ts // 0))[]
  | "\((.last_triggered_ts // 0) | todate) \(.id) \(.name[0:140])"' "$tmp/monitors" 2>/dev/null ||
  failed "$tmp/monitors.err" "$tmp/monitors"

for field in service @error.kind; do
  echo "=== Error logs by $field: this window, a week earlier"
  jq -rs --arg f "$field" '
    map([.data.buckets[] | {key: (.by[$f] | tostring), value: .computes.c0}] | from_entries) as [$now, $base]
    | [$now | to_entries[] | {k: .key, n: .value, b: ($base[.key] // 0)}]
    | sort_by(-(.n - .b))[:25][] | "\(.n)\t\(.b)\t\(.k[0:140])"' \
    "$tmp/$field.now" "$tmp/$field.base" 2>/dev/null ||
    failed "$tmp/$field.now.err" "$tmp/$field.base.err"
done

for persona in BACKEND BROWSER; do
  echo "=== Error types first seen in this window: $persona"
  ids="$(jq -r '(.data.data? // .data)[] | "\(.id) \(.attributes.total_count)"' "$tmp/$persona" 2>/dev/null)" ||
    { failed "$tmp/$persona.err" "$tmp/$persona"; continue; }
  rows="$([ -z "$ids" ] || echo "$ids" | while read -r id count; do
    pup error-tracking issues get "$id" 2>/dev/null | jq -r --argjson s "$start_ms" --arg c "$count" '
      (.data.data? // .data).attributes | select(.first_seen >= $s)
      | "\($c)\t\(.first_seen / 1000 | floor | todate)\t\(.service)\t\(.error_type): \((.error_message // "")[0:160] | gsub("\n"; " "))"' ||
      echo "issue $id: FAILED to load"
  done | sort -u | sort -rn)"
  echo "${rows:-none}"
done
