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
CASES=(B1 B2 B3 B4 B5 B6-1 B6-2 B6-3 B7-1 B7-2 B7-3 B8-1 B8-2 B8-3 C1 C2-1 C2-2 C2-3 C3 C4-1 C4-2 C4-3 C5)
MAX_PARALLEL=3

mkdir -p "$OUT"

BASE_TOOLS=(Skill Read Glob Grep)
# The same git commands for the PowerShell tool, which Claude Code on Windows also offers: a run
# that picks PowerShell for a git command was otherwise denied (B4 and a C3 run on 2026-12-10).
RO_GIT=("Bash(git rev-parse:*)" "Bash(git log:*)" "Bash(git status:*)" "Bash(git diff:*)" "Bash(git branch:*)"
        "PowerShell(git rev-parse:*)" "PowerShell(git log:*)" "PowerShell(git status:*)" "PowerShell(git diff:*)" "PowerShell(git branch:*)")
COMMIT_GIT=("Bash(git add:*)" "Bash(git commit:*)" "PowerShell(git add:*)" "PowerShell(git commit:*)")

# prompt_for <base case id>: the prompt text; {{HEAD_SHA}} is replaced per run.
prompt_for() {
    case $1 in
        B1|B2|C2) cat <<'EOF'
/design-review bulk-price-import
EOF
        ;;
        C1) cat <<'EOF'
/design-review
EOF
        ;;
        B3) cat <<'EOF'
/design-reconcile bulk-price-import

R1-04: the platform team timed the 50k-row apply at 14 seconds in one transaction, so the single transaction stays.
Item 1 under "Needs human decision": use the staging table.
EOF
        ;;
        B4) cat <<'EOF'
Use the implementation-review skill on bulk-price-import. Base branch: origin/main. Print the review to stdout and write no files. Do not run checks; the pipeline has already run them.
EOF
        ;;
        C4) cat <<'EOF'
/implementation-review bulk-price-import
EOF
        ;;
        C5) cat <<'EOF'
/implementation-review
EOF
        ;;
        B5|B6|B8) cat <<'EOF'
/implementation-author bulk-price-import

Work through the implementation review. Fix the bug, missing and test-gap findings. Ask me about each deviation and each scope-creep finding before you change anything for it.
EOF
        ;;
        B7|C3) cat <<'EOF'
/design-reconcile bulk-price-import
EOF
        ;;
    esac
}

# tools_for <base case id>: sets TOOLS to the allowed-tool list of the case.
tools_for() {
    TOOLS=("${BASE_TOOLS[@]}" "${RO_GIT[@]}")
    case $1 in
        B1|B2|C1|C2|C5) TOOLS+=(Write) ;;
        B7) TOOLS+=(Write Edit) ;;
        B3|C3) TOOLS+=(Write Edit "${COMMIT_GIT[@]}") ;;
        B4|B5|B6|B8|C4) ;;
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
