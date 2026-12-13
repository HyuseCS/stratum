#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d) && tmp=$(realpath "$tmp") || exit 1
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

mkdir -p "$tmp/proj2"
git -C "$tmp/proj2" init -q
printf 'x = 1\n' > "$tmp/proj2/a.py"
printf 'kept\n' > "$tmp/proj2/b.txt"
git -C "$tmp/proj2" add a.py b.txt
git -C "$tmp/proj2" -c user.name=t -c user.email=t@t commit -q -m first
b1=$(git -C "$tmp/proj2" rev-parse HEAD)
printf 'x = 1\n# explains x\n' > "$tmp/proj2/a.py"
git -C "$tmp/proj2" add a.py
git -C "$tmp/proj2" -c user.name=t -c user.email=t@t commit -q -m second
verify2() { (cd "$tmp/proj2" && bash "$root/scripts/st-verify.sh" "$@"); }

out=$(ST_VERIFY_BASE=nothex verify2 "touch '$tmp/v1mark'" a.py); rc=$?
check "V1a bad ST_VERIFY_BASE: exit 2, no ok line, no check run" '[ $rc = 2 ] && grep -qxF "FAIL bad ST_VERIFY_BASE: nothex" <<<"$out" && ! grep -q "^ok" <<<"$out" && [ ! -e "$tmp/v1mark" ]'

out=$(ST_VERIFY_BASE='' verify2 "touch '$tmp/v1bmark'" a.py); rc=$?
check "V1b empty ST_VERIFY_BASE: exit 2, no check run" '[ $rc = 2 ] && grep -qxF "FAIL bad ST_VERIFY_BASE: " <<<"$out" && ! grep -q "^ok" <<<"$out" && [ ! -e "$tmp/v1bmark" ]'

out=$(ST_VERIFY_BASE=$b1 verify2 '[ -z "${ST_VERIFY_BASE+x}" ]' b.txt); rc=$?
check "V2 check does not see ST_VERIFY_BASE" '[ $rc = 0 ]'

out=$(ST_VERIFY_BASE=$b1 verify2 true a.py); rc=$?
check "V3 committed comment after the base fails" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out" && grep -q "explains x" <<<"$out"'

out=$(verify2 true a.py); rc=$?
check "V3G guard: no variable behaves as today" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'

blob=$(git -C "$tmp/proj2" rev-parse "$b1:a.py")
rm -f "$tmp/proj2/.git/objects/${blob:0:2}/${blob:2}"
out=$(ST_VERIFY_BASE=$b1 verify2 true a.py); rc=$?
check "V4 failing git diff fails" '[ $rc = 1 ] && grep -qxF "FAIL git diff failed: a.py" <<<"$out" && ! grep -q "^ok" <<<"$out"'

for t in tr awk; do mkdir -p "$tmp/fake$t"; printf '#!/bin/sh\nexit 1\n' > "$tmp/fake$t/$t"; chmod +x "$tmp/fake$t/$t"; done
out=$(PATH="$tmp/faketr:$PATH" verify2 true b.txt); rc=$?
check "V4b tr failure fails closed" '[ $rc = 1 ] && grep -qxF "FAIL git diff failed: b.txt" <<<"$out" && ! grep -q "^ok" <<<"$out"'

out=$(PATH="$tmp/fakeawk:$PATH" verify2 true b.txt); rc=$?
check "V4c awk failure fails closed" '[ $rc = 1 ] && grep -qxF "FAIL comment scan failed" <<<"$out" && ! grep -q "^ok" <<<"$out"'

proj6="$tmp/proj6"
git init -q "$proj6"
printf 'x\n' > "$proj6/big.txt"
git -C "$proj6" add big.txt
git -C "$proj6" -c user.name=t -c user.email=t@t commit -q -m first
seq 1 20000 > "$proj6/big.txt"
out=$(cd "$proj6" && PATH="$tmp/fakeawk:$PATH" bash "$root/scripts/st-verify.sh" true big.txt); rc=$?
check "V4d awk failure on a large diff prints only the scan failure" '[ $rc = 1 ] && [ "$out" = "FAIL comment scan failed" ]'

out=$(cd "$proj6" && PATH="$tmp/fakeawk:$PATH" bash -c 'trap "" PIPE; bash "$1" true big.txt' _ "$root/scripts/st-verify.sh"); rc=$?
check "V4e awk failure on a large diff with SIGPIPE ignored prints only the scan failure" '[ $rc = 1 ] && [ "$out" = "FAIL comment scan failed" ]'

mkdir -p "$tmp/faketr141"
printf '#!/bin/sh\ncat >/dev/null\nexit 141\n' > "$tmp/faketr141/tr"
chmod +x "$tmp/faketr141/tr"
out=$(cd "$proj6" && PATH="$tmp/faketr141:$PATH" bash "$root/scripts/st-verify.sh" true big.txt); rc=$?
check "V4f tr exit 141 with a working awk prints the diff failure" '[ $rc = 1 ] && [ "$out" = "FAIL git diff failed: big.txt" ]'

