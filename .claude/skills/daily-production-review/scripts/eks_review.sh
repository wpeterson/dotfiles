#!/bin/bash
# Prints unhealthy workloads in a Kubernetes cluster.
# Usage: aws-vault exec <read-only profile> -- bash eks_review.sh <kube context> <UTC ISO 8601 start>
set -uo pipefail

context="${1:?usage: eks_review.sh <kube context> <UTC ISO 8601 start>}"
start="${2:?usage: eks_review.sh <kube context> <UTC ISO 8601 start>}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for kind in pods deployments statefulsets daemonsets hpa jobs events nodes; do
  kubectl --context "$context" --request-timeout=60s get "$kind" -A -o json \
    >"$tmp/$kind" 2>"$tmp/$kind.err" || echo failed >"$tmp/$kind.failed" &
done
wait

# Prints "none" for an empty result and the error for a failed read, so that
# missing permissions are never mistaken for a healthy cluster.
report() {
  local label="$1" kind="$2" filter="$3" result
  if [ -e "$tmp/$kind.failed" ]; then
    echo "$label: FAILED: $(tail -1 "$tmp/$kind.err" | cut -c1-250)"
    return
  fi
  if ! result="$(jq -r --arg start "$start" "$filter" "$tmp/$kind" 2>&1)"; then
    echo "$label: FAILED: $(echo "$result" | head -1 | cut -c1-250)"
  elif [ -z "$result" ]; then
    echo "$label: none"
  else
    echo "$label: $(echo "$result" | wc -l | tr -d ' ')"
    echo "$result" | head -40 | cut -c1-250 | sed 's/^/  /'
  fi
}

name='"\(.metadata.namespace)/\(.metadata.name)"'

echo "=== $context (since $start)"
report "Nodes not ready" nodes ".items[]
  | select(any(.status.conditions[]?; .type == \"Ready\" and .status != \"True\")) | .metadata.name"
report "Pods not running or not ready for over 10 minutes" pods ".items[]
  | select(.status.phase != \"Succeeded\" and .metadata.deletionTimestamp == null)
  | select((.metadata.creationTimestamp | fromdate) < (now - 600))
  | select(.status.phase != \"Running\" or any(.status.conditions[]?;
      .type == \"Ready\" and .status != \"True\" and (.lastTransitionTime | fromdate) < (now - 600)))
  | $name + \" \" + .status.phase + \" \" + (.status.reason // \"\") + \" \"
    + ([.status.containerStatuses[]?.state.waiting.reason // empty] | unique | join(\",\"))"
report "Containers that crashed or were OOM-killed" pods "[.items[] | . as \$p
  | .status.containerStatuses[]?
  | select((.lastState.terminated.finishedAt // \"\") >= \$start)
  | select(.lastState.terminated.exitCode != 0)
  | {k: \"\(\$p.metadata.namespace)/\(\$p.metadata.labels.app // \$p.metadata.labels[\"app.kubernetes.io/name\"] // \$p.metadata.name) \(.name) \(.lastState.terminated.reason) exit \(.lastState.terminated.exitCode)\", r: .restartCount}]
  | group_by(.k) | map({k: .[0].k, pods: length, r: (map(.r) | max)}) | sort_by(-.pods)[]
  | \"\(.k): \(.pods) containers, up to \(.r) restarts\""
report "Deployments below desired replicas" deployments ".items[]
  | select((.status.availableReplicas // 0) < (.spec.replicas // 0))
  | $name + \" \(.status.availableReplicas // 0)/\(.spec.replicas)\""
report "StatefulSets below desired replicas" statefulsets ".items[]
  | select((.status.readyReplicas // 0) < (.spec.replicas // 0))
  | $name + \" \(.status.readyReplicas // 0)/\(.spec.replicas)\""
report "DaemonSets with unavailable pods" daemonsets ".items[]
  | select((.status.numberUnavailable // 0) > 0)
  | $name + \" \(.status.numberUnavailable) unavailable\""
report "Autoscalers at maximum" hpa ".items[]
  | select(.spec.maxReplicas > (.spec.minReplicas // 1))
  | select((.status.currentReplicas // 0) >= .spec.maxReplicas)
  | $name + \" \(.status.currentReplicas)/\(.spec.maxReplicas)\""
report "Autoscalers unable to read metrics" hpa ".items[]
  | select(any(.status.conditions[]?; .type == \"ScalingActive\" and .status == \"False\" and .reason != \"ScalingDisabled\"))
  | $name + \" \" + ([.status.conditions[] | select(.type == \"ScalingActive\") | .reason] | join(\",\"))"
report "Failed jobs" jobs ".items[]
  | select(any(.status.conditions[]?; .type == \"Failed\" and .status == \"True\" and .lastTransitionTime >= \$start))
  | $name"
# Kubernetes keeps events for about an hour, so this shows only current problems.
report "Warning events by reason" events "[.items[] | select(.type == \"Warning\")]
  | group_by([.metadata.namespace, .reason])
  | map({n: (map(.count // 1) | add), ns: .[0].metadata.namespace, r: .[0].reason, m: .[0].message})
  | sort_by(-.n)[:20][] | \"\(.n) \(.ns) \(.r): \(.m | gsub(\"\\n\"; \" \") | .[0:140])\""
