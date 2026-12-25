#!/usr/bin/env bash
set -u
root="$(CDPATH= cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d) && tmp=$(realpath "$tmp") || exit 1
trap 'rm -rf "$tmp"' EXIT
GIT_CEILING_DIRECTORIES=$tmp
export GIT_CEILING_DIRECTORIES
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
check "T2 N15 check rewrites a committed file" 'failed copy-tree && grep -qx "copy changed: f.py" <<<"$out"'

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

new p8; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; mkdir "$r/b=c"
out=$( (cd "$r" && TMPDIR='b=c' bash "$sd/st-goal-check.sh" pass "$r" "$run" "$base" main "grep -q 'x = 2' f.py" f.py) 2>&1); rc=$?
check "T2 P8 relative TMPDIR holding = in the checkout" 'receipt && [ -z "$(ls -A "$r/b=c")" ]'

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

fg="$tmp/fakegit4"; mkdir "$fg"
printf '#!/usr/bin/env bash\ncase " $* " in *" --no-renames --name-only -z $FAKE_BASE "*) printf "f.py\\0"; exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$fg/git"; chmod +x "$fg/git"
new n28; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
FAKE_BASE=$base PATH="$fg:$PATH" gp "grep -q 'x = 2' f.py" f.py
check "T2 N28 paths list producer fails" 'failed paths && grep -qx "paths f.py" <<<"$out"'

fr="$tmp/fakerm"; mkdir "$fr"
printf '#!/usr/bin/env bash\nfor a; do case $a in "$FAKE_TD"/?*) [ -e "$FAKE_ONCE" ] && break; [ -n "$FAKE_ONCE" ] && : > "$FAKE_ONCE"; exit 1 ;; esac; done\nexec %q "$@"\n' "$(command -v rm)" > "$fr/rm"; chmod +x "$fr/rm"
new n29; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
FAKE_TD="$tmp/td" FAKE_ONCE="$tmp/n29.once" PATH="$fr:$PATH" gp "grep -q nothere f.py" f.py
check "T2 N29 cleanup retry after a transient rm failure" 'failed check && [ -e "$tmp/n29.once" ] && ! grep -q "^copy left" <<<"$out" && clean'

new n30; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
FAKE_TD="$tmp/td" FAKE_ONCE='' PATH="$fr:$PATH" gp "grep -q nothere f.py" f.py
check "T2 N30 persistent rm failure is reported" 'failed check && [[ $(tail -n 2 <<<"$out" | head -n 1) == "copy left $tmp/td/"?* ]] && [ -n "$(ls -A "$tmp/td")" ]'
rm -rf "$tmp/td"

new n31; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
wt=$(git -C "$r" worktree list --porcelain); rm -rf "$tmp/td"; mkdir "$tmp/td"
(cd "$r" && echo "$BASHPID" > "$tmp/n31.pid" && FAKE_TD="$tmp/td" FAKE_ONCE="$tmp/n31.once" PATH="$fr:$PATH" TMPDIR="$tmp/td" exec bash "$sd/st-goal-check.sh" pass "$r" "$run" "$base" main "kill -TERM \$(cat '$tmp/n31.pid'); false" f.py) > "$tmp/n31.out" 2>&1; rc=$?
out=$(cat "$tmp/n31.out")
check "T2 N31 interrupt cleans the copy" '[ "$rc" = 130 ] && [ -e "$tmp/n31.once" ] && ! grep -q "^QUICK PASS" <<<"$out" && ! grep -q "^copy left" <<<"$out" && clean'

new n32; mkdir "$r/sub"; printf 'x = 2\n' > "$r/sub/f.py"; cm "$r" two
gp "grep -q 'x = 2' sub/f.py" sub//f.py
check "T2 N32 pass refuses a // path" refused

new n33; git init -q -b main "$tmp/n33sub"; git -C "$tmp/n33sub" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s1
git -C "$r" -c protocol.file.allow=always submodule -q add "$tmp/n33sub" sub; cm "$r" two; base=$(git -C "$r" rev-parse HEAD)
git -C "$r/sub" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s2
printf 'x = 2\n' > "$r/f.py"; cm "$r" three; git -C "$r" config diff.ignoreSubmodules all
gp "grep -q 'x = 2' f.py" f.py
check "T2 N33 submodule move hidden by diff.ignoreSubmodules" 'failed paths'

new n34; git -C "$r" rm -q t.txt; cm "$r" two
gp "printf 'x\n' > t.txt && test -f t.txt" t.txt
check "T2 N34 check writes the deleted path back" 'failed copy-tree && grep -qx "copy changed: t.txt" <<<"$out"'

new n35; printf 't.txt\n' > "$r/.gitignore"; cm "$r" two; base=$(git -C "$r" rev-parse HEAD); git -C "$r" rm -q t.txt; cm "$r" three
gp "printf 'x\n' > t.txt && test -f t.txt" t.txt
check "T2 N35 check writes the deleted path back as an ignored file" 'failed copy-tree && grep -qx "copy changed: t.txt" <<<"$out"'

new n36; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "printf 'y\n' > t.txt && git add t.txt && printf 'x\n' > t.txt && grep -q 'x = 2' f.py" f.py
check "T2 N36 check stages a change and restores the work tree" 'failed copy-tree && grep -qx "copy changed: t.txt" <<<"$out"'

new n37; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gp "printf 'y\n' > t.txt && git add t.txt && git update-index --assume-unchanged t.txt && grep -q 'x = 2' f.py" f.py
check "T2 N37 staged and assume-unchanged file is named once" 'failed copy-tree && grep -qx "copy changed: t.txt" <<<"$out"'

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

