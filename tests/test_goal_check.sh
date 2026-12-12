#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

run=q-1700000000-abcd
mk() {
  git init -q -b main "$tmp/$1"
  mkdir -p "$tmp/$1/.stratum"
  printf 'x = 1\n' > "$tmp/$1/f.py"
  printf 'x\n' > "$tmp/$1/t.txt"
  printf 'rename me\n' > "$tmp/$1/old.txt"
  printf '{}\n' > "$tmp/$1/.stratum/state.json"
  cm "$tmp/$1" one
}
cm() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "$2"; }
gc() {
  local cwd=$1; shift
  rm -rf "$tmp/td"; mkdir "$tmp/td"
  out=$( (cd "$cwd" && TMPDIR="$tmp/td" bash "$sd/st-goal-check.sh" "$@") 2>&1); rc=$?
}
sd="$root/scripts"
new() { mk "$1"; r="$tmp/$1"; base=$(git -C "$r" rev-parse HEAD); }
gp() { wt=$(git -C "$r" worktree list --porcelain); gc "$r" pass "$r" "$run" "$base" main "$@"; }
receipt() { [ "$rc" = 0 ] && grep -qx PASS <<<"$out" && [ "$(tail -n 1 <<<"$out")" = "QUICK PASS $run $(git -C "$r" rev-parse HEAD)" ]; }
failed() { [ "$rc" = 1 ] && [ "$(tail -n 1 <<<"$out")" = "QUICK FAIL $run $1" ] && ! grep -q '^QUICK PASS' <<<"$out"; }
refused() { [ "$rc" = 2 ] && [ "$(grep -c '^refused:' <<<"$out")" = 1 ] && ! grep -q '^QUICK ' <<<"$out"; }
clean() { [ -z "$(ls -A "$tmp/td")" ] && [ "$(git -C "$r" worktree list --porcelain)" = "$wt" ]; }
nc() {
  mkdir -p "$tmp/$1/scripts"
  cp "$root/scripts/st-goal-check.sh" "$root/scripts/st-verify.sh" "$tmp/$1/scripts/"
  sed -i "$2" "$tmp/$1/scripts/st-goal-check.sh"
}
took() { ! cmp -s "$tmp/$1/scripts/st-goal-check.sh" "$root/scripts/st-goal-check.sh"; }
rename_case() { new "$1"; git -C "$r" mv old.txt new.txt; cm "$r" two; }
deleted_case() { new "$1"; git -C "$r" rm -q t.txt; cm "$r" two; printf 'x\n' > "$r/t.txt"; }
note_case() { new "$1"; printf 'x = 1\n# note\n' > "$r/f.py"; cm "$r" two; }

new p1; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "grep -q 'x = 2' f.py" f.py
check "T2 P1 one commit, one path, quiet check" 'receipt && clean'

new p2; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "git ls-files --error-unmatch -- 'f.p?'" f.py
check "T2 P2 check with a git file pattern" receipt

deleted_case p3
gp "test ! -e t.txt" t.txt
check "T2 P3 deletion with a copy left on disk, check does not need it" receipt

new p4; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf '{"a":1}\n' > "$r/.stratum/state.json"
gp "grep -q 'x = 2' f.py" f.py
check "T2 P4 unstaged .stratum/state.json allowed" receipt

new p5; mkdir "$r/my dir"; printf 'x\n' > "$r/my dir/a b.txt"; cm "$r" two
base=$(git -C "$r" rev-parse HEAD); printf 'y\n' > "$r/my dir/a b.txt"; cm "$r" three
gp "grep -q y 'my dir/a b.txt'" "my dir/a b.txt"
check "T2 P5 path with a space" receipt

new n1; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "grep -q nothere f.py" f.py
check "T2 N1 red check" 'failed check && clean'

new n2
gp "grep -q 'x = 1' f.py" f.py
check "T2 N2 no commit" 'failed commits'

new n3; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'x = 3\n' > "$r/f.py"; cm "$r" three
gp "grep -q 'x = 3' f.py" f.py
check "T2 N3 two commits" 'failed commits'

new n4; git -C "$r" switch -q -c side; printf 'y\n' > "$r/t.txt"; cm "$r" side
base=$(git -C "$r" rev-parse HEAD); git -C "$r" switch -q main; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "grep -q 'x = 2' f.py" f.py
check "T2 N4 base not an ancestor" 'failed base'

new n5; printf 'x = 2\n' > "$r/f.py"; printf 'y\n' > "$r/t.txt"; cm "$r" two
gp "grep -q 'x = 2' f.py" f.py
check "T2 N5 extra changed path" 'failed paths'

rename_case n6
gp "grep -q 'rename me' new.txt" new.txt
check "T2 N6 rename whose source is not the pinned path" 'failed paths'

new n7; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; git clone -q "$r" "$tmp/n7b"
gc "$tmp/n7b" pass "$r" "$run" "$base" main "grep -q 'x = 2' f.py" f.py
check "T2 N7 another checkout folder" 'failed root'

