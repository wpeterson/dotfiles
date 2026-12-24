#!/bin/bash
# Prints the authenticated user's GitHub activity since a UTC timestamp.
# Usage: github_activity.sh 2026-01-31T14:00:00Z
set -euo pipefail

since="${1:?usage: github_activity.sh <UTC ISO 8601 timestamp>}"
login="$(gh api user --jq .login)"

search() {
  gh api graphql --paginate -f q="$1" -f login="$login" -f query='
    query($q: String!, $login: String!, $endCursor: String) {
      search(query: $q, type: ISSUE, first: 50, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes { ... on PullRequest {
          number title url state isDraft createdAt mergedAt closedAt
          repository { nameWithOwner }
          author { login }
          reviews(author: $login, last: 20) { nodes { state submittedAt } }
        } }
      }
    }' --jq "$2"
}

line='"\(.repository.nameWithOwner)#\(.number) | \(.title) | \(.url)"'

echo "## Authored PRs (opened, merged or closed since $since)"
search "is:pr author:$login updated:>=$since" "
  .data.search.nodes[]
  | select(.createdAt >= \"$since\" or (.closedAt // \"\") >= \"$since\")
  | \"\(if .isDraft and .state == \"OPEN\" then \"DRAFT\" else .state end) | \" + $line"

echo "## Authored PRs still open (updated since $since, opened earlier)"
search "is:pr is:open author:$login updated:>=$since created:<$since" "
  .data.search.nodes[]
  | \"\(if .isDraft then \"DRAFT\" else .state end) | \" + $line"

# reviewed-by plus updated also matches PRs reviewed before the window, so
# filter on each review's own submission time.
echo "## Reviewed PRs (review submitted since $since)"
search "is:pr reviewed-by:$login -author:$login updated:>=$since" "
  .data.search.nodes[]
  | [.reviews.nodes[] | select((.submittedAt // \"\") >= \"$since\") | .state] as \$r
  | select(\$r | length > 0)
  | \"\(\$r | unique | join(\",\")) | @\(.author.login // \"ghost\") | \" + $line"