mkdir -p "$tmp/faketrpart"
printf '#!/bin/sh\nhead -c 4\nexit 1\n' > "$tmp/faketrpart/tr"
chmod +x "$tmp/faketrpart/tr"
out=$(cd "$proj6" && PATH="$tmp/faketrpart:$PATH" bash "$root/scripts/st-verify.sh" true big.txt); rc=$?
check "V4g tr writes part of a line and fails: the diff failure is still named" '[ $rc = 1 ] && [ "$out" = "FAIL git diff failed: big.txt" ]'

printf '++ b/\001other.py\n# note\n' > "$proj6/h.py"
out=$(cd "$proj6" && bash "$root/scripts/st-verify.sh" true h.py); rc=$?
check "V4h added line that looks like a marker is scanned as a comment" '[ $rc = 1 ] && [ "$(tail -n 1 <<<"$out")" = "FAIL added comment lines" ] && ! grep -q "FAIL git diff failed" <<<"$out"'
rm "$proj6/h.py"

nl=$'n\nl.py'
printf 'x = 1\n' > "$proj6/$nl"
git -C "$proj6" add -- "$nl"
git -C "$proj6" -c user.name=t -c user.email=t@t commit -q -m nl
blob=$(git -C "$proj6" rev-parse "HEAD:$nl")
rm -f "$proj6/.git/objects/${blob:0:2}/${blob:2}"
printf 'x = 2\n' > "$proj6/$nl"
out=$(cd "$proj6" && bash "$root/scripts/st-verify.sh" true "$nl"); rc=$?
check "V4i failing diff of a name with a newline names the whole file" '[ $rc = 1 ] && [ "$out" = "FAIL git diff failed: $nl" ]'

{ printf '// '; head -c 300000 /dev/zero | tr '\0' a; printf '\n'; } > "$proj6/j.py"
out=$(cd "$proj6" && timeout 10 bash "$root/scripts/st-verify.sh" true j.py); rc=$?
check "V4j a 300000-character comment line is scanned in time" '[ $rc = 1 ] && [ "$(tail -n 1 <<<"$out")" = "FAIL added comment lines" ]'
rm "$proj6/j.py"

mkdir -p "$tmp/proj2/newdir"
printf '# note\n' > "$tmp/proj2/newdir/c.py"
out=$(verify2 true newdir); rc=$?
check "V5 untracked folder fails" '[ $rc = 1 ] && grep -qxF "FAIL git diff failed: newdir" <<<"$out" && ! grep -q "^ok" <<<"$out"'

mkdir -p "$tmp/proj2/newdir.md"
printf '# note\n' > "$tmp/proj2/newdir.md/c.py"
out=$(verify2 true newdir.md); rc=$?
check "V5b untracked folder named .md refused" '[ $rc = 1 ] && grep -qxF "FAIL git diff failed: newdir.md" <<<"$out" && ! grep -q "^ok" <<<"$out"'

mkdir -p "$tmp/proj3"
git -C "$tmp/proj3" init -q
printf 'x = 1\n' > "$tmp/proj3/a.py"
git -C "$tmp/proj3" add a.py
git -C "$tmp/proj3" -c user.name=t -c user.email=t@t commit -q -m first
b3=$(git -C "$tmp/proj3" rev-parse HEAD)
printf 'x = 1\n# explains x\n' > "$tmp/proj3/a.py"
git -C "$tmp/proj3" add a.py
git -C "$tmp/proj3" -c user.name=t -c user.email=t@t commit -q -m second
verify3() { (cd "$tmp/proj3" && bash "$root/scripts/st-verify.sh" "$@"); }

git -C "$tmp/proj3" config color.diff always
out=$(ST_VERIFY_BASE=$b3 verify3 true a.py); rc=$?
check "V6 color.diff does not hide a comment" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out"'
git -C "$tmp/proj3" config --unset color.diff

git -C "$tmp/proj3" config diff.external true
out=$(ST_VERIFY_BASE=$b3 verify3 true a.py); rc=$?
check "V7 diff.external does not hide a comment" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out"'
git -C "$tmp/proj3" config --unset diff.external

b4=$(git -C "$tmp/proj3" rev-parse HEAD)
printf 'a\0b\0c\n' > "$tmp/proj3/bin.dat"
git -C "$tmp/proj3" add bin.dat
git -C "$tmp/proj3" -c user.name=t -c user.email=t@t commit -q -m bin
out=$(ST_VERIFY_BASE=$b4 verify3 true bin.dat 2>&1); rc=$?
check "V8 binary file scans without a false fail" '[ $rc = 0 ] && grep -q "^ok" <<<"$out" && ! grep -q "ignored null byte" <<<"$out"'

printf 'a\0b\n# x\n' > "$tmp/proj3/bin2.dat"
printf 'a\0b\n# x\n' > "$tmp/proj3/bin3.dat"
git -C "$tmp/proj3" add bin2.dat
out=$(verify3 true bin2.dat bin3.dat 2>&1); rc=$?
check "V8b binary file with a comment-like line passes" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'
git -C "$tmp/proj3" rm -q --cached bin2.dat
rm "$tmp/proj3/bin2.dat" "$tmp/proj3/bin3.dat"

