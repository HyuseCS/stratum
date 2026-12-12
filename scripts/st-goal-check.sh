#!/usr/bin/env bash
gvs=$(git rev-parse --local-env-vars) || { echo 'refused: cannot list git env vars'; exit 2; }
mapfile -t gv <<<"$gvs"
unset "${gv[@]}"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
usage() { echo 'usage: st-goal-check.sh goal|pass|ready|needs-user ...'; exit 2; }
refuse() { echo "refused: $1"; exit 2; }
g() { GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none git "$@"; }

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
  g check-ref-format "refs/heads/$1" >/dev/null 2>&1 && g check-ref-format --branch "$1" >/dev/null 2>&1
}
valid_root() {
  case $1 in *'`'*) return 1 ;; /*) ;; *) return 1 ;; esac
  [ -d "$1" ] && g -C "$1" rev-parse --show-toplevel >/dev/null 2>&1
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
on_branch() { [ "$(g -C "$1" symbolic-ref -q HEAD)" = "refs/heads/$2" ]; }
clean_tree() {
  local f
  dirty=()
  while IFS= read -r -d '' f; do dirty+=("$f"); done < <(g -C "$1" diff --cached --name-only -z)
  while IFS= read -r -d '' f; do [ "$f" = .stratum/state.json ] || dirty+=("$f"); done < <(g -C "$1" diff --name-only -z)
  g -C "$1" diff --quiet
  [ $? -le 1 ] && g -C "$1" diff --cached --quiet && [ ${#dirty[@]} -eq 0 ]
}

qlist() { local f; for f; do printf ' %q' "$f"; done; }
head_line() {
  hsha=$(g -C "$root" rev-parse -q --verify 'HEAD^{commit}')
  hname=$(g -C "$root" symbolic-ref --short -q HEAD) || hname='(detached)'
}
tree_text() { if [ "$1" = 0 ]; then echo 'tree clean'; else echo "tree dirty:$(qlist "${dirty[@]}")"; fi; }
cleanup() {
  [ -n "$copy" ] || return 0
  find "$copy" -type d ! -perm -u+rwx -exec chmod u+rwx {} \; 2>/dev/null
  rm -rf "$copy" 2>/dev/null && copy=
}
fail() { cleanup; copy=; echo "QUICK FAIL $run $1"; exit 1; }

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

top=$(g rev-parse --show-toplevel 2>/dev/null) && top=$(realpath "$top")
copy=
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

echo "root $top"
same_root "$top" "$root" || fail root

head_line
sha=$hsha
echo "head $sha branch $hname base $base"
on_branch "$root" "$branch" || fail branch
g -C "$root" merge-base --is-ancestor "$base" "$sha" 2>/dev/null || fail base

n=$(g -C "$root" rev-list --count "$base..$sha")
echo "commits $n"
[ "$n" = 1 ] || fail commits

mapfile -d '' -t changed < <(g -C "$root" -c core.quotePath=false --literal-pathspecs diff --no-renames --name-only -z "$base" "$sha")
echo "paths$(qlist "${changed[@]}")"
[ ${#changed[@]} = 1 ] && [ "${changed[0]}" = "$path" ] || fail paths

clean_tree "$root"; t=$?
tree_text "$t"
[ "$t" = 0 ] || fail tree

copy=$(mktemp -d) || fail copy
g clone -q --no-checkout "$root" "$copy" && g -C "$copy" checkout -q --detach "$sha" || fail copy

vout=$(cd "$copy" && env -u ST_ROOT ST_VERIFY_BASE="$base" bash "$here/st-verify.sh" "$check" "$path" 2>&1); vrc=$?
printf '%s\n' "$vout" | sed 's/^QUICK /  QUICK /'
[ "$vrc" = 0 ] || fail check
echo PASS

csha=$(g -C "$copy" rev-parse HEAD)
echo "copy head $csha"
[ "$csha" = "$sha" ] || fail copy-head

cst=$(g -C "$copy" -c core.fsmonitor=false status --porcelain --untracked-files=no 2>&1) || cst="git status failed: $cst"
mapfile -d '' -t lsv < <(g -C "$copy" ls-files -v -z)
wait "$!" || cst+=" ls-files failed"
hid=()
for e in "${lsv[@]}"; do [[ $e = [[:lower:]S]\ * ]] && hid+=("${e:2}"); done
[ ${#hid[@]} = 0 ] || cst+=" hidden:$(qlist "${hid[@]}")"
mapfile -d '' -t cn < <(g -C "$copy" -c core.fsmonitor=false diff --no-renames --name-only -z HEAD)
if [ -z "$cst" ]; then echo 'copy unchanged'; else echo "copy changed:$(qlist "${cn[@]}" "${hid[@]}")"; fi
[ -z "$cst" ] || fail copy-tree

c=$copy
cleanup
[ ! -e "$c" ] || fail copy-removed
echo 'copy removed'

head_line
clean_tree "$root"; t=$?
echo "after head $hsha branch $hname $(tree_text "$t")"
[ "$hsha" = "$sha" ] || fail after-head
on_branch "$root" "$branch" || fail after-branch
[ "$t" = 0 ] || fail after-tree

echo "QUICK PASS $run $sha"
