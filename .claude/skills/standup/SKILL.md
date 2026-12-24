---
name: standup
description: Summarize my own activity in GitHub, Linear, Slack and incident.io over the last 24 hours as a short bullet list for standup. Use when I type /standup or ask what I worked on yesterday, what I've been doing, or for standup notes. Accepts an optional window such as "72h", "3d" or "since Friday".
---

# Standup recap

Produce a short bullet list that reminds me what I worked on. The reader is me, a few minutes before standup.

This is read-only. Never post, comment, react, or change a ticket or incident.

## 1. Set the window

Default to the last 24 hours. If the arguments name another window, use that instead. Compute the start once and use the same instant for every source:

```bash
date -u -v-24H +%Y-%m-%dT%H:%M:%SZ   # GitHub, Linear, incident.io
date -v-24H +%s                      # Slack
```

## 2. Gather

Run the four sources in parallel. MCP tool names vary by install, so find them with ToolSearch if they are not loaded. Each source works out who I am from its own login; don't hardcode IDs.

**GitHub**: run `scripts/github_activity.sh <UTC start>` from this skill's directory. It lists PRs I opened, merged or closed, older PRs of mine that are still open, and PRs I reviewed.

**Linear**: `ListIssues` with view `MyActivity`, ordered by `updatedAt` descending. Page until `updatedAt` is older than the start. An issue's `updatedAt` also moves when someone else edits it, so call `QueryIssueActivity` (10 issues per call, `dateRange.from` = start) and keep only entries where I am the actor. Relation, label and description edits alone are not worth a bullet.

**Slack**: `slack_search_public_and_private` with filter `from:<@MY_USER_ID>` (the tool description states my ID), `after` = the Unix start, sorted by timestamp, `include_context: false`, `response_format: concise`. Follow the cursor to the last page. Read a thread only when a message that looks like real work is unclear without it.

**incident.io**: `incident_list` with `assigned_to: ["me"]`, `updated_after` = start, `include: ["summary", "roles"]`, and `escalation_list` with `user: ["me"]`, `created_after` = start. Being listed as a participant can just mean I joined the channel, so keep an incident only if I hold a role on it or my Slack messages show I worked on it.

If a source fails or needs a login, carry on with the others and name the missing one at the end.

## 3. Combine

- Group by piece of work, not by tool. A ticket, its PRs and its Slack thread are one bullet.
- Rank by importance: incidents first, then finished work, then work in progress.
- Collapse routine items into one bullet, such as dependency bumps, or reviews grouped by theme and author.
- Skip throwaway test PRs, reverts that were later resolved, and small talk.
- Leave out personal matters and anything said in confidence in DMs, such as health, family, or opinions about colleagues. I may paste this into a shared channel.
- State only what the sources show. Don't guess at status or at plans.

## 4. Output

```
**Standup: <start> to <end>, local time**

**Done**
- <outcome in plain words> ([PROJ-123](url), [#456](url))

**In progress**
- <what is open and its current state>

**Reviews and support**
- <grouped reviews, help given in Slack>

**Next or blocked**
- <only what I said I would do next, or what is waiting on someone>
```

At most 10 bullets in total, one line each, with one or two links per bullet. Drop empty sections. Add no introduction or closing remarks, except one line naming any source that could not be read.