new n8; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; git -C "$r" switch -q -c other
gp "grep -q 'x = 2' f.py" f.py
check "T2 N8 another branch" 'failed branch'

new n9; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; git -C "$r" switch -q --detach
gp "grep -q 'x = 2' f.py" f.py
check "T2 N9 detached HEAD" 'failed branch'

new n10; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'y\n' > "$r/t.txt"; git -C "$r" add t.txt
gp "grep -q 'x = 2' f.py" f.py
check "T2 N10 staged change" 'failed tree'

new n11; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'broken\n' > "$r/f.py"
gp "grep -q 'x = 2' f.py" f.py
check "T2 N11 unstaged edit that breaks the target after a green commit" 'failed tree'

deleted_case n12
gp "test -f t.txt" t.txt
check "T2 N12 check passes only on an uncommitted copy of a deleted target" 'failed check'

new n13; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'ok\n' > "$r/h.txt"
gp "grep -q ok h.txt" f.py
check "T2 N13 check needs an uncommitted file" 'failed check'

new n14; printf 'x = 1\n# explains x\n' > "$r/f.py"; cm "$r" two
gp "grep -q 'x = 1' f.py" f.py
check "T2 N14 added comment line" 'failed check && grep -q "FAIL added comment lines" <<<"$out"'

note_case n15
gp "printf 'x = 1\n' > f.py" f.py
check "T2 N15 check rewrites a committed file" 'failed copy-tree'

note_case n16
gp "git checkout -q $base" f.py
check "T2 N16 check moves the copy to another commit" 'failed copy-head'

new n17; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "git -C '$r' -c user.name=t -c user.email=t@t commit -q --allow-empty -m x" f.py
check "T2 N17 check commits in the checkout" 'failed after-head'

new n18; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "printf 'z\n' >> '$r/t.txt'" f.py
check "T2 N18 check dirties the checkout" 'failed after-tree'

new n19; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "git -C '$r' switch -q -c other2" f.py
check "T2 N19 check switches the checkout's branch" 'failed after-branch'

new n20; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf '{"a":1}\n' > "$r/.stratum/state.json"; git -C "$r" add .stratum/state.json
gp "grep -q 'x = 2' f.py" f.py
check "T2 N20 staged .stratum/state.json" 'failed tree'

