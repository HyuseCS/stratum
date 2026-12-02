#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/scripts/st-worktree.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
tmp=$(cd "$tmp" && pwd -P)
export HOME="$tmp/home" GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir -p "$HOME"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
run() { (cd "$tmp/main" && bash "$script" "$@" >"$tmp/out" 2>"$tmp/err"); rc=$?; }
mem() { printf '%s/.claude/projects/%s/memory' "$HOME" "$(printf %s "$1" | tr -c 'A-Za-z0-9' '-')"; }
linked() { [ -e "$1/.claude/settings.local.json" ] || [ -L "$1/.claude/settings.local.json" ] || [ -L "$(mem "$1")" ]; }
last() { tail -n 1 "$tmp/out"; }

git init -q -b main "$tmp/main"
mkdir "$tmp/main/.claude"
echo '{}' > "$tmp/main/.claude/settings.local.json"
git -C "$tmp/main" commit -q --allow-empty -m init

mkdir "$tmp/main-fake"
run br-fake fake
check "C1 rc 1" '[ "$rc" = 1 ]'
check "C1 stdout empty" '[ ! -s "$tmp/out" ]'
check "C1 stderr names the path" 'grep -qxF "st-worktree.sh: $tmp/main-fake exists and is not a worktree of this repo on br-fake" "$tmp/err"'
check "C1 no links" '! linked "$tmp/main-fake"'
check "C1 no branch" '! git -C "$tmp/main" show-ref --verify --quiet refs/heads/br-fake'

git -C "$tmp/main" worktree add -q -b br-other "$tmp/main-other"
run br-asked other
check "C2 rc 1" '[ "$rc" = 1 ]'
check "C2 stdout empty" '[ ! -s "$tmp/out" ]'
check "C2 no links" '! linked "$tmp/main-other"'
check "C2 no branch" '! git -C "$tmp/main" show-ref --verify --quiet refs/heads/br-asked'

git -C "$tmp/main" worktree add -q -b br-a "$tmp/main-a"
git -C "$tmp/main" worktree add -q -b br-b "$tmp/main-b"
run br-b a
check "C3 rc 1" '[ "$rc" = 1 ]'
check "C3 stdout empty" '[ ! -s "$tmp/out" ]'
check "C3 no links in main-a" '! linked "$tmp/main-a"'

git -C "$tmp/main" worktree add -q -b br-s "$tmp/main-s"
rm -rf "$tmp/main-s"
mkdir "$tmp/main-s"
check "C4 setup: stale record still registered" 'git -C "$tmp/main" worktree list --porcelain | grep -qxF "worktree $tmp/main-s"'
run br-s s
check "C4 rc 1" '[ "$rc" = 1 ]'
check "C4 stdout empty" '[ ! -s "$tmp/out" ]'
check "C4 no links" '! linked "$tmp/main-s"'

ln -s "$tmp/nowhere" "$tmp/main-d"
run br-d d
check "C5 rc 1" '[ "$rc" = 1 ]'
check "C5 stdout empty" '[ ! -s "$tmp/out" ]'
check "C5 still a symlink to nowhere" '[ -L "$tmp/main-d" ] && [ "$(readlink "$tmp/main-d")" = "$tmp/nowhere" ]'
check "C5 no branch" '! git -C "$tmp/main" show-ref --verify --quiet refs/heads/br-d'

git -C "$tmp/main" worktree add -q -b br-o "$tmp/main-o"
cp -r "$tmp/main-o" "$tmp/main-c"
run br-o c
check "C6 copy rc 1" '[ "$rc" = 1 ]'
check "C6 copy stdout empty" '[ ! -s "$tmp/out" ]'
check "C6 copy no links" '! linked "$tmp/main-c"'
run br-o o
check "C6 real worktree rc 0" '[ "$rc" = 0 ]'
check "C6 real worktree stdout ends with path" '[ "$(last)" = "$tmp/main-o" ]'

git init -q -b br-i "$tmp/main-i"
run br-i i
check "C7 rc 1" '[ "$rc" = 1 ]'
check "C7 stdout empty" '[ ! -s "$tmp/out" ]'
check "C7 no links" '! linked "$tmp/main-i"'

git -C "$tmp/main" worktree add -q -b br-ok "$tmp/main-ok"
run br-ok ok
check "C8 rc 0" '[ "$rc" = 0 ]'
check "C8 stdout ends with path" '[ "$(last)" = "$tmp/main-ok" ]'
check "C8 settings link points to main" '[ "$(readlink "$tmp/main-ok/.claude/settings.local.json")" = "$tmp/main/.claude/settings.local.json" ]'
check "C8 memory link" '[ -L "$(mem "$tmp/main-ok")" ]'

bs="$tmp/main-a"'\tb'
git -C "$tmp/main" worktree add -q -b br-bs "$bs"
run br-bs 'a\tb'
check "C9 rc 0" '[ "$rc" = 0 ]'
check "C9 stdout ends with path" '[ "$(last)" = "$bs" ]'

git -C "$tmp/main" tag rel
git -C "$tmp/main" branch rel
git -C "$tmp/main" worktree add -q "$tmp/main-rel" rel
check "C10 setup: worktree on branch rel" '[ "$(git -C "$tmp/main-rel" symbolic-ref -q HEAD)" = refs/heads/rel ]'
run rel rel
check "C10 rc 0" '[ "$rc" = 0 ]'
check "C10 stdout ends with path" '[ "$(last)" = "$tmp/main-rel" ]'

run br-new new
check "C11 rc 0" '[ "$rc" = 0 ]'
check "C11 stdout ends with path" '[ "$(last)" = "$tmp/main-new" ]'
check "C11 branch created" '[ "$(git -C "$tmp/main-new" symbolic-ref --short HEAD)" = br-new ]'
check "C11 settings link" '[ -L "$tmp/main-new/.claude/settings.local.json" ]'

run br-only
check "C12 usage rc 2" '[ "$rc" = 2 ]'

if git -C "$tmp/main" worktree add -h 2>&1 | grep -q relative-paths; then
  git -C "$tmp/main" worktree add -q --relative-paths -b br-r "$tmp/main-r"
  check "C13 setup: gitdir holds a relative path" 'reg="$(git -C "$tmp/main-r" rev-parse --absolute-git-dir)/gitdir"; [ -s "$reg" ] && [ "$(head -c1 "$reg")" != / ]'
  run br-r r
  check "C13 relative-paths worktree rc 0" '[ "$rc" = 0 ]'
  check "C13 stdout ends with path" '[ "$(last)" = "$tmp/main-r" ]'
else
  echo "skip C13: git has no --relative-paths"
fi

run br-t topic/
first=$(last)
check "C14 first call rc 0" '[ "$rc" = 0 ]'
run br-t topic/
check "C14 second call rc 0" '[ "$rc" = 0 ]'
check "C14 second call prints the same path" '[ -n "$first" ] && [ "$(last)" = "$first" ]'

exit $fail
