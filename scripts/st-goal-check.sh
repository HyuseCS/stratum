#!/usr/bin/env bash
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
usage() { echo 'usage: st-goal-check.sh goal|pass|ready|needs-user ...'; exit 2; }
refuse() { echo "refused: $1"; exit 2; }

valid_path() {
  case $1 in '' | /* | ./* | -* | *$'\n'* | *'`'*) return 1 ;; esac
  case /$1/ in */../*) return 1 ;; esac
}
valid_check() {
  local t=$1
  case $t in *$'\n'* | *'`'*) return 1 ;; esac
  t=${t#"${t%%[!$' \t']*}"}
  t=${t%"${t##*[!$' \t']}"}
  case $t in '' | true | : | 'exit 0') return 1 ;; esac
}
valid_base() { [[ $1 =~ ^[0-9a-f]{40}$ ]]; }
valid_run() { [[ $1 =~ ^q-[0-9]+-[0-9a-f]{4}$ ]]; }
valid_branch() {
  case $1 in *'`'*) return 1 ;; esac
  git check-ref-format "refs/heads/$1" >/dev/null 2>&1 && git check-ref-format --branch "$1" >/dev/null 2>&1
}
valid_root() {
  case $1 in *'`'*) return 1 ;; /*) ;; *) return 1 ;; esac
  [ -d "$1" ] && git -C "$1" rev-parse --show-toplevel >/dev/null 2>&1
}
valid_stage() { [ "$1" = edit ] || [ "$1" = commit ]; }
valid_edit() { case $1 in *$'\n'*) return 1 ;; esac; }
valid_question() {
  case $1 in *$'\n'*) return 1 ;; esac
  [[ $1 =~ [^$' \t'] ]]
}

no_link() {
  local p=$2
  while :; do
    [ -L "$1/$p" ] && return 1
    case $p in */*) p=${p%/*} ;; *) return 0 ;; esac
  done
}
same_root() { [ -n "$1" ] && [ "$1" = "$(realpath "$2")" ]; }
on_branch() { [ "$(git -C "$1" symbolic-ref -q HEAD)" = "refs/heads/$2" ]; }
clean_tree() {
  local f
  dirty=()
  while IFS= read -r -d '' f; do dirty+=("$f"); done < <(git -C "$1" diff --cached --name-only -z)
  while IFS= read -r -d '' f; do [ "$f" = .stratum/state.json ] || dirty+=("$f"); done < <(git -C "$1" diff --name-only -z)
  git -C "$1" diff --quiet
  [ $? -le 1 ] && git -C "$1" diff --cached --quiet && [ ${#dirty[@]} -eq 0 ]
}

qlist() { local f; for f; do printf ' %q' "$f"; done; }
head_line() {
  hsha=$(git -C "$root" rev-parse -q --verify 'HEAD^{commit}')
  hname=$(git -C "$root" symbolic-ref --short -q HEAD) || hname='(detached)'
}
tree_text() { if [ "$1" = 0 ]; then echo 'tree clean'; else echo "tree dirty:$(qlist "${dirty[@]}")"; fi; }
cleanup() { [ -z "$copy" ] || rm -rf "$copy"; copy=; }
fail() { cleanup; echo "QUICK FAIL $run $1"; exit 1; }

case ${1-} in
  pass) [ $# -eq 7 ] || usage ;;
  *) usage ;;
esac
root=$2 run=$3 base=$4 branch=$5 check=$6 path=$7
valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
valid_run "$run" || refuse 'run is not q-<seconds>-<4 hex>'
valid_base "$base" || refuse 'base is not a 40-character hex commit SHA'
valid_branch "$branch" || refuse 'branch is not a valid branch name without a backtick'
valid_check "$check" || refuse 'check is blank, true, :, exit 0, or holds a newline or a backtick'
valid_path "$path" || refuse 'path is empty, absolute, starts with ./ or -, has a .. part, a newline or a backtick'
no_link "$root" "$path" || refuse 'path is or sits under a symlink'

top=$(git rev-parse --show-toplevel 2>/dev/null) && top=$(realpath "$top")
copy=
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

echo "root $top"
same_root "$top" "$root" || fail root

head_line
sha=$hsha
echo "head $sha branch $hname base $base"
on_branch "$root" "$branch" || fail branch
git -C "$root" merge-base --is-ancestor "$base" "$sha" 2>/dev/null || fail base

n=$(git -C "$root" rev-list --count "$base..$sha")
echo "commits $n"
[ "$n" = 1 ] || fail commits

mapfile -d '' -t changed < <(git -C "$root" -c core.quotePath=false --literal-pathspecs diff --no-renames --name-only -z "$base" "$sha")
echo "paths$(qlist "${changed[@]}")"
[ ${#changed[@]} = 1 ] && [ "${changed[0]}" = "$path" ] || fail paths

clean_tree "$root"; t=$?
tree_text "$t"
[ "$t" = 0 ] || fail tree

copy=$(mktemp -d) || fail copy
git clone -q --no-checkout "$root" "$copy" && git -C "$copy" checkout -q --detach "$sha" || fail copy

(cd "$copy" && env -u ST_ROOT ST_VERIFY_BASE="$base" bash "$here/st-verify.sh" "$check" "$path") || fail check
echo PASS

csha=$(git -C "$copy" rev-parse HEAD)
echo "copy head $csha"
[ "$csha" = "$sha" ] || fail copy-head

cst=$(git -C "$copy" status --porcelain --untracked-files=no 2>&1) || cst="git status failed: $cst"
if [ -z "$cst" ]; then echo 'copy unchanged'; else mapfile -d '' -t cn < <(git -C "$copy" diff --no-renames --name-only -z HEAD); echo "copy changed:$(qlist "${cn[@]}")"; fi
[ -z "$cst" ] || fail copy-tree

cleanup
echo 'copy removed'

head_line
clean_tree "$root"; t=$?
echo "after head $hsha branch $hname $(tree_text "$t")"
[ "$hsha" = "$sha" ] || fail after-head
on_branch "$root" "$branch" || fail after-branch
[ "$t" = 0 ] || fail after-tree

echo "QUICK PASS $run $sha"
