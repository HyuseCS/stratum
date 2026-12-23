#!/usr/bin/env bash
project="${CLAUDE_PROJECT_DIR:-$(pwd)}"
dir="$project/.stratum"
[ -d "$dir" ] || exit 0
cd "$project" || exit 0
failed=""

{
  block="<!-- st-facts:start -->
## Facts ($(date '+%Y-%m-%d %H:%M:%S %z'))
- Branch: $(git branch --show-current 2>/dev/null)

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