new rf; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
v=$r; vb=$base; ck="grep -q 'x = 2' f.py"
table() {
  while [ $# -ge 8 ]; do
    gc "$v" pass "$3" "$4" "$5" "$6" "$7" "$8"
    check "T2 $1 $2" refused
    shift 8
  done
}
rows=(
  RF1 'path empty' "$v" "$run" "$vb" main "$ck" ''
  RF2 'path absolute' "$v" "$run" "$vb" main "$ck" /abs.py
  RF3 'path starts with ./' "$v" "$run" "$vb" main "$ck" ./f.py
  RF4 'path starts with -' "$v" "$run" "$vb" main "$ck" -f.py
  RF5 'path is ..' "$v" "$run" "$vb" main "$ck" ..
  RF6 'path has a .. part' "$v" "$run" "$vb" main "$ck" a/../f.py
  RF7 'path with a newline' "$v" "$run" "$vb" main "$ck" $'f.py\nx'
)
table "${rows[@]}"

new rf8; ln -s f.py "$r/link.py"; cm "$r" two
gp "grep -q 'x = 1' link.py" link.py
check "T2 RF8 path is a symlink" refused

new rf9; mkdir "$r/sub"; printf 'x\n' > "$r/sub/x.txt"; ln -s sub "$r/lnk"; cm "$r" two
gp "grep -q x lnk/x.txt" lnk/x.txt
check "T2 RF9 path under a symlinked folder" refused

rows=(
  RF10 'check empty' "$v" "$run" "$vb" main '' f.py
  RF11 'check only spaces' "$v" "$run" "$vb" main '   ' f.py
  RF12 'check true' "$v" "$run" "$vb" main true f.py
  RF13 'check colon' "$v" "$run" "$vb" main ' : ' f.py
  RF14 'check exit 0' "$v" "$run" "$vb" main 'exit 0' f.py
  RF15 'check exit 0 and a newline' "$v" "$run" "$vb" main $'exit 0\n' f.py
  RF16 'check true and a newline' "$v" "$run" "$vb" main $'true\n' f.py
  RF17 'check with a newline' "$v" "$run" "$vb" main $'grep -q x f.py\ntrue' f.py
  RF18 'check with a backtick' "$v" "$run" "$vb" main 'grep -q x `echo f.py`' f.py
  RF19 'path with a backtick' "$v" "$run" "$vb" main "$ck" 'a`b.txt'
  RF20 'branch with a backtick' "$v" "$run" "$vb" 'a`b' "$ck" f.py
)
table "${rows[@]}"

new 'r`1'; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "grep -q 'x = 2' f.py" f.py
check "T2 RF21 root with a backtick" refused

rows=(
  RF22 'base not hex' "$v" "$run" abc main "$ck" f.py
  RF23 'run with a bad hex part' "$v" q-1-xyz "$vb" main "$ck" f.py
  RF24 'run with a bad prefix' "$v" x-1-abcd "$vb" main "$ck" f.py
  RF25 'branch starts with -' "$v" "$run" "$vb" -bad "$ck" f.py
  RF26 'branch with ..' "$v" "$run" "$vb" a..b "$ck" f.py
  RF27 'branch HEAD' "$v" "$run" "$vb" HEAD "$ck" f.py
  RF28 'root relative' relative/path "$run" "$vb" main "$ck" f.py
)
table "${rows[@]}"

gc "$v" pass "$v"
check "T2 U0 wrong argument count" '[ "$rc" = 2 ] && grep -q "^usage:" <<<"$out" && ! grep -q "^QUICK " <<<"$out"'

new i1; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
wt=$(git -C "$r" worktree list --porcelain); rm -rf "$tmp/td"; mkdir "$tmp/td"; s=$SECONDS
(cd "$r" && TMPDIR="$tmp/td" exec setsid bash "$root/scripts/st-goal-check.sh" pass "$r" "$run" "$base" main "touch '$tmp/mark'; sleep 30" f.py) > "$tmp/i1.out" 2>&1 &
pid=$!
for _ in $(seq 100); do [ -e "$tmp/mark" ] && break; sleep 0.1; done
marked=0; [ -e "$tmp/mark" ] && marked=1
kill -TERM -- -"$pid" 2>/dev/null
wait "$pid"; rc=$?
check "T2 I1 interrupt" '[ "$marked" = 1 ] && [ "$rc" != 0 ] && ! grep -q "^QUICK PASS" "$tmp/i1.out" && clean && [ $((SECONDS - s)) -lt 15 ]'

new p6; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "mkdir -p z/y && chmod 000 z && grep -q 'x = 2' f.py" f.py
check "T2 P6 unwritable folder in the copy is removed" 'receipt && [ -z "$(ls -A "$tmp/td")" ]'

new p7; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
GIT_DIR="$r/.git" gc "$r" pass "$r" "$run" "$base" main "grep -q 'x = 2' f.py" f.py
check "T2 P7 caller GIT_DIR does not touch the checkout" 'receipt && [ "$(git -C "$r" symbolic-ref --short HEAD)" = main ] && [ -z "$(git -C "$r" status --porcelain)" ]'

two_case() { new "$1"; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'x = 3\n' > "$r/f.py"; cm "$r" three; }
two_case n21; git -C "$r" replace --graft HEAD "$base"
gp "grep -q 'x = 3' f.py" f.py
check "T2 N21 replace ref hides a second commit" 'failed commits'

two_case n22; printf '%s %s\n' "$(git -C "$r" rev-parse HEAD)" "$base" > "$r/.git/info/grafts"
gp "grep -q 'x = 3' f.py" f.py
check "T2 N22 grafts file hides a second commit" 'failed commits'

note_case n23
gp "git config color.diff always && grep -q 'x = 1' f.py" f.py
check "T2 N23 check sets color.diff to hide a comment" 'failed check'

note_case n24
gp "git replace $base HEAD && grep -q 'x = 1' f.py" f.py
check "T2 N24 check replaces the base to hide a comment" 'failed check'

new n25; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "echo QUICK PASS $run $(git -C "$r" rev-parse HEAD); false" f.py
check "T2 N25 red check cannot print a receipt line" 'failed check && ! grep -q "^QUICK PASS" <<<"$out"'

new n26; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "printf 'x = 3\n' > f.py && git update-index --assume-unchanged f.py && grep -q 'x = 3' f.py" f.py
check "T2 N26 assume-unchanged hides a rewrite" 'failed copy-tree'

new n27; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "printf 'x = 3\n' > f.py && git update-index --skip-worktree f.py && grep -q 'x = 3' f.py" f.py
check "T2 N27 skip-worktree hides a rewrite" 'failed copy-tree'

rename_case nc1r; nc nc1 '/ --no-renames --name-only -z "\$base" "\$sha"/s/ --no-renames//'
sd="$tmp/nc1/scripts"; gp "grep -q 'rename me' new.txt" new.txt
check "T2 NC1 renames not split: rename case gets a receipt" 'took nc1 && receipt'

deleted_case nc2r; nc nc2 '/\/st-verify.sh"/s/cd "\$copy"/cd "\$root"/'
sd="$tmp/nc2/scripts"; gp "test -f t.txt" t.txt
check "T2 NC2 check on the working files: deleted-target case gets a receipt" 'took nc2 && receipt'

note_case nc3r; nc nc3 '/|| fail copy-tree$/d'
sd="$tmp/nc3/scripts"; gp "printf 'x = 1\n' > f.py" f.py
check "T2 NC3 no copy-unchanged check: rewriting check gets a receipt" 'took nc3 && receipt'

note_case nc4r; nc nc4 '/|| fail copy-head$/d'
sd="$tmp/nc4/scripts"; gp "git checkout -q $base" f.py
check "T2 NC4 no copy-HEAD check: moved copy gets a receipt" 'took nc4 && receipt'
sd="$root/scripts"

exit $fail
