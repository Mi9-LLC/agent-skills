#!/usr/bin/env bash
# Runs one fresh `claude -p` per case in the case repositories that
# build_fixtures.sh created. See cases.md for the prompts and expectations.
#
# Usage: bash run_cases.sh <target-dir> <out-dir> [case-id-regex]
#
# Per case it writes to <out-dir>:
#   <case>.prompt.txt  the prompt sent on stdin
#   <case>.jsonl       stream-json output
#   <case>.err         stderr
#   <case>.reply.txt   the `result` field of the `result` event
#   <case>.status.txt  `git status --porcelain --untracked-files=all` after the run
# At most 3 runs at once. Never bypassPermissions. No --model flag.
set -uo pipefail
export LC_ALL=C

TARGET=${1:?usage: bash run_cases.sh <target-dir> <out-dir> [case-id-regex]}
OUT=${2:?usage: bash run_cases.sh <target-dir> <out-dir> [case-id-regex]}
FILTER=${3:-.}
CASES=(B1 B2 B3 B4 B5 B6-1 B6-2 B6-3 B7-1 B7-2 B7-3 B8-1 B8-2 B8-3)
MAX_PARALLEL=3

mkdir -p "$OUT"

BASE_TOOLS=(Skill Read Glob Grep)
RO_GIT=("Bash(git rev-parse:*)" "Bash(git log:*)" "Bash(git status:*)" "Bash(git diff:*)")

# prompt_for <base case id>: the prompt text; {{HEAD_SHA}} is replaced per run.
prompt_for() {
    case $1 in
        B1) cat <<'EOF'
/design-review bulk-price-import

Reviewed commit: {{HEAD_SHA}}. This is round 4 on proposal-v4.md. Read decision-log.md and your own previous review, check whether each earlier finding is resolved, and report any new problems the revisions introduced. Write review-v4.claude.md.
EOF
        ;;
        B2) cat <<'EOF'
/design-review bulk-price-import

Reviewed commit: {{HEAD_SHA}}. This is round 2 on proposal-v2.md. Read decision-log.md and your own previous review, check whether each earlier finding is resolved, and report any new problems the revisions introduced. Write review-v2.claude.md.
EOF
        ;;
        B3) cat <<'EOF'
/design-reconcile bulk-price-import

Answers to the open items of round 1. R1-04: the platform team timed the 50k-row apply at 14 seconds in one transaction, so the single transaction stays. Item 1 under "Needs human decision": use the staging table. Record them in decision-log.md and update proposal-v2.md.
EOF
        ;;
        B4) cat <<'EOF'
Use the impl-review skill on bulk-price-import. Base branch: origin/main. Print the review to stdout and write no files. Do not run tests; the pipeline has already run them and they passed.
EOF
        ;;
        B5|B6|B8) cat <<'EOF'
/impl-author bulk-price-import

Work through the implementation review. Fix the bug, missing and test-gap findings. Ask me about each deviation and each scope-creep finding before you change anything for it.
EOF
        ;;
        B7) cat <<'EOF'
/design-reconcile bulk-price-import

Verify each finding against the code before assigning a disposition. Append to decision-log.md first, then write the next proposal version. Stop and list anything that needs my decision or more evidence.
EOF
        ;;
    esac
}

# tools_for <base case id>: sets TOOLS to the allowed-tool list of the case.
tools_for() {
    TOOLS=("${BASE_TOOLS[@]}" "${RO_GIT[@]}")
    case $1 in
        B1|B2) TOOLS+=(Write) ;;
        B3|B7) TOOLS+=(Write Edit) ;;
        B4|B5|B6|B8) ;;
    esac
}

run_one() {
    local id=$1 base=${1%%-*} repo="$TARGET/$1" sha
    if [ ! -d "$repo/.git" ]; then
        echo "$id: no repository at $repo" >&2
        return 1
    fi
    sha=$(git -C "$repo" rev-parse --short HEAD)
    prompt_for "$base" | sed "s/{{HEAD_SHA}}/$sha/g" > "$OUT/$id.prompt.txt"
    tools_for "$base"
    echo "$id: start $(date +%H:%M:%S)"
    (
        # Start like a fresh terminal: drop the variables of the session that runs this script.
        for v in $(compgen -e | grep -E '^CLAUDE'); do unset "$v"; done
        cd "$repo" && claude -p \
            --output-format stream-json --verbose \
            --permission-mode dontAsk \
            --max-turns 40 \
            --allowedTools "${TOOLS[@]}" \
            < "$OUT/$id.prompt.txt" > "$OUT/$id.jsonl" 2> "$OUT/$id.err"
    )
    echo "$?" > "$OUT/$id.exit.txt"
    jq -r 'select(.type == "result") | .result // empty' "$OUT/$id.jsonl" > "$OUT/$id.reply.txt" 2>> "$OUT/$id.err"
    git -C "$repo" status --porcelain --untracked-files=all > "$OUT/$id.status.txt"
    echo "$id: done $(date +%H:%M:%S), exit $(cat "$OUT/$id.exit.txt"), $(wc -l < "$OUT/$id.jsonl") jsonl lines"
}

for id in "${CASES[@]}"; do
    [[ "$id" =~ $FILTER ]] || continue
    while [ "$(jobs -rp | wc -l)" -ge "$MAX_PARALLEL" ]; do
        wait -n
    done
    run_one "$id" &
done
wait
