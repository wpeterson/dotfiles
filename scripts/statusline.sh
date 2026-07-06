#!/bin/bash
input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name')
COST=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
COST_FMT=$(printf '$%.4f' "$COST")

# Repo (always) + optional git branch
CWD=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
CWD=${CWD:-.}
TOPLEVEL=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)
REPO=$(basename "${TOPLEVEL:-$CWD}")
BRANCH=$(git -C "$CWD" rev-parse --abbrev-ref HEAD 2>/dev/null)
REPO_SEGMENT="${REPO}"
if [ -n "$BRANCH" ]; then
    REPO_SEGMENT="${REPO_SEGMENT}: ${BRANCH}"
fi

# Context bar
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
CONTEXT_BAR=""
if [ -n "$used_pct" ] && [ "$used_pct" != "null" ]; then
    pct_num=$(printf "%.0f" "$used_pct")
    total=15
    filled=$(( pct_num * total / 100 ))
    [ "$filled" -lt 1 ] && [ "$pct_num" -gt 0 ] && filled=1
    empty=$(( total - filled ))

    if [ "$pct_num" -ge 70 ]; then
        CFILL="\x1b[31m"   # red
    elif [ "$pct_num" -ge 50 ]; then
        CFILL="\x1b[33m"   # yellow
    else
        CFILL="\x1b[32m"   # green
    fi
    RST="\x1b[0m"
    DIM="\x1b[90m"

    bar="${CFILL}"
    for i in $(seq 1 $filled); do bar="${bar}\xe2\x96\x88"; done
    bar="${bar}${DIM}"
    for i in $(seq 1 $empty); do bar="${bar}\xe2\x96\x88"; done
    bar="${bar}${RST}"

    CONTEXT_BAR="${bar}  ${pct_num}%%"
fi

printf "[$MODEL] ${REPO_SEGMENT} | cost: $COST_FMT | ctx: ${CONTEXT_BAR}\n"