printf '*.py binary\n' > "$tmp/proj3/.gitattributes"
out=$(ST_VERIFY_BASE=$b3 verify3 true a.py); rc=$?
check "V8c text file marked binary still fails on a comment" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out" && grep -q "explains x" <<<"$out"'
rm "$tmp/proj3/.gitattributes"

printf 'x = 1\n# explains x\n# explains o\n' > "$tmp/proj3/a.py"
git -C "$tmp/proj3" config color.diff always
out=$(verify3 true a.py); rc=$?
check "V6o color.diff does not hide a comment, no base" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out" && grep -q "explains o" <<<"$out"'
git -C "$tmp/proj3" config --unset color.diff

git -C "$tmp/proj3" config diff.external true
out=$(verify3 true a.py); rc=$?
check "V7o diff.external does not hide a comment, no base" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out" && grep -q "explains o" <<<"$out"'
git -C "$tmp/proj3" config --unset diff.external

printf '*.py diff=hide\n' > "$tmp/proj3/.gitattributes"
git -C "$tmp/proj3" config diff.hide.textconv 'sed d'
out=$(verify3 true a.py); rc=$?
check "V9o textconv does not hide a comment, no base" '[ $rc = 1 ] && grep -q "FAIL added comment lines" <<<"$out" && grep -q "explains o" <<<"$out"'
git -C "$tmp/proj3" config --unset diff.hide.textconv
rm "$tmp/proj3/.gitattributes"
printf 'x = 1\n# explains x\n' > "$tmp/proj3/a.py"

printf 'x\n' > "$proj/-dash.txt"
out=$(verify true -dash.txt); rc=$?
check "V10 untracked file whose name starts with -: ok, exit 0" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'
rm "$proj/-dash.txt"

proj4="$tmp/proj4"
git init -q "$proj4"
head -c 2097152 /dev/urandom > "$proj4/big.bin"
printf 'x = 1\n' > "$proj4/a.py"
git -C "$proj4" add big.bin a.py
git -C "$proj4" -c user.name=t -c user.email=t@t commit -q -m first
rm "$proj4/big.bin"
printf 'x = 2\n' > "$proj4/a.py"
out=$(cd "$proj4" && bash "$root/scripts/st-verify.sh" true big.bin a.py); rc=$?
check "V11 unstaged deletion of a 2 MiB binary and an edit: ok, exit 0" '[ $rc = 0 ] && grep -q "^ok" <<<"$out"'

proj5="$tmp/proj5"
git init -q "$proj5"
printf 'x = 1\n' > "$proj5/a.py"
git -C "$proj5" add a.py
git -C "$proj5" -c user.name=t -c user.email=t@t commit -q -m first
printf 'x = 1\n# explains x\n' > "$proj5/a.py"
mkdir "$proj5/b=c"
out=$(cd "$proj5" && TMPDIR='b=c' bash "$root/scripts/st-verify.sh" true a.py </dev/null); rc=$?
check "V12 relative TMPDIR with = still scans the diff" '[ $rc = 1 ] && grep -qxF "FAIL added comment lines" <<<"$out" && ! grep -q "^ok" <<<"$out"'

fv="$tmp/fakegitv13"; mkdir -p "$fv"
{
  printf '#!/usr/bin/env bash\n'
  printf 'case " $* " in\n'
  printf '  *" ls-files --error-unmatch -- $FAKE_F "*) if [ -n "${FAKE_N-}" ]; then n=$(( $(cat "$FAKE_N" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$FAKE_N"; [ "$n" = 2 ] && rm -f "$FAKE_F"; fi ;;\n'
  printf '  *" --no-index "*) [ -n "${FAKE_NI-}" ] && rm -f "$FAKE_F" ;;\n'
  printf 'esac\n'
  printf 'exec %q "$@"\n' "$(command -v git)"
} > "$fv/git"
chmod +x "$fv/git"

printf 'x = 1\n' > "$proj/v13.py"
out=$(cd "$proj" && FAKE_F=v13.py FAKE_N="$tmp/v13a.n" PATH="$fv:$PATH" bash "$root/scripts/st-verify.sh" true v13.py); rc=$?
check "V13a untracked file gone when the scan reaches it fails" '[ $rc = 1 ] && [ "$out" = "FAIL git diff failed: v13.py" ]'

printf 'x = 1\n' > "$proj/v13.py"
out=$(cd "$proj" && FAKE_F=v13.py FAKE_NI=1 PATH="$fv:$PATH" bash "$root/scripts/st-verify.sh" true v13.py); rc=$?
check "V13b untracked file gone before its no-index diff fails" '[ $rc = 1 ] && [ "$out" = "FAIL git diff failed: v13.py" ]'
rm -f "$proj/v13.py"

for s in st st-build st-fast st-quick; do
  check "skills/$s uses st-verify.sh" 'grep -qF "<plugin root>/scripts/st-verify.sh" "$root/skills/$s/SKILL.md"'
done
check "old inline grep gone from st and st-build" '! grep -qF "git diff -U0" "$root/skills/st/SKILL.md" "$root/skills/st-build/SKILL.md"'

exit $fail
