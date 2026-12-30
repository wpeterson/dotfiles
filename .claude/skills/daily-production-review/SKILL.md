---
name: daily-production-review
description: Read-only daily review of production across Cloudflare, Datadog, AWS, EKS and incident.io, reporting only what is worth my investigation today. Covers new errors and regressions, scrapers and bots, security issues, and unhealthy infrastructure. Use when I type /daily-production-review or ask for a production check, a daily health review, or whether anything in production looks anomalous or broken. Accepts an optional window such as "72h", "3d" or "since Friday", and an optional focus such as "bots only".
---

# Daily production review

Answer one question: is there anything anomalous or broken in production that is worth a human review today? Assume nobody else is watching. Look for scrapers and bots, security issues, serious or new errors, regressions, and problem traffic patterns.

This is read-only. Never change a WAF rule, monitor, alert, incident, cluster or cloud resource, and never post anywhere. Propose fixes and let me decide.

## 1. Set up

1. Read `~/.claude/production-review.md`. It holds the names this skill needs (zones, profiles, regions, clusters, services, key metrics) and known false positives. If it is missing, ask me for those values. This skill's repo is public, so keep every company-specific detail in that file and never in this directory.
2. Fix the window once and use it for every source. The default is the last 24 hours. Compare with the same hours one week earlier. If that week was unusual, such as a holiday or an incident, add a second baseline.
3. Check each login first. If one has expired, tell me the command to run, and carry on with the other sources.

## 2. First pass

Run the sources in parallel. Find MCP tools with ToolSearch if they are not loaded. Script paths are relative to this skill's directory.

**incident.io**: incidents created or updated in the window plus any still open, and alerts that fired. Do this early, because it shows what is already known and who has it.

**Cloudflare**: run `scripts/cloudflare_review.js` in `sweep` mode, as described in `cloudflare.md`, with the zones and login paths from the local file. It compares with a week earlier and covers:
- requests, 4xx, 5xx, 429s and mitigations, listing the hours that rose most
- the biggest increases by network (ASN), IP, JA4 fingerprint, user agent, host and path
- low bot scores that still got 200s, which is traffic the rules are missing
- login volume, for credential stuffing
- exploit probes and whether any succeeded

Then run `audit` mode once per account for unexpected changes.

**Datadog**: `scripts/datadog_sweep.sh <start> <end>` lists alerting monitors, error logs by service against last week, and newly seen error types. Then check latency, throughput, queue depth, and database CPU and replica lag with the metrics in the local file, plus security signals.

**AWS**: for each account, `aws-vault exec <profile> -- bash scripts/aws_review.sh <start> <region>...`. It covers GuardDuty, sensitive CloudTrail events, CloudWatch alarms and RDS status.

**EKS**: for each cluster, `aws-vault exec <profile> -- bash scripts/eks_review.sh <context> <start>`. It covers unhealthy pods, recent restarts and OOM kills, incomplete rollouts, autoscalers at their limit, failed jobs and warning events. Use Datadog for anything the role can't read.

**Recent changes**: merged infrastructure and app changes and deploys in the window, to explain what moved.

## 3. Investigate what stands out

For each candidate, find out:
- **New or normal?** When it started, and its daily counts for about two weeks. Steady background noise is not a finding.
- **Impact:** who or what is affected, how much got through, and whether it is still happening.
- **Cause:** read the real error text, and the code or config behind it. Match the start time to a deploy or change.
- **Already owned?** Search incident.io, Slack, Linear and open PRs. Read an existing triage critically, since it can miss later errors.

For suspicious traffic, also find who runs the network, what they are collecting, whether the requests are logged in, how much is uncached, and which current rule should have caught it.

Before proposing a WAF rule, run the Cloudflare script in `impact` mode over about two weeks to see whether it would hit real users.

## 4. Avoid false conclusions

- An empty result is not an all-clear. Confirm the query can return data, for example by widening it, and report anything unchecked as a gap.
- Separate what the data shows from what I'm inferring, and label inferences.
- A 200 on a probe may be an ordinary page that ignored the payload. Check what was served.
- Check that an error count isn't inflated by one failure being logged several times.
- Rule out synthetic tests, scheduled jobs and known penetration tests before calling something an attack.
- Recheck the current state of each top finding just before writing the report.

## 5. Report

Lead with the answer: whether anything needs a person today, and how many things. Use local time.

```
<One or two sentences: overall health, and what needs action.>

## Needs action
**1. <What is wrong, in plain words>**
- <evidence with numbers and start time, impact, likely cause>
- **Next step:** <specific action, and who could take it>

## Watch or already tracked
- **<item>:** <one line, with ticket or incident>

## Checked and healthy
- <one line per area>

**Coverage gaps:** <what couldn't be checked, and why>
```

- Put an item under "Needs action" only if I would regret not hearing about it today. None is a valid result, so don't pad the list.
- Rank by impact: security and customer data, then revenue, availability, and everything else.
- Drop empty sections. Keep the report under about 400 words, and give detail when I ask.
- If one fix is clearly worth doing, end by asking whether to do it.
