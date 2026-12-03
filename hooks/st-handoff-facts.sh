#!/usr/bin/env bash
project="${CLAUDE_PROJECT_DIR:-$(pwd)}"
dir="$project/.stratum"
[ -d "$dir" ] || exit 0
cd "$project" || exit 0
failed=""

{
  state=$(python3 - "$dir/state.json" <<'PY' 2>/dev/null
import json, re, sys
try:
    s = json.load(open(sys.argv[1]))
except Exception:
    s = {}
fd = s.get("feature_directory")
print(f"- Phase: {s.get('phase', '?')} | Lane: {s.get('lane', '?')} | Feature: {fd.rstrip('/').split('/')[-1] if fd else '?'}")
done = total = 0
if fd:
    try:
        for line in open(f"{fd}/tasks.md"):
            m = re.match(r"\s*- \[([ xX])\]", line)
            if m:
                total += 1
                done += m.group(1) in "xX"
    except OSError:
        pass
print(f"- Tasks: {done}/{total}")
PY
)

  block="<!-- st-facts:start -->
## Facts ($(date '+%Y-%m-%d %H:%M:%S %z'))
- Branch: $(git branch --show-current 2>/dev/null)
${state}

Last 5 commits:
\`\`\`
$(git log --oneline -5 2>/dev/null)
\`\`\`

Uncommitted files:
\`\`\`
$(git status --short 2>/dev/null)
\`\`\`
<!-- st-facts:end -->"

  file="$dir/handoff.md"
  body=""
  if [ -d "$file" ]; then
    failed=1
  elif [ -f "$file" ] && ! body=$(sed '/<!-- st-facts:start -->/,/<!-- st-facts:end -->/d' "$file"); then
    failed=1
  elif ! tmp=$(mktemp "$dir/handoff.md.XXXXXX"); then
    failed=1
  else
    if [ -n "$body" ]; then
      printf '%s\n\n%s\n' "$body" "$block" > "$tmp"
    else
      printf '%s\n' "$block" > "$tmp"
    fi && mv "$tmp" "$file" || { rm -f "$tmp"; failed=1; }
  fi
} 2>/dev/null
if [ -n "$failed" ]; then
  echo "handoff: could not write .stratum/handoff.md, old file kept" >&2
  exit 1
fi
exit 0
