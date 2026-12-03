#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

proj="$tmp/proj"
mkdir -p "$proj"
git -C "$proj" init -q
printf 'x = 1\n' > "$proj/a.py"
printf '# Title\n' > "$proj/notes.md"
git -C "$proj" add a.py notes.md
git -C "$proj" -c user.name=t -c user.email=t@t commit -q -m first
verify() { (cd "$proj" && bash "$root/scripts/st-verify.sh" "$@"); }
files=(a.py notes.md)

out=$(verify "true" "${files[@]}"); rc=$?
check "green and clean: ok, exit 0" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'

out=$(verify "echo boom-line; exit 3" a.py); rc=$?
check "red test: FAIL, exit 1, shows output" '[ $rc = 1 ] && grep -q "^FAIL" <<<"$out" && grep -q "boom-line" <<<"$out"'

printf 'x = 1\n# explains x\n' > "$proj/a.py"
out=$(verify "true" "${files[@]}"); rc=$?
check "added comment: FAIL, exit 1, names it" '[ $rc = 1 ] && grep -q "^FAIL" <<<"$out" && grep -q "explains x" <<<"$out"'

printf 'x = 1\n# ponytail: global lock\n' > "$proj/a.py"
printf '# Title\n# more\n' > "$proj/notes.md"
out=$(verify "true" "${files[@]}"); rc=$?
check "ponytail and md lines pass" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'

printf 'x = 1\n' > "$proj/a.py"
printf '#!/usr/bin/env python3\ny = 2\n# explains y\n' > "$proj/new file.py"
out=$(verify "true" "${files[@]}" "new file.py"); rc=$?
check "comment in a new untracked file: FAIL, names file" '[ $rc = 1 ] && grep -q "new file.py" <<<"$out" && grep -q "explains y" <<<"$out"'
rm "$proj/new file.py"

printf '# Title\n' > "$proj/new.md"
out=$(verify "true" "${files[@]}" new.md); rc=$?
check "new md file passes" '[ $rc = 0 ]'
rm "$proj/new.md"

printf '# stray\n' > "$proj/other.py"
out=$(verify "true" a.py); rc=$?
check "file not in the list is skipped" '[ $rc = 0 ]'
rm "$proj/other.py"

for case in 'a.c|*ptr = 1;|0' 'b.py|# see #!/bin/sh note|1' 'c.sql|-- sql note|1' 'd.html|<!-- html note -->|1' \
            'e.sh|#!/bin/sh|0' 'f.css|#outro { color: red; }|0' 'g.c|#include <stdio.h>|0' 'h.c| * block comment line|1' \
            'i.c|--i;|0'; do
  IFS='|' read -r name line want <<<"$case"
  printf '%s\n' "$line" > "$proj/$name"
  verify "true" "$name" >/dev/null; rc=$?
  check "$name '$line' exit $want" '[ $rc = $want ]'
  rm "$proj/$name"
done

printf 'x = 1\n# explains x\n' > "$proj/a.py"
git -C "$proj" add a.py
out=$(verify "true" "${files[@]}"); rc=$?
check "staged comment: FAIL, exit 1, names it" '[ $rc = 1 ] && grep -q "^FAIL" <<<"$out" && grep -q "explains x" <<<"$out"'
git -C "$proj" reset -q -- a.py
printf 'x = 1\n' > "$proj/a.py"

printf '# c\n' > "$proj/n.py"
git -C "$proj" add n.py
out=$(verify "true" n.py); rc=$?
check "staged new file with comment: FAIL, names file" '[ $rc = 1 ] && grep -q "^FAIL" <<<"$out" && grep -q "n.py" <<<"$out"'
git -C "$proj" reset -q -- n.py
rm "$proj/n.py"

printf 'x = 1\n# ponytail: x\n' > "$proj/a.py"
git -C "$proj" add a.py
out=$(verify "true" "${files[@]}"); rc=$?
check "staged ponytail line: passes" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'
git -C "$proj" reset -q -- a.py
printf 'x = 1\n' > "$proj/a.py"

out=$(verify "true"); rc=$?
check "no file list: exit 2" '[ $rc = 2 ]'

out=$(verify "true" typo.py); rc=$?
check "unknown path: FAIL, exit 1, names it, no ok line" '[ $rc = 1 ] && grep -qF "FAIL unknown path: typo.py" <<<"$out" && ! grep -q "^ok" <<<"$out"'

out=$(verify "true" typo.md); rc=$?
check "unknown .md path: FAIL, exit 1" '[ $rc = 1 ] && grep -qF "FAIL unknown path: typo.md" <<<"$out"'

out=$(verify "true" a.py); rc=$?
check "command true: last line is the skip line" '[ $rc = 0 ] && [ "$(tail -n1 <<<"$out")" = "ok test skipped (command true), no added comments in 1 files" ]'

out=$(verify "exit 0" a.py); rc=$?
check "real command: test green, not skipped" '[ $rc = 0 ] && grep -q "^ok test green" <<<"$out" && ! grep -q skipped <<<"$out"'

out=$(verify "true" a.py notes.md); rc=$?
check "md file not counted: in 1 files" '[ $rc = 0 ] && grep -q "no added comments in 1 files" <<<"$out"'

rm "$proj/a.py"
out=$(verify "true" a.py); rc=$?
check "deleted on disk, still in index: exit 0" '[ ! -e "$proj/a.py" ] && [ -n "$(git -C "$proj" ls-files a.py)" ] && [ $rc = 0 ]'
git -C "$proj" rm -q a.py
out=$(verify "true" a.py); rc=$?
check "git rm deletion: exit 0" '[ ! -e "$proj/a.py" ] && [ -z "$(git -C "$proj" ls-files a.py)" ] && [ $rc = 0 ]'
git -C "$proj" reset -q
git -C "$proj" checkout -q -- a.py

out=$(verify "true" 'a.p?'); rc=$?
check "pattern-shaped name is no file: FAIL, exit 1" '[ $rc = 1 ] && grep -qF "FAIL unknown path: a.p?" <<<"$out"'

git -C "$proj" rm -q a.py
out=$(verify "true" "$proj/a.py"); rc=$?
check "absolute path of a staged deletion: exit 0" '[ ! -e "$proj/a.py" ] && [ -z "$(git -C "$proj" ls-files a.py)" ] && [ $rc = 0 ]'
git -C "$proj" reset -q
git -C "$proj" checkout -q -- a.py

out=$(verify "true" /nonexistent/x.py); rc=$?
check "path outside the repo: exit 1, no ok line" '[ $rc = 1 ] && ! grep -q "^ok" <<<"$out"'

out=$(verify "git ls-files --error-unmatch -- 'a.p?'" a.py); rc=$?
check "test command keeps git patterns: exit 0" '[ $rc = 0 ]'

for s in st st-build st-fast st-quick; do
  check "skills/$s uses st-verify.sh" 'grep -qF "<plugin root>/scripts/st-verify.sh" "$root/skills/$s/SKILL.md"'
done
check "old inline grep gone from st and st-build" '! grep -qF "git diff -U0" "$root/skills/st/SKILL.md" "$root/skills/st-build/SKILL.md"'

exit $fail