pl=$(cd "$root" && pwd -P)
gk='grep -q x f.py'
qu='Stop or go on?'
mkdir "$tmp/nogit"
pcmd() { local s=${out#*'ran exactly `'}; [ "$s" != "$out" ] && printf '%s\n' "${s%%'`'*}"; }
cnt() { grep -oF -- "$1" <<<"$out" | wc -l; }
gr() {
  grun=none
  [[ $pc =~ \ (q-[0-9]+-[0-9a-f]{4})\  ]] && grun=${BASH_REMATCH[1]}
  rm -rf "$tmp/td"; mkdir "$tmp/td"
  out=$( (cd "$r" && TMPDIR="$tmp/td" bash -c "$pc") 2>&1); rc=$?
}
greceipt() { local run=$grun; [ "$run" != none ] && receipt; }
gok() { [ "$grc" = 0 ] && [ "$pc" = "$(printf 'bash %q pass %q %q %q %q %q %q' "$pl/scripts/st-goal-check.sh" "$(realpath "$r")" "$grun" "$base" main "$1" "$2")" ] && greceipt; }
gc6() {
  local cwd=$1; shift
  rm -rf "$tmp/td"; mkdir "$tmp/td"
  raw=$( (cd "$cwd" && TMPDIR="$tmp/td" bash "$sd/st-goal-check.sh" "$@") 2>&1; e=$?; printf '#'; exit "$e"); rc=$?
  raw=${raw%'#'}; out=$(printf '%s' "$raw")
}
refused1() { local m=${raw%$'\n'}; [ "$rc" = 2 ] && [ "$m" != "$raw" ] && [[ $m == 'refused: '?* && $m != *$'\n'* ]]; }
grefused() { refused1 && ! grep -q '^Condition, judged' <<<"$out"; }
nu() { [ "$rc" = 0 ] && [ "$(tail -n 1 <<<"$out")" = "QUICK NEEDS USER $run head $(git -C "$1" rev-parse HEAD): $2" ]; }
nr() { [ "$rc" = 1 ] && [ "$out" = "not ready $1: $2" ]; }
t6() {
  local f=$1 n=$2 h=$3; shift 3
  while [ $# -ge $((n + 2)) ]; do
    gc6 "$v6" "$f" "${@:3:n}"
    check "T6 $1 $2" "$h"
    shift $((n + 2))
  done
}
gl_ok() {
  local ss='Start step, not part of the condition:' fr fb pre rest grun pass nd b a
  fr=$(realpath "$r"); fb=$(git -C "$r" rev-parse HEAD)
  pre=$(printf 'bash %q pass %q ' "$pl/scripts/st-goal-check.sh" "$fr")
  rest=${out#*"$pre"}; grun=${rest%% *}
  pass=$(printf 'bash %q pass %q %q %q %q %q %q' "$pl/scripts/st-goal-check.sh" "$fr" "$grun" "$fb" main "$gk" f.py)
  nd=$(printf 'bash %q needs-user %q %q' "$pl/scripts/st-goal-check.sh" "$fr" "$grun")
  b=${out%%"$ss"*}; a=${out#*"$ss"}
  [ "$rc" = 0 ] && [ "$(wc -l <<<"$out")" = 1 ] &&
    [[ $out == 'Condition, judged only on what this conversation shows after this /goal was set.'* ]] &&
    ! grep -q '^/goal' <<<"$out" &&
    [[ $out == *'does not count'* ]] && [[ $out == *"A hook's write to .stratum/state.json is not a file edit."* ]] &&
    [ "$(cnt "$ss")" = 1 ] && [[ $b != *turns* ]] &&
    [[ $grun =~ ^q-[0-9]+-[0-9a-f]{4}$ ]] &&
    [ "$(cnt "$pass")" = 1 ] && [[ $b == *"\`$pass\`"* ]] &&
    [ "$(cnt "$nd")" = 1 ] && [[ $b == *"\`$nd\`"* ]] &&
    [[ $a == *'follow it with the values of command (a).'* ]] && [[ $a == *'run command (b) with the question'* ]] &&
    [[ $out == *'The edit: change x' ]]
}

new g1; gc "$r" goal f.py "$gk" 'change x'
check "T6 G1 goal line form" gl_ok

new g2; mkdir "$r/my dir"; printf 'x\n' > "$r/my dir/a b.py"; cm "$r" two; base=$(git -C "$r" rev-parse HEAD)
c2="grep -q 'y' 'my dir/a b.py'"
gc "$r" goal 'my dir/a b.py' "$c2" 'change it'; grc=$rc
pc=$(pcmd); printf 'y\n' > "$r/my dir/a b.py"; cm "$r" three; gr
check "T6 G2 a path with a space and a check with a quote survive" 'gok "$c2" "my dir/a b.py"'

new g3; gc "$r" goal new.txt 'grep -q y new.txt' 'add new.txt'; grc=$rc
pc=$(pcmd); printf 'y\n' > "$r/new.txt"; cm "$r" two; gr
check "T6 G3 target untracked at goal time passes once committed" 'gok "grep -q y new.txt" new.txt'

new g4; printf '{"a":1}\n' > "$r/.stratum/state.json"
gc "$r" goal f.py "$gk" 'change x'
check "T6 G4 unstaged .stratum/state.json allowed" '[ "$rc" = 0 ] && grep -q "^Condition, judged" <<<"$out"'

new g5; git -C "$r" tag main; gc "$r" goal f.py "$gk" 'change x'; grc=$rc
pc=$(pcmd); printf 'x = 2\n' > "$r/f.py"; cm "$r" two; gr
check "T6 G5 a tag named like the branch" 'gok "$gk" f.py && grep -q "^head [0-9a-f]* branch main base " <<<"$out" && grep -q "^after head [0-9a-f]* branch main tree " <<<"$out" && ! grep -q heads/main <<<"$out"'

new g6; gc "$r" goal .cfg/f.py 'grep -q x .cfg/f.py' 'add .cfg/f.py'
check "T6 G6 dotfile path accepted" '[ "$rc" = 0 ] && grep -q "^Condition, judged" <<<"$out"'

new rg1; printf 'y\n' > "$r/t.txt"; git -C "$r" add t.txt
gc6 "$r" goal f.py "$gk" e
check "T6 RG1 staged change" grefused

new rg2; printf 'y\n' > "$r/t.txt"
gc6 "$r" goal f.py "$gk" e
check "T6 RG2 unstaged change to t.txt" grefused

new rg3; git -C "$r" switch -q --detach
gc6 "$r" goal f.py "$gk" e
check "T6 RG3 detached HEAD" grefused

new rg4; ln -s f.py "$r/link.py"; cm "$r" two
gc6 "$r" goal link.py 'grep -q x link.py' e
check "T6 RG4 symlink at the path" grefused

new rg5; mkdir "$r/sub"; printf 'x\n' > "$r/sub/x.txt"; ln -s sub "$r/lnk"; cm "$r" two
gc6 "$r" goal lnk/x.txt 'grep -q x lnk/x.txt' e
check "T6 RG5 path under a symlinked folder" grefused

new t6v; v6=$r; vb6=$base
mkdir -p "$v6/plain"
printf -v a4k '%4000s' ''; a4k=${a4k// /a}
rows=(
  RG6 'path starts with -' -f.py "$gk" e
  RG7 'path has a .. part' a/../f.py "$gk" e
  RG8 'edit with a newline' f.py "$gk" $'change x\nand y'
  RG9 'edit of 4000 characters' f.py "$gk" "$a4k"
  RG11 'check exit 0' f.py 'exit 0' e
  RG12 'check exit 0 and a newline' f.py $'exit 0\n' e
  RG13 'check true and a newline' f.py $'true\n' e
  RG14 'check with a newline' f.py $'grep -q x f.py\ntrue' e
  RG15 'check with a backtick' f.py 'grep -q x `echo f.py`' e
  RG16 'path with a backtick' 'a`b.txt' "$gk" e
)
t6 goal 3 grefused "${rows[@]}"

gc6 "$tmp/nogit" goal f.py "$gk" e
check "T6 RG10 not a git checkout" grefused

new rg17; git -C "$r" switch -q -c 'a`b'
gc6 "$r" goal f.py "$gk" e
check "T6 RG17 branch with a backtick" grefused

new 'g`1'
gc6 "$r" goal f.py "$gk" e
check "T6 RG18 root with a backtick" grefused

pq="$tmp/p\`q"; mkdir -p "$pq/scripts"
cp "$root/scripts/st-goal-check.sh" "$root/scripts/st-verify.sh" "$pq/scripts/"
sd="$pq/scripts"; gc6 "$v6" goal f.py "$gk" e; sd="$root/scripts"
check "T6 RG19 plugin folder with a backtick" grefused

r="$tmp/rg20"; git init -q -b main --object-format=sha256 "$r"; printf 'x = 1\n' > "$r/f.py"; cm "$r" one
gc6 "$r" goal f.py "$gk" e
check "T6 RG20 sha256 repository refused" '[ "$(git -C "$r" rev-parse --show-object-format)" = sha256 ] && grefused'

new rg21; git -C "$r" update-ref refs/remotes/o/x HEAD
git -C "$r" rev-parse -q --verify 'refs/remotes/o/x^{commit}' >/dev/null || exit 1
git -C "$r" symbolic-ref HEAD refs/remotes/o/x
gc6 "$r" goal f.py "$gk" e
check "T6 RG21 HEAD not on a local branch" grefused

rows=(
  RG22 'path with //' sub//f.py "$gk" e
  RG23 'path with a . part' sub/./f.py "$gk" e
  RG24 'path ending in /' sub/ "$gk" e
)
t6 goal 3 grefused "${rows[@]}"

git init -q -b main "$tmp/ub"
gc6 "$tmp/ub" goal f.py "$gk" e
check "T6 RG25 goal in a repo with no commit" '[ "$rc" = 2 ] && [ "$out" = "refused: HEAD has no commit" ]'

new g7; mkdir -p "$r/scripts" "$tmp/cdp/scripts"; cp "$root/scripts/st-goal-check.sh" "$root/scripts/st-verify.sh" "$r/scripts/"
cp7=$(printf 'bash %q pass ' "$(realpath "$r")/scripts/st-goal-check.sh")
out=$( (cd "$r" && CDPATH="$tmp/cdp" bash scripts/st-goal-check.sh goal f.py "$gk" e) 2>&1); rc=$?
check "T6 G7 exported CDPATH does not move the plugin folder" '[ "$rc" = 0 ] && [[ $out == *"\`$cp7"* ]]'

gc "$v6" needs-user "$v6" q-1700000000-abcd "$qu"
check "T6 U1 needs-user line" 'nu "$v6" "$qu"'

new u2; git clone -q "$r" "$tmp/u2b"; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc "$tmp/u2b" needs-user "$r" "$run" "$qu"
check "T6 U2 needs-user from a second clone" 'nu "$r" "$qu"'

gc "$v6" needs-user "$v6" "$run" "QUICK PASS? $qu"
check "T6 U3 a question that holds QUICK is allowed" 'nu "$v6" "QUICK PASS? $qu"'

rows=(
  RN1 'empty question' "$v6" "$run" ''
  RN2 'blank question' "$v6" "$run" '   '
  RN3 'two-line question' "$v6" "$run" $'Stop?\nGo on?'
  RN4 'bad run' "$v6" q-1-xyz "$qu"
  RN6 'relative root' relative/path "$run" "$qu"
)
mk t6v/relative/path
git -C "$v6/relative/path" rev-parse -q --verify HEAD >/dev/null || exit 1
t6 needs-user 3 refused1 "${rows[@]}"

gc6 "$v6" needs-user "$tmp/nogit" "$run" "$qu"
check "T6 RN5 root not a git checkout" refused1

new 'u`1'
gc6 "$r" needs-user "$r" "$run" "$qu"
check "T6 RN7 root with a backtick" refused1

gc6 "$v6" needs-user "$v6/plain" "$run" "$qu"
check "T6 RN8 needs-user root is a plain folder inside a checkout" refused1

gc6 "$v6" needs-user "$tmp/ub" "$run" "$qu"
check "T6 RN9 needs-user root with no commit" '[ "$rc" = 2 ] && [ "$out" = "refused: root has no commit" ]'

git init -q -b main "$tmp/ubh"; printf 'x\n' > "$tmp/ubh/HEAD"
gc6 "$v6" needs-user "$tmp/ubh" "$run" "$qu"
check "T6 RN10 needs-user root with no commit and a file named HEAD" '[ "$rc" = 2 ] && [ "$out" = "refused: root has no commit" ]'

gc "$v6" ready edit "$v6" "$vb6" main f.py
check "T6 R1a ready edit passes as is" '[ "$rc" = 0 ] && [ "$out" = "ready edit" ]'

new r1b; printf '{"a":1}\n' > "$r/.stratum/state.json"
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R1b ready edit passes with an unstaged .stratum/state.json" '[ "$rc" = 0 ] && [ "$out" = "ready edit" ]'

gc "$v6" ready edit "$v6" "$vb6" main new.txt
check "T6 R1c ready edit passes with path new.txt absent" '[ "$rc" = 0 ] && [ "$out" = "ready edit" ]'

new r2a; git clone -q "$r" "$tmp/r2ab"
gc "$tmp/r2ab" ready edit "$r" "$base" main f.py
check "T6 R2a ready edit fails from a second clone" 'nr edit root'

new r2b; git -C "$r" switch -q -c other
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2b ready edit fails on another branch" 'nr edit branch'

new r2c; git -C "$r" switch -q --detach
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2c ready edit fails on a detached HEAD" 'nr edit branch'

new r2d; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2d ready edit fails after a new commit" 'nr edit base'

new r2e; ln -s f.py "$r/link.py"; cm "$r" two; base=$(git -C "$r" rev-parse HEAD)
gc "$r" ready edit "$r" "$base" main link.py
check "T6 R2e ready edit fails on a symlink path" 'nr edit path'

new r2f; mkdir "$r/sub"; printf 'x\n' > "$r/sub/x.txt"; ln -s sub "$r/lnk"; cm "$r" two; base=$(git -C "$r" rev-parse HEAD)
gc "$r" ready edit "$r" "$base" main lnk/x.txt
check "T6 R2f ready edit fails on a path under a symlinked folder" 'nr edit path'

new r2g; printf 'y\n' > "$r/t.txt"; git -C "$r" add t.txt
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2g ready edit fails on a staged change" 'nr edit tree'

new r2h; printf 'y\n' > "$r/t.txt"
gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2h ready edit fails on an unstaged change to t.txt" 'nr edit tree'

fk="$tmp/fakegit"; mkdir "$fk"
printf '#!/usr/bin/env bash\ncase " $* " in *" $FAKE_FAIL "*) echo "fatal: fake" >&2; exit 128 ;; esac\nexec %q "$@"\n' "$(command -v git)" > "$fk/git"; chmod +x "$fk/git"

new r2i
FAKE_FAIL='diff --cached --name-only -z' PATH="$fk:$PATH" gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2i ready edit fails when the staged name list fails" 'nr edit tree'

new r2j
FAKE_FAIL='diff --name-only -z' PATH="$fk:$PATH" gc "$r" ready edit "$r" "$base" main f.py
check "T6 R2j ready edit fails when the unstaged name list fails" 'nr edit tree'

rows=(
  R3a 'stage build' build "$v6" "$vb6" main f.py
  R3b 'base abc' edit "$v6" abc main f.py
  R3c 'branch -bad' edit "$v6" "$vb6" -bad f.py
  R3d 'path ../x' edit "$v6" "$vb6" main ../x
  R3e 'path with a backtick' edit "$v6" "$vb6" main 'a`b.txt'
  R3f 'branch with a backtick' edit "$v6" "$vb6" 'a`b' f.py
)
t6 ready 5 refused1 "${rows[@]}"

new 'k`1'
gc6 "$r" ready edit "$r" "$base" main f.py
check "T6 R3g ready root with a backtick" refused1

gc6 "$v6" ready edit "$v6/plain" "$vb6" main f.py
check "T6 R3h ready root is a plain folder inside a checkout" refused1

new r4; printf 'x = 2\n' > "$r/f.py"; printf '{"a":1}\n' > "$r/.stratum/state.json"
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R4 ready commit passes with the edit" '[ "$rc" = 0 ] && [ "$out" = "ready commit" ]'

new r5; printf 'x = 2\n' > "$r/f.py"; git -C "$r" switch -q -c other
s0=$(git -C "$r" status --porcelain); h0=$(cd "$r" && sha256sum f.py)
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R5 ready commit fails after a branch switch after the edit and leaves the edit" 'nr commit branch && grep -qx "x = 2" "$r/f.py" && git -C "$r" diff --name-only | grep -qx f.py && [ "$(git -C "$r" status --porcelain)" = "$s0" ] && [ "$(cd "$r" && sha256sum f.py)" = "$h0" ]'

new r6; printf 'x = 2\n' > "$r/f.py"; printf 'y\n' > "$r/t.txt"
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R6 ready commit fails on another tracked change" 'nr commit tree'

new r7; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R7 ready commit fails after a commit" 'nr commit base'

snap() { (cd "$r" && git ls-files -s && git ls-files -z | xargs -0 sha256sum && git show-ref --head); }
new r9; printf 'u\n' > "$r/u.txt"; printf '{"a":1}\n' > "$r/.stratum/state.json"
s9=$(snap); touch -d '2001-01-01' "$r/f.py"
gc "$r" ready edit "$r" "$base" main f.py; e9="$rc $out"; a9=$(snap); u9=$(cat "$r/u.txt")
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R9 ready keeps files, staged entries and refs" '[ "$e9" = "0 ready edit" ] && [ "$a9" = "$s9" ] && [ "$u9" = u ] && [ "$rc" = 0 ] && [ "$out" = "ready commit" ] && [ "$(snap)" = "$s9" ] && [ "$(cat "$r/u.txt")" = u ]'

new r10; printf 'x = 2\n' > "$r/f.py"; git -C "$r" add f.py; git -C "$r" switch -q -c other
(cd "$r" && bash "$sd/st-goal-check.sh" ready commit "$r" "$base" main f.py && git -c user.name=t -c user.email=t@t commit -q -m x) >/dev/null 2>&1; rc=$?
check "T6 R10 a commit after a branch switch is refused" '[ "$rc" != 0 ] && [ "$(git -C "$r" rev-parse main)" = "$base" ] && [ "$(git -C "$r" rev-parse other)" = "$base" ] && [ "$(git -C "$r" diff --cached --name-only)" = f.py ] && grep -qx "x = 2" "$r/f.py"'

new r8; printf 'more\n' >> "$r/old.txt"; git -C "$r" mv old.txt new.txt
gc "$r" ready commit "$r" "$base" main new.txt
check "T6 R8 ready commit fails on a staged rename onto the path" 'nr commit tree'

new r11; printf 'x = 2\n' > "$r/f.py"; printf 'y\n' > "$r/t.txt"; git -C "$r" add t.txt; printf 'x\n' > "$r/t.txt"
s11=$(git -C "$r" ls-files -s)
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R11 ready commit fails on a staged change the work tree hides" 'nr commit tree && [ "$(git -C "$r" ls-files -s)" = "$s11" ] && [ "$(git -C "$r" diff --cached --name-only)" = t.txt ]'

new r12; printf 'x = 2\n' > "$r/f.py"; printf '{"a":1}\n' > "$r/.stratum/state.json"; git -C "$r" add .stratum/state.json
s12=$(git -C "$r" ls-files -s)
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R12 ready commit fails on a staged .stratum/state.json" 'nr commit tree && [ "$(git -C "$r" ls-files -s)" = "$s12" ] && [ "$(git -C "$r" diff --cached --name-only)" = .stratum/state.json ]'

new r13; printf 'x = 2\n' > "$r/f.py"; git -C "$r" add f.py; printf '{"a":1}\n' > "$r/.stratum/state.json"
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R13 ready commit passes with the staged edit and an unstaged .stratum/state.json" '[ "$rc" = 0 ] && [ "$out" = "ready commit" ]'

new r14; git init -q -b main "$tmp/r14sub"; git -C "$tmp/r14sub" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s1
git -C "$r" -c protocol.file.allow=always submodule -q add "$tmp/r14sub" sub; cm "$r" two; base=$(git -C "$r" rev-parse HEAD)
git -C "$r/sub" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s2
printf 'x = 2\n' > "$r/f.py"; git -C "$r" add sub; git -C "$r/sub" checkout -q HEAD~1; git -C "$r" config diff.ignoreSubmodules all
s14=$(git -C "$r" ls-files -s)
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R14 ready commit fails on a staged submodule move hidden by diff.ignoreSubmodules" 'nr commit tree && [ "$(git -C "$r" ls-files -s)" = "$s14" ] && [ "$(git -C "$r" diff --cached --ignore-submodules=none --name-only)" = sub ]'

new r15; git -C "$r" switch -q -c mate; git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m m1; git -C "$r" switch -q main
git -C "$r" -c user.name=t -c user.email=t@t merge -q --no-commit --no-ff mate >/dev/null 2>&1; printf 'x = 2\n' > "$r/f.py"
gc "$r" ready commit "$r" "$base" main f.py
check "T6 R15 ready commit fails on a pending merge that changes no file" 'nr commit tree && git -C "$r" rev-parse -q --verify MERGE_HEAD >/dev/null'
git -C "$r" merge --quit; gc "$r" ready commit "$r" "$base" main f.py
check "T6 R16 ready commit passes when that merge is gone" '[ "$rc" = 0 ] && [ "$out" = "ready commit" ]'

rrun='r-1700000000-abcd'
rh() { { git -C "$1" diff --no-ext-diff --no-color "$2" HEAD --; [ -z "${3-}" ] || cat "$1/$3"; } | sha256sum | cut -c1-64; }
rrec() {
  local f=$1 v=$2 h=$3 l; shift 3
  mkdir -p "$(dirname "$f")"
  { [ -s "$f" ] && echo; printf '## review | 2026-12-15T00:00:00Z | sha256 %s | %s\nsummary: s\n' "$h" "$v"; for l; do printf '%s\n' "$l"; done; } >> "$f"
}
rvrec() { rrec "$r/.stratum/advisor/branch/main.md" "$@"; }
rvpass() { [ "$rc" = 0 ] && [ "$(tail -n 1 <<<"$out")" = "REVIEW PASS $rrun $(git -C "$1" rev-parse HEAD)" ]; }
rvfail() { [ "$rc" = 1 ] && [ "$(tail -n 1 <<<"$out")" = "REVIEW FAIL $rrun $1" ] && ! grep -q '^REVIEW PASS' <<<"$out"; }
rvref() { refused1 && ! grep -q '^REVIEW ' <<<"$out"; }
rvusage() { [ "$rc" = 2 ] && [ "$(grep -cxF 'usage: st-goal-check.sh goal|pass|ready|needs-user|review|review-goal ...' <<<"$out")" = 1 ]; }
ruok() { [ "$rc" = 0 ] && [ "$(tail -n 1 <<<"$out")" = "REVIEW NEEDS USER $rrun head $(git -C "$r" rev-parse HEAD): $qu" ]; }
rw_r() { printf 'bash %q review %q %q %q' "$pl/scripts/st-goal-check.sh" "$(realpath "$r")" "$1" "$2"; [ -z "${3-}" ] || printf ' %q' "$3"; }
rw_n() { printf 'bash %q needs-user %q %q' "$pl/scripts/st-goal-check.sh" "$(realpath "$r")" "$1"; }
rw_a() { printf 'bash %q review %q' "$pl/scripts/st-advisor.sh" "$1"; [ -z "${2-}" ] || printf ' %q' "$2"; }
rwgrun() { grun=none; [[ $out =~ (r-[0-9]+-[0-9a-f]{4}) ]] && grun=${BASH_REMATCH[1]}; }
rw1_ok() {
  rwgrun
  [ "$rc" = 0 ] && [[ $out != *$'\n'* ]] && [ "${#out}" -le 4000 ] && [[ $grun =~ ^r-[0-9]+-[0-9a-f]{4}$ ]] &&
    [[ $out == 'Condition, judged only on what this conversation shows after this /goal was set.'* ]] &&
    [[ $out == *"\`$(rw_r "$grun" "$base")\`"* ]] && [[ $out == *"\`$(rw_n "$grun")\`"* ]] && [[ $out == *"\`$(rw_a "$base")\`"* ]] &&
    [[ $out == *'Rounds rule: one review, one fix round, one confirming review.'* ]] &&
    [[ $out == *'"No receipt after 3 reviews. Stop or go on?"'* ]]
}
rw2_ok() {
  local m; rwgrun; m=$(git -C "$r" rev-parse main)
  [ "$rc" = 0 ] && [[ $m =~ ^[0-9a-f]{40}$ ]] && [[ $out == *"\`$(rw_r "$grun" "$m")\`"* ]] && [[ $out == *"\`$(rw_a "$m")\`"* ]]
}
rw3_ok() { rwgrun; [ "$rc" = 0 ] && [[ $out == *"\`$(rw_r "$grun" "$base" p.md)\`"* ]] && [[ $out == *"\`$(rw_a "$base" p.md)\`"* ]]; }
rw5() {
  adc=1 rrc=1 rout= grun=none
  [ "$(PATH="$1:$PATH" command -v codex)" = "$1/codex" ] || return 0
  mkdir -p "$tmp/td"
  (cd "$r" && PATH="$1:$PATH" HERDR_ENV=0 TMPDIR="$tmp/td" bash "$root/scripts/st-advisor.sh" review "$base") > "$tmp/adv.out" 2>&1; adc=$?
  gc6 "$r" review-goal "$base"; rwgrun
  rm -rf "$tmp/td"; mkdir "$tmp/td"
  rout=$( (cd "$r" && TMPDIR="$tmp/td" bash -c "$(rw_r "$grun" "$base")") 2>&1 ); rrc=$?
}
rw5ok() { [ "$adc" = 0 ] && [ "$rrc" = 0 ] && [ "$(tail -n 1 <<<"$rout")" = "REVIEW PASS $grun $(git -C "$r" rev-parse HEAD)" ]; }
rw5bok() { [ "$adc" = 0 ] && [ "$rrc" = 1 ] && [ "$(tail -n 1 <<<"$rout")" = "REVIEW FAIL $grun open-high" ]; }

new rv1; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec APPROVED "$(rh "$r" "$base")"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV1 APPROVED at the current hash" 'rvpass "$r"'

new rv2; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec REVISE "$(rh "$r" "$base")" "- [MEDIUM] a: b Evidence: c" "- [LOW] a: b Evidence: c"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV2 REVISE with only MEDIUM and LOW" 'rvpass "$r"'

new rv3; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; hh=$(rh "$r" "$base")
printf 'x = 3\n' > "$r/f.py"; cm "$r" three
rvrec APPROVED "$hh"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV3 one more commit after the record" 'rvfail stale'

new rv4; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec REVISE "$(rh "$r" "$base")" "- [HIGH] a: b Evidence: c"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV4 REVISE with a HIGH finding" 'rvfail open-high'

new rv4b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec REVISE "$(rh "$r" "$base")" "- [CRITICAL] a: b Evidence: c"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV4b REVISE with a CRITICAL finding" 'rvfail open-high'

new rv4c; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec REVISE "$(rh "$r" "$base")" "- [INFO] x"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV4c REVISE with an INFO finding" 'rvfail open-high'

new rv5; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV5 no record file" 'rvfail no-record'

new rv5b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rrec "$tmp/rv5b.md" APPROVED "$(rh "$r" "$base")"; mkdir -p "$r/.stratum/advisor/branch"; ln -s "$tmp/rv5b.md" "$r/.stratum/advisor/branch/main.md"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV5b record file is a symlink" 'rvfail no-record'

new rv5c; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rrec "$tmp/rv5c/branch/main.md" APPROVED "$(rh "$r" "$base")"; ln -s "$tmp/rv5c" "$r/.stratum/advisor"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV5c advisor folder is a symlink" 'rvfail no-record'

new rv5d; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
mkdir -p "$r/.stratum/advisor/branch"; printf '## plan | 2026-12-15T00:00:00Z | sha256 %s | APPROVED\nsummary: s\n' "$(rh "$r" "$base")" > "$r/.stratum/advisor/branch/main.md"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV5d only a plan record" 'rvfail no-record'

new rv6; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec BLOCKED "$(rh "$r" "$base")" "reason: x"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV6 BLOCKED" 'rvfail blocked'

new rv6b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec "BLOCKED, user continued" "$(rh "$r" "$base")" "reason: x"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV6b BLOCKED, user continued" 'rvfail blocked'

new rv6c; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec MAYBE "$(rh "$r" "$base")"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV6c verdict MAYBE" 'rvfail verdict'

new rv7; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec APPROVED "$(rh "$r" "$base")"; printf 'y\n' > "$r/f.py"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV7 unstaged change to f.py" 'rvfail tree'

new rv7b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
rvrec APPROVED "$(rh "$r" "$base")"; printf '{"a":1}\n' > "$r/.stratum/state.json"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV7b only .stratum/state.json changed" 'rvpass "$r"'

new rv8; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; hh=$(rh "$r" "$base")
rvrec APPROVED "$hh"; rvrec REVISE "$hh" "- [HIGH] a: b Evidence: c"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV8 newer REVISE with a HIGH finding" 'rvfail open-high'

new rv8b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; hh=$(rh "$r" "$base")
rvrec REVISE "$hh" "- [HIGH] a: b Evidence: c"; rvrec APPROVED "$hh"
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV8b newer APPROVED after a REVISE with a HIGH finding" 'rvpass "$r"'

new rv9; printf 'x = 2\n' > "$r/f.py"; printf 'plan\n' > "$r/p.md"; cm "$r" two
rvrec APPROVED "$(rh "$r" "$base" p.md)"
gc "$r" review "$r" "$rrun" "$base" p.md
check "T7 RV9 committed plan file in the hash" 'rvpass "$r"'
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV9b same record without the plan argument" 'rvfail stale'
gc "$r" review "$r" "$rrun" "$base" q.md
check "T7 RV9c plan file does not exist" 'rvfail plan'

new rv10; git -C "$r" worktree add -q "$tmp/wt10" -b 'feat/x%y'; printf 'x = 2\n' > "$tmp/wt10/f.py"; cm "$tmp/wt10" two
rrec "$r/.stratum/advisor/branch/feat%2Fx%25y.md" APPROVED "$(rh "$tmp/wt10" "$base")"
gc "$tmp/wt10" review "$tmp/wt10" "$rrun" "$base"
check "T7 RV10 linked worktree reads the record of its branch" 'rvpass "$tmp/wt10"'

new rv10b; git -C "$r" worktree add -q "$tmp/wt10b" -b 'feat/x%y'; printf 'x = 2\n' > "$tmp/wt10b/f.py"; cm "$tmp/wt10b" two
rrec "$tmp/wt10b/.stratum/advisor/branch/feat%2Fx%25y.md" APPROVED "$(rh "$tmp/wt10b" "$base")"
gc "$tmp/wt10b" review "$tmp/wt10b" "$rrun" "$base"
check "T7 RV10b record only in the linked worktree" 'rvfail no-record'

new rv11; git -C "$r" switch -q -c side; printf 'y\n' > "$r/t.txt"; cm "$r" side; base=$(git -C "$r" rev-parse HEAD)
git -C "$r" switch -q main; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV11 base is not an ancestor of HEAD" 'rvfail base'

new rv11b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; git -C "$r" switch -q --detach
gc "$r" review "$r" "$rrun" "$base"
check "T7 RV11b detached HEAD" 'rvfail branch'

new rv11c; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; git clone -q "$r" "$tmp/rv11co"
gc "$tmp/rv11co" review "$r" "$rrun" "$base"
check "T7 RV11c run from another checkout" 'rvfail root'

new rv12; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc6 "$r" review "$r" q-1700000000-abcd "$base"
check "T7 RV12 run is q-" 'rvref'
gc6 "$r" review "$r" "$rrun" main
check "T7 RV12 base is main" 'rvref'
gc6 "$r" review "$r" "$rrun" "$base" ../x
check "T7 RV12 plan ../x" 'rvref'
gc6 "$r" review "$r" "$rrun" "$base" /abs
check "T7 RV12 plan /abs" 'rvref'

gc6 "$r" review "$r" "$rrun"
check "T7 RV12b three arguments" rvusage
gc6 "$r" review "$r" "$rrun" "$base" p.md extra
check "T7 RV12b six arguments" rvusage

gc6 "$r" review "$tmp/nogit" "$rrun" "$base"
check "T7 RV12c root is not a checkout" 'refused1 && [ "$out" = "refused: root is not an absolute git checkout folder without a backtick" ]'

new rv13; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc6 "$r" pass "$r" "$rrun" "$base" main "grep -q 'x = 2' f.py" f.py
check "T7 RV13 pass with an r- run" 'refused1 && ! grep -q "^QUICK " <<<"$out"'

new ru1; gc "$r" needs-user "$r" "$rrun" "$qu"
check "T7 RU1 needs-user with an r- run" ruok

new ru2; gc6 "$r" needs-user "$r" x-1700000000-abcd "$qu"
check "T7 RU2 needs-user with an x- run" refused1

new rw1; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; gc6 "$r" review-goal "$base"
check "T7 RW1 review-goal line" rw1_ok

new rw2; git -C "$r" switch -q -c feat2; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc6 "$r" review-goal main
check "T7 RW2 base main gives its SHA" rw2_ok

new rw3; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'p\n' > "$r/p.md"
gc6 "$r" review-goal "$base" p.md
check "T7 RW3 plan p.md ends R and A" rw3_ok

new rw4; gc6 "$r" review-goal nope
check "T7 RW4 base nope" refused1
gc6 "$r" review-goal -x
check "T7 RW4 base -x" refused1

new rw4b; git -C "$r" switch -q -c side; printf 'y\n' > "$r/t.txt"; cm "$r" side; sb=$(git -C "$r" rev-parse HEAD)
git -C "$r" switch -q main; printf 'x = 2\n' > "$r/f.py"; cm "$r" two
gc6 "$r" review-goal "$sb"
check "T7 RW4 base not an ancestor of HEAD" refused1

new rw4c; git -C "$r" switch -q --detach
gc6 "$r" review-goal "$base"
check "T7 RW4 detached HEAD" refused1

new rw4d
gc6 "$r" review-goal "$base" q.md
check "T7 RW4 plan q.md does not exist" refused1

new rw4e; printf 'p\n' > "$r/p.md"; ln -s p.md "$r/l.md"
gc6 "$r" review-goal "$base" l.md
check "T7 RW4 plan l.md is a symlink" refused1

new rw4f
gc6 "$r" review-goal "$base" ../x
check "T7 RW4 plan ../x" refused1

new rw4g; gc6 "$r" review-goal "$base"
check "T7 RW4g base is HEAD" '[ "$rc" = 2 ] && [ "$out" = "refused: base is HEAD: nothing to review" ]'

new rw4h; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf 'x = 1\n' > "$r/f.py"; cm "$r" three
gc6 "$r" review-goal "$base"
check "T7 RW4h base with an empty diff to HEAD" '[ "$rc" = 2 ] && [ "$out" = "refused: base is HEAD: nothing to review" ]'

new rw5; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf '{"mode": "codex"}\n' > "$r/.stratum/advisor.json"
mkdir "$tmp/cx5a"
cat > "$tmp/cx5a/codex" <<'STUB'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do [ "$1" = -o ] && o=$2; shift; done
printf '%s\n' '{"verdict":"APPROVED","summary":"s","findings":[]}' > "$o"
STUB
chmod +x "$tmp/cx5a/codex"
rw5 "$tmp/cx5a"
check "T7 RW5 real st-advisor writes an APPROVED record, R passes" rw5ok

new rw5b; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf '{"mode": "codex"}\n' > "$r/.stratum/advisor.json"
mkdir "$tmp/cx5b"
cat > "$tmp/cx5b/codex" <<'STUB'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do [ "$1" = -o ] && o=$2; shift; done
printf '%s\n' '{"verdict":"REVISE","summary":"s","findings":[{"claim":"c","evidence":"e","location":"f.py:1","severity":"HIGH"}]}' > "$o"
STUB
chmod +x "$tmp/cx5b/codex"
rw5 "$tmp/cx5b"
check "T7 RW5b real st-advisor writes a HIGH REVISE, R fails open-high" rw5bok

new rw5c; printf 'x = 2\n' > "$r/f.py"; cm "$r" two; printf '{"mode": "codex"}\n' > "$r/.stratum/advisor.json"
mkdir "$tmp/cx5c"
cat > "$tmp/cx5c/codex" <<'STUB'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do [ "$1" = -o ] && o=$2; shift; done
echo 'session id: 01a2a8ae-0000-7000-8000-00000000000c' >&2
printf '%s\n' '{"verdict":"REVISE","summary":"s","findings":[{"claim":"c","evidence":"e","location":"f.py:1","severity":"MEDIUM"}]}' > "$o"
STUB
chmod +x "$tmp/cx5c/codex"
rw5 "$tmp/cx5c"
check "T7 RW5c T-B7 real st-advisor writes a MEDIUM REVISE that ends with the session line, R passes" 'rw5ok && [ "$(tail -n 1 "$r/.stratum/advisor/branch/main.md")" = "session: 01a2a8ae-0000-7000-8000-00000000000c" ]'

new rw6; gc6 "$tmp/nogit" review-goal "$base"
check "T7 RW6 not in a git checkout" '[ "$rc" = 2 ] && [ "$out" = "refused: not in a git checkout" ]'
git init -q -b main "$tmp/rw6ub"; gc6 "$tmp/rw6ub" review-goal main
check "T7 RW6 HEAD has no commit" '[ "$rc" = 2 ] && [ "$out" = "refused: HEAD has no commit" ]'
new rw6b; git -C "$r" update-ref refs/remotes/o/x HEAD; git -C "$r" symbolic-ref HEAD refs/remotes/o/x
gc6 "$r" review-goal "$base"
check "T7 RW6 HEAD is not on a local branch" '[ "$rc" = 2 ] && [ "$out" = "refused: HEAD is not on a local branch" ]'
new rw6c; pq2="$tmp/w\`q"; mkdir -p "$pq2/scripts"; cp "$root/scripts/st-goal-check.sh" "$pq2/scripts/"
sd="$pq2/scripts"; gc6 "$r" review-goal "$base"; sd="$root/scripts"
check "T7 RW6 plugin folder holds a backtick" '[ "$rc" = 2 ] && [ "$out" = "refused: plugin folder holds a backtick" ]'

c7=$(cat <<'C7'
## Review-fix goal

On the user's request for a review-fix goal, run `bash <plugin root>/scripts/st-goal-check.sh review-goal <base> [<plan file>]` from the checkout root, with a repo-relative plan file, and show its line word for word. The user sets it with `/goal`.
In the goal run, follow the goal line:
1. The review point: the `st-advisor.sh review` command the goal line names, from the checkout root.
2. Check each finding against the source first. Send the real ones to `st-build`, and commit each fix yourself, as `<plugin root>/skills/st/commit.md` says.
3. The confirming review: the same review point again.
4. Run the goal line's `review` command exactly as written. On `REVIEW FAIL`, follow the rounds rule of the goal line.
C7
)
rs1_ok() {
  local f=$root/skills/st-build/SKILL.md a b sec l
  [ "$(grep -cxF '## Review-fix goal' "$f")" = 1 ] || return 1
  a=$(grep -nxF '## Review-fix goal' "$f" | cut -d: -f1); b=$(grep -nxF '## Advisor' "$f" | head -n1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] || return 1
  sec=$(awk '/^## /{s=($0=="## Review-fix goal")} s' "$f")
  while IFS= read -r l; do [ -z "$l" ] || grep -qxF -- "$l" <<<"$sec" || return 1; done <<<"$c7"
}
check "T7 RS1 st-build has the Review-fix goal section" rs1_ok

exit $fail
