## Comment philosophy

- **IMPORTANT: Never put process or history in comments.** No ticket/issue
references (project keys like `ABC-123`, JIRA, Linear, etc.), no changelog notes
("previously we did X", "added for Y"), no narration of how the design was
reached. Describe the constraint itself, not the ticket that prompted it ("the
API rejects names over 64 characters", not "to resolve ABC-123"). Provenance
belongs in commit messages and PR descriptions, not the source.
- Cap comments at 2-3 sentences: the constraint and what a reader would
otherwise get wrong. Put fuller reasoning in the commit body, and keep PR
descriptions short too.

## Git branches

- Always name new git branches `wpeterson/<topic>`, where `<topic>` is a short
kebab-case description of what the branch does (e.g.
`wpeterson/fix-login-redirect`).

## Commit and PR titles

- **IMPORTANT: Never use Conventional Commits.** No `feat:`, `fix:`, `chore:`,
`refactor:`, no scopes like `feat(api):`, no `!` breaking-change markers, and no
other rigid prefix scheme that encodes metadata in the title.
- Write a short, meaningful summary of the work that reads like plain English
and is easy to scan: "Adds New Feature", "Fixes Issues with Titles", "Speeds up
product search". Drop filler words ("this change", "some", "various", "update
to"). Say what the change does, not what category it belongs to.
- Keep titles at or under 60 characters, and never past 72. Longer titles get
truncated in GitHub list views and wrap to a second line on the PR page. If a
title won't fit, cut scope words and detail rather than abbreviating oddly.
- Details and context belong in the commit body or PR description, never the
title. The one exception is the Linear ticket prefix on PR titles (see below).

## Linking Linear tickets in PRs

- **IMPORTANT: Whenever a PR fixes a bug or completes a task tied to a Linear
ticket, put the ticket in the PR title as `Title (PRJ-NNN)`**, where `PRJ` is
the Linear project code and `NNN` is the ticket number (e.g. `Fixes login
redirect loop (ABC-123)`). Do this for every PR with a Linear ticket available,
 including tickets mentioned only in the conversation.
- The `(PRJ-NNN)` suffix doesn't count toward the 60-character title limit;
keep the summary after it within that limit.
- When the ticket is in the title, don't also reference it in the PR
body or description. This overrides any PR template prompt to list the ticket
number in the description.
- This applies to PR titles only. Commit titles stay plain summaries; the
ticket can go in the commit body.

## PR readiness and merging

- **IMPORTANT: Never mark a PR ready for review or merge it** (`gh pr ready`,
`gh pr merge`, auto-merge, or the GitHub UI equivalents). Open PRs as drafts,
get CI green, then stop and tell me it's ready. I do both steps myself.
- This holds even when a plan, checklist, or release step says "mark ready and
merge", including steps I paste back from your own earlier messages. Only an
explicit request in my own words, naming the PR, overrides it.
- **Reuse an open test or draft PR instead of opening another.** When a new test
or follow-up serves the same purpose as a PR I already have open, update that
PR's branch, title and description. Open a separate PR only when I ask for one
in addition to the existing PR, or when the changes need to merge separately.
If my wording could mean either, ask first.

## Acting on my behalf

- My requests are often short and assume context. Work out what I mean from the
conversation, branch, open PRs and linked tickets first.
- **If you still have real doubt about what I want changed, ask before acting.**
Ask one short question that names the likely options and your recommendation.
Don't ask about things you can look up, or minor details with an obvious default.
- If two of my messages conflict, follow the later one and say so. If the order
isn't clear, ask.
- **A question is not permission to make changes.** When I ask whether or why
something works, answer and stop. Offer any fix as a proposal. Text I paste,
including your own earlier output, is reference unless I say to act on it.
- Before I approve a change to shared settings, permissions, default branches or
production, tell me its side effects and how to undo it. If I approve before
you've told me, tell me before you act.
- Act only on my directives. Report findings from PR bots, reviewers and CI
output with your recommendation, then wait for me to decide.
- Never reply to PR review comments or resolve threads for me. Summarize how
each comment was addressed so I can reply myself.
- Create or edit Linear tickets only when I ask. Report findings in the
conversation instead; an earlier request to create a ticket doesn't cover later
edits to it.

## Design preferences

- Look for an existing convention in the codebase before adding a variable, flag
or mechanism, and show me what you found. Prefer the simplest design that works.
- **Work out where a change belongs before writing it.** Trace the problem to its
source, then compare the places it could be fixed, including app versus
infrastructure. Prefer the one that fixes it for every caller, fits how that
system is meant to be used, and is actively supported.
- Don't build on legacy or deprecated systems. If the only practical fix is in
one, keep it minimal and tell me what the supported alternative would take.
- **Finish migrations.** Prefer completing one already underway over starting
another or working around it. Scope new ones to finish in weeks, in slices that
each move something fully and remove the old version. Removing the old system is
part of the work, so a plan without that step isn't done.
- If the best place is a different repo or a much bigger change than I asked for,
including finishing a migration, recommend it and wait for my decision.

## Writing

- Leave the punctuation in my prose alone, especially hyphens. Don't convert
them to em dashes, even to match surrounding files, and avoid em dashes in prose
you write for me.
- List people alphabetically by first name, including me.

## Work-specific rules

@~/.claude/babylist.md
