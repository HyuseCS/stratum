#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }

mkrepo() {
  mkdir -p "$1"
  git -C "$1" init -q -b main
  git -C "$1" config user.name t
  git -C "$1" config user.email t@t
  printf 'x = 1\n' > "$1/a.py"
  git -C "$1" add a.py
  git -C "$1" commit -q -m first
}
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }
run() { (cd "$1" && bash "$root/scripts/st-shortcuts.sh" "${@:2}"); }

r="$tmp/row"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf 'x = 1\ny = 2\n# ponytail: global lock\n' > "$r/a.py"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "branch adds one marker: one row at its line" '[ $rc = 0 ] && [ "$out" = "a.py:3: # ponytail: global lock" ]'

r="$tmp/none"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf 'x = 1\ny = 2\n# explains y\n' > "$r/a.py"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "no marker on branch: empty line, exit 0" '[ $rc = 0 ] && [ "$out" = "No new ponytail: markers." ]'

r="$tmp/old"; mkrepo "$r"
printf 'x = 1\n# ponytail: old lock\n' > "$r/a.py"
commit "$r" "marker on main"
git -C "$r" checkout -q -b feat
printf 'x = 1\n# ponytail: old lock\ny = 2\n' > "$r/a.py"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "marker already on main is not listed" '[ $rc = 0 ] && [ "$out" = "No new ponytail: markers." ]'

r="$tmp/docs"; mkrepo "$r"
git -C "$r" checkout -q -b feat
mkdir -p "$r/docs"
printf 'use a // ponytail: comment\n' > "$r/docs/x.md"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "md-only branch: empty line, exit 0" '[ $rc = 0 ] && [ "$out" = "No new ponytail: markers." ]'

r="$tmp/onmain"; mkrepo "$r"
base=$(git -C "$r" rev-parse HEAD)
printf 'x = 1\ny = 2\n# ponytail: global lock\n' > "$r/a.py"
commit "$r" "marker on main"
out=$(run "$r" "$base"); rc=$?
check "commits on main, base = SHA before them: one row" '[ $rc = 0 ] && [ "$out" = "a.py:3: # ponytail: global lock" ]'
out=$(run "$r"); rc=$?
check "commits on main, no base: no commits after main, exit 0" '[ $rc = 0 ] && [ "$out" = "No commits after main." ]'
out=$(run "$r" nosuch 2>&1); rc=$?
check "bad base: exit 1 with git error" '[ $rc = 1 ] && [[ "$out" == *nosuch* ]] && [[ "$out" != *"No commits after"* ]]'

r="$tmp/spec"; mkrepo "$r"
mkdir -p "$r/specs/001-x"
printf '# spec\n' > "$r/specs/001-x/spec.md"
commit "$r" spec
printf 'x = 1\ny = 2\n# ponytail: global lock\n' > "$r/a.py"
commit "$r" "marker on main"
cmd=$(grep -o 'git rev-parse "$(git log --diff-filter=A[^`]*' "$root/skills/st-close/SKILL.md" | sed 's#<feature dir>#specs/001-x#')
base=$( [ -n "$cmd" ] && cd "$r" && eval "$cmd")
out=$( [ -n "$base" ] && run "$r" "$base"); rc=$?
check "on main, base from spec.md commit: one row" '[ $rc = 0 ] && [ "$out" = "a.py:3: # ponytail: global lock" ]'

r="$tmp/js"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '// ponytail: naive scan\n' > "$r/b.js"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "js line comment marker: one row at line 1" '[ $rc = 0 ] && [ "$out" = "b.js:1: // ponytail: naive scan" ]'

r="$tmp/color"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf 'x = 1\ny = 2\n# ponytail: global lock\n' > "$r/a.py"
commit "$r" feat
out=$(export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=color.ui GIT_CONFIG_VALUE_0=always; run "$r" main); rc=$?
check "color.ui=always: one row at its line" '[ $rc = 0 ] && [ "$out" = "a.py:3: # ponytail: global lock" ]'

r="$tmp/space"; mkrepo "$r"
git -C "$r" checkout -q -b feat
mkdir -p "$r/dir x"
printf '# ponytail: sp\n' > "$r/dir x/s p.py"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "path with spaces: one row, exact path" '[ $rc = 0 ] && [ "$out" = "dir x/s p.py:1: # ponytail: sp" ]'

r="$tmp/sql"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '%s\n' '-- ponytail: sql' > "$r/q.sql"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "sql comment marker: one row at line 1" '[ $rc = 0 ] && [ "$out" = "q.sql:1: -- ponytail: sql" ]'

r="$tmp/html"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '%s\n' '<!-- ponytail: html -->' > "$r/p.html"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "html comment marker: one row at line 1" '[ $rc = 0 ] && [ "$out" = "p.html:1: <!-- ponytail: html -->" ]'

r="$tmp/block"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '%s\n' ' * ponytail: block' > "$r/c.js"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "block comment marker: one row at line 1" '[ $rc = 0 ] && [ "$out" = "c.js:1:  * ponytail: block" ]'

r="$tmp/doc"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '%s\n' '/** ponytail: x */' > "$r/e.js"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "doc block marker: one row at line 1" '[ $rc = 0 ] && [ "$out" = "e.js:1: /** ponytail: x */" ]'

r="$tmp/str"; mkrepo "$r"
git -C "$r" checkout -q -b feat
printf '%s\n' 's = "ponytail: text"' > "$r/d.py"
commit "$r" feat
out=$(run "$r" main); rc=$?
check "ponytail inside a string literal: no row" '[ $rc = 0 ] && [ "$out" = "No new ponytail: markers." ]'

check "agents/st-close.md names scripts/st-shortcuts.sh" 'has "$root/agents/st-close.md" "scripts/st-shortcuts.sh"'
check "skills/st-close names scripts/st-shortcuts.sh" 'has "$root/skills/st-close/SKILL.md" "scripts/st-shortcuts.sh"'
check "skills/st-close has --diff-filter=A" 'has "$root/skills/st-close/SKILL.md" "--diff-filter=A"'
check "skills/st-close has fix now or keep" 'has "$root/skills/st-close/SKILL.md" "fix now or keep"'
step6has() { log "$root/skills/st-close/SKILL.md" "$1"; sed -n '/^6\. \*\*Shortcuts\.\*\*/,/^7\. /p' "$root/skills/st-close/SKILL.md" | grep -qF -- "$1"; }
check "skills/st-close step 6 routine rule" 'step6has "A row is routine"'
check "skills/st-close step 6 routine report line" 'step6has "as one report line"'
check "skills/st-close step 6 other rows vote" 'step6has "For each other row"'
check "skills/st-fast has git rev-parse HEAD" 'has "$root/skills/st-fast/SKILL.md" "git rev-parse HEAD"'

exit $fail
