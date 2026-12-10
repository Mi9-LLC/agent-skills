#!/bin/bash
# usage: bash run_evals.sh <fixture-repo> <results-dir> [id-regex]
#
# Runs the trigger prompts in evals.json against the user-level registration of design-review
# (~/.claude/skills/design-review, installed from this repo with npx skills add; check with
# diff -r against skills/design-review before running). <fixture-repo> is a scratch git repository
# with docs/design/bulk-price-import/ and docs/plans/ files the prompts name. Do NOT copy the skill
# into the fixture's .claude/skills: two copies under one name would distort the result. The other
# catalog skills installed at user level stay registered, so the hard negatives compete against them.
#
# SAFETY: design-review writes a review file. Every run uses --permission-mode dontAsk with only
# Skill, Read, Glob and Grep allowed, so no MCP or Write call can run. Bash is not on the list, but
# Claude Code still runs a command it classes as read-only (seen 2026-12-10: `git rev-parse --short
# HEAD && git ls-files` ran in P1). Do NOT switch to bypassPermissions.
#
# Positives P* and hard negatives N*, --max-turns 3, no --model (the default model of claude -p).
# One fresh `claude -p` per prompt, prompt on stdin, stream-json output. Detection is every
# "skill":"<name>" in that output. results.tsv columns: id, expected, design-review fired, every
# skill loaded, denied tools, model.
FX="$1"; OUT="$2"; FILTER="${3:-.}"
EVALS="$(cd "$(dirname "$0")" && pwd)/evals.json"
mkdir -p "$OUT/prompts"
python - "$EVALS" "$OUT/prompts" <<'EOF'
import json, sys, pathlib
d = json.load(open(sys.argv[1], encoding='utf-8')); out = pathlib.Path(sys.argv[2])
rows = [(x['id'], 'fire', x['query']) for x in d['positives']] + [(x['id'], 'quiet', x['query']) for x in d['hard_negatives']]
for i, expect, text in rows:
    (out / (i + '.' + expect + '.txt')).write_text(text, encoding='utf-8')
EOF
TURNS=3
run() {
  f="$1"; id=$(basename "$f" | cut -d. -f1); expect=$(basename "$f" | cut -d. -f2)
  ( cd "$FX" && claude -p --output-format stream-json --verbose --permission-mode dontAsk --allowedTools "Skill,Read,Glob,Grep" --max-turns "$TURNS" < "$f" > "$OUT/$id.jsonl" 2> "$OUT/$id.err" )
  skills=$(grep -o '"skill":"[^"]*"' "$OUT/$id.jsonl" | sort -u | sed 's/"skill"://; s/"//g' | tr '\n' ' ')
  fired=quiet; echo " $skills " | grep -q ' design-review ' && fired=FIRED
  python - "$OUT/$id.jsonl" "$OUT/$id.reply.txt" > "$OUT/$id.meta" <<'EOF'
import json, sys
denied, model, reply = set(), '-', ''
for line in open(sys.argv[1], encoding='utf-8'):
    try: e = json.loads(line)
    except ValueError: continue
    if e.get('type') == 'system' and e.get('model'): model = e['model']
    if e.get('type') == 'result':
        reply = e.get('result') or ''
        denied |= {x.get('tool_name', '?') for x in e.get('permission_denials', [])}
open(sys.argv[2], 'w', encoding='utf-8').write(reply)
print((','.join(sorted(denied)) or '-') + '\t' + model)
EOF
  printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$expect" "$fired" "${skills:--}" "$(cat "$OUT/$id.meta")" >> "$OUT/results.tsv"
}
for f in "$OUT"/prompts/*.txt; do
  basename "$f" | cut -d. -f1 | grep -qE "$FILTER" || continue
  run "$f" &
  while [ "$(jobs -rp | wc -l)" -ge 3 ]; do sleep 2; done
done
wait
echo DONE
