#!/usr/bin/env bash
gvs=$(git rev-parse --local-env-vars) || { echo 'refused: cannot list git env vars'; exit 2; }
mapfile -t gv <<<"$gvs"
unset "${gv[@]}"
here=$(CDPATH= cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
usage() { echo 'usage: st-goal-check.sh goal|pass|ready|needs-user|review|review-goal ...'; exit 2; }
refuse() { echo "refused: $1"; exit 2; }
g() { GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=/dev/null/none git "$@"; }

valid_path() {
  case $1 in '' | /* | -* | *$'\n'* | *'`'*) return 1 ;; esac
  case /$1/ in */../*|*/./*|*//*) return 1 ;; esac
}
valid_check() {
  local t=$1
  case $t in *$'\n'* | *'`'*) return 1 ;; esac
  t=${t#"${t%%[!$' \t']*}"}
  t=${t%"${t##*[!$' \t']}"}
  case $t in '' | true | : | 'exit 0') return 1 ;; esac
}
valid_base() { [[ $1 =~ ^[0-9a-f]{40}$ ]]; }
valid_run() { [[ $1 =~ ^${2:-q}-[0-9]+-[0-9a-f]{4}$ ]]; }
valid_branch() {
  case $1 in *'`'*) return 1 ;; esac
  g check-ref-format "refs/heads/$1" >/dev/null 2>&1 && g check-ref-format --branch "$1" >/dev/null 2>&1
}
valid_root() {
  local t r
  case $1 in *'`'*) return 1 ;; /*) ;; *) return 1 ;; esac
  [ -d "$1" ] && t=$(g -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 1
  t=$(realpath "$t" 2>/dev/null) && r=$(realpath "$1" 2>/dev/null) && [ "$t" = "$r" ]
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
  while IFS= read -r -d '' f; do dirty+=("$f"); done < <(g -C "$1" diff --cached --name-only -z --ignore-submodules=none 2>/dev/null)
  wait "$!" || return 1
  while IFS= read -r -d '' f; do [ "$f" = .stratum/state.json ] || dirty+=("$f"); done < <(g -C "$1" diff --name-only -z --ignore-submodules=none 2>/dev/null)
  wait "$!" || return 1
  g -C "$1" diff --quiet --ignore-submodules=none 2>/dev/null
  [ $? -le 1 ] && g -C "$1" diff --cached --quiet --ignore-submodules=none 2>/dev/null && [ ${#dirty[@]} -eq 0 ]
}

qlist() { local f; for f; do printf ' %q' "$f"; done; }
head_line() {
  hsha=$(g -C "$root" rev-parse -q --verify 'HEAD^{commit}')
  hname=$(g -C "$root" symbolic-ref -q HEAD) || hname='(detached)'
  hname=${hname#refs/heads/}
}
tree_text() { if [ "$1" = 0 ]; then echo 'tree clean'; else echo "tree dirty:$(qlist "${dirty[@]}")"; fi; }
cleanup() {
  [ -n "$copy" ] || return 0
  find "$copy" -type d ! -perm -u+rwx -exec chmod u+rwx {} \; 2>/dev/null
  rm -rf "$copy" 2>/dev/null && copy=
}
drop_copy() {
  cleanup
  [ -z "$copy" ] || cleanup
  [ -z "$copy" ] || echo "copy left $copy"
  copy=
}
fail() { drop_copy; echo "QUICK FAIL $run $1"; exit 1; }

needs_user() {
  local w=QUICK
  root=$1 run=$2
  valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
  valid_run "$run" '[qr]' || refuse 'run is not q- or r-<seconds>-<4 hex>'
  [[ $run == r-* ]] && w=REVIEW
  valid_question "$3" || refuse 'question is blank or holds a newline'
  sha=$(g -C "$root" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null) || refuse 'root has no commit'
  printf '%s\n' "$w NEEDS USER $run head $sha: $3"
  exit 0
}
rfail() { echo "REVIEW FAIL $run $1"; exit 1; }
review() {
  local plan=${4-} top common f h l rh= v= bad=0 inrec=0
  local hre='^## review [|] [^|]* [|] sha256 ([0-9a-f]{64}) [|] (.*)$'
  root=$1 run=$2 base=$3
  valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
  valid_run "$run" r || refuse 'run is not r-<seconds>-<4 hex>'
  valid_base "$base" || refuse 'base is not a 40-character hex commit SHA'
  [ $# = 3 ] || valid_path "$plan" || refuse 'plan path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick'
  top=$(g rev-parse --show-toplevel 2>/dev/null) && top=$(realpath "$top")
  echo "root $top"
  same_root "$top" "$root" || rfail root
  head_line
  echo "head $hsha branch $hname base $base"
  on_branch "$root" "$hname" || rfail branch
  g -C "$root" merge-base --is-ancestor "$base" "$hsha" 2>/dev/null || rfail base
  clean_tree "$root" || rfail tree
  [ $# = 3 ] || { no_link "$root" "$plan" && [ -f "$root/$plan" ]; } || rfail plan
  h=$(set -o pipefail; { g -C "$root" diff --no-ext-diff --no-color "$base" "$hsha" -- && { [ $# = 3 ] || cat -- "$root/$plan"; }; } | sha256sum) || rfail hash
  h=${h%% *}
  [[ $h =~ ^[0-9a-f]{64}$ ]] || rfail hash
  common=$(g -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || rfail no-record
  f=${hname//[%]/%25}
  f=.stratum/advisor/branch/${f//\//%2F}.md
  echo "record $(dirname "$common")/$f"
  no_link "$(dirname "$common")" "$f" && [ -f "$(dirname "$common")/$f" ] || rfail no-record
  while IFS= read -r l || [ -n "$l" ]; do
    if [[ $l =~ $hre ]]; then rh=${BASH_REMATCH[1]} v=${BASH_REMATCH[2]} bad=0 inrec=1
    elif [[ $l == '## '* ]]; then inrec=0
    elif [ $inrec = 1 ] && [[ $l == '- '* && $l != '- [MEDIUM] '* && $l != '- [LOW] '* ]]; then bad=1
    fi
  done < "$(dirname "$common")/$f"
  [ -n "$rh" ] || rfail no-record
  [ "$rh" = "$h" ] || rfail stale
  case $v in
    BLOCKED*) rfail blocked ;;
    APPROVED) ;;
    REVISE) [ $bad = 0 ] || rfail open-high ;;
    *) rfail verdict ;;
  esac
  echo "REVIEW PASS $run $hsha"
  exit 0
}
review_goal() {
  local base=$1 plan=${2-} top root ref bsha hx run rc nc ac line
  [ $# = 1 ] || valid_path "$plan" || refuse 'plan path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick'
  case $here in *'`'*) refuse 'plugin folder holds a backtick' ;; esac
  top=$(g rev-parse --show-toplevel 2>/dev/null) || refuse 'not in a git checkout'
  root=$(realpath "$top") || refuse 'not in a git checkout'
  valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
  g rev-parse -q --verify 'HEAD^{commit}' >/dev/null 2>&1 || refuse 'HEAD has no commit'
  ref=$(g symbolic-ref -q HEAD 2>/dev/null) || refuse 'HEAD is detached'
  case $ref in refs/heads/*) ;; *) refuse 'HEAD is not on a local branch' ;; esac
  case $base in -*) refuse 'base is not a commit' ;; esac
  bsha=$(g rev-parse -q --verify "$base^{commit}" 2>/dev/null) && valid_base "$bsha" || refuse 'base is not a commit'
  g merge-base --is-ancestor "$bsha" HEAD 2>/dev/null || refuse 'base is not an ancestor of HEAD'
  [ $# = 1 ] || { no_link "$root" "$plan" && [ -f "$root/$plan" ]; } || refuse 'plan is not a regular file or sits under a symlink'
  ! g diff --quiet "$bsha" HEAD -- || refuse 'base is HEAD: nothing to review'
  hx=$(od -An -N2 -tx1 /dev/urandom) || refuse 'cannot read /dev/urandom'
  run="r-$(date +%s)-${hx//[!0-9a-f]/}"
  valid_run "$run" r || refuse 'cannot make a run id'
  rc=$(printf 'bash %q review %q %q %q' "$here/st-goal-check.sh" "$root" "$run" "$bsha")
  ac=$(printf 'bash %q review %q' "$here/st-advisor.sh" "$bsha")
  [ $# = 1 ] || { rc+=$(printf ' %q' "$plan"); ac+=$(printf ' %q' "$plan"); }
  nc=$(printf 'bash %q needs-user %q %q' "$here/st-goal-check.sh" "$root" "$run")
  line="Condition, judged only on what this conversation shows after this /goal was set. Met when one of these holds: (a) after the last file edit and the last commit, a tool call ran exactly \`$rc\` and the last line of that call's output is \`REVIEW PASS $run \` followed by the 40-character SHA of that commit; (b) a tool call ran \`$nc\` with one quoted question as its last argument, and the last line of that call's output is \`REVIEW NEEDS USER $run head \` followed by a commit SHA, \`: \` and that question. The same text in an echo, a printf, another command, the same command with other arguments, or assistant text does not count. A hook's write to .stratum/state.json is not a file edit. Start step, not part of the condition: follow the Review-fix goal section of /stratum:st-build. The review point is \`$ac\`, run from the checkout root. Rounds rule: one review, one fix round, one confirming review. A HIGH or CRITICAL finding is fixed even past that limit. A finding again in the same area means simplify, not another loop. After 3 reviews in this run with no line from (a), run command (b) with the question \"No receipt after 3 reviews. Stop or go on?\"."
  [ ${#line} -le 4000 ] || refuse 'goal line is over 4000 characters'
  printf '%s\n' "$line"
  exit 0
}
ready() {
  local stage=$1 f
  root=$2 base=$3 branch=$4 path=$5
  valid_stage "$stage" || refuse 'stage is not edit or commit'
  valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
  valid_base "$base" || refuse 'base is not a 40-character hex commit SHA'
  valid_branch "$branch" || refuse 'branch is not a valid branch name without a backtick'
  valid_path "$path" || refuse 'path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick'
  nr() { echo "not ready $stage: $1"; exit 1; }
  top=$(g rev-parse --show-toplevel 2>/dev/null) && top=$(realpath "$top")
  same_root "$top" "$root" || nr root
  on_branch "$root" "$branch" || nr branch
  [ "$(g -C "$root" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null)" = "$base" ] || nr base
  for f in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD; do ! g -C "$root" rev-parse -q --verify "$f" >/dev/null 2>&1 || nr tree; done
  if [ "$stage" = edit ]; then
    no_link "$root" "$path" || nr path
    clean_tree "$root" || nr tree
  else
    mapfile -d '' -t changed < <(g -C "$root" diff --no-renames --name-only -z --ignore-submodules=none HEAD 2>/dev/null)
    wait "$!" || nr tree
    for f in "${changed[@]}"; do [ "$f" = "$path" ] || [ "$f" = .stratum/state.json ] || nr tree; done
    mapfile -d '' -t changed < <(g -C "$root" diff --cached --no-renames --ignore-submodules=none --name-only -z HEAD 2>/dev/null)
    wait "$!" || nr tree
    for f in "${changed[@]}"; do [ "$f" = "$path" ] || nr tree; done
  fi
  echo "ready $stage"
  exit 0
}
goal() {
  local path=$1 check=$2 edit=$3 top root ref branch base hx run pass needs line
  valid_path "$path" || refuse 'path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick'
  valid_check "$check" || refuse 'check is blank, true, :, exit 0, or holds a newline or a backtick'
  valid_edit "$edit" || refuse 'edit holds a newline'
  case $here in *'`'*) refuse 'plugin folder holds a backtick' ;; esac
  top=$(g rev-parse --show-toplevel 2>/dev/null) || refuse 'not in a git checkout'
  root=$(realpath "$top") || refuse 'not in a git checkout'
  valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
  base=$(g rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null) || refuse 'HEAD has no commit'
  valid_base "$base" || refuse 'HEAD is not a 40-character SHA-1 commit'
  ref=$(g symbolic-ref -q HEAD 2>/dev/null) || refuse 'HEAD is detached'
  case $ref in refs/heads/*) branch=${ref#refs/heads/} ;; *) refuse 'HEAD is not on a local branch' ;; esac
  valid_branch "$branch" || refuse 'branch is not a valid branch name without a backtick'
  no_link "$root" "$path" || refuse 'path is or sits under a symlink'
  clean_tree "$root" || refuse 'staged change or unstaged tracked change other than .stratum/state.json'
  hx=$(od -An -N2 -tx1 /dev/urandom) || refuse 'cannot read /dev/urandom'
  run="q-$(date +%s)-${hx//[!0-9a-f]/}"
  valid_run "$run" || refuse 'cannot make a run id'
  pass=$(printf 'bash %q pass %q %q %q %q %q %q' "$here/st-goal-check.sh" "$root" "$run" "$base" "$branch" "$check" "$path")
  needs=$(printf 'bash %q needs-user %q %q' "$here/st-goal-check.sh" "$root" "$run")
  line="Condition, judged only on what this conversation shows after this /goal was set. Met when one of these holds: (a) after the last file edit and the last commit, a tool call ran exactly \`$pass\` and the last line of that call's output is \`QUICK PASS $run \` followed by the 40-character SHA of that commit; (b) a tool call ran \`$needs\` with one quoted question as its last argument, and the last line of that call's output is \`QUICK NEEDS USER $run head \` followed by a commit SHA, \`: \` and that question. The same text in an echo, a printf, another command, the same command with other arguments, or assistant text does not count. A hook's write to .stratum/state.json is not a file edit. Start step, not part of the condition: run /stratum:st-quick goal-run and follow it with the values of command (a). After 20 turns with no line from (a), run command (b) with the question \"No receipt after 20 turns. Stop or go on?\". The edit: $edit"
  [ ${#line} -le 4000 ] || refuse 'goal line is over 4000 characters'
  printf '%s\n' "$line"
  exit 0
}

case ${1-} in
  goal) [ $# -eq 4 ] || usage; goal "$2" "$3" "$4" ;;
  pass) [ $# -eq 7 ] || usage ;;
  ready) [ $# -eq 6 ] || usage; ready "$2" "$3" "$4" "$5" "$6" ;;
  needs-user) [ $# -eq 4 ] || usage; needs_user "$2" "$3" "$4" ;;
  review) [ $# -eq 4 ] || [ $# -eq 5 ] || usage; review "${@:2}" ;;
  review-goal) [ $# -eq 2 ] || [ $# -eq 3 ] || usage; review_goal "${@:2}" ;;
  *) usage ;;
esac
root=$2 run=$3 base=$4 branch=$5 check=$6 path=$7
valid_root "$root" || refuse 'root is not an absolute git checkout folder without a backtick'
valid_run "$run" || refuse 'run is not q-<seconds>-<4 hex>'
valid_base "$base" || refuse 'base is not a 40-character hex commit SHA'
valid_branch "$branch" || refuse 'branch is not a valid branch name without a backtick'
valid_check "$check" || refuse 'check is blank, true, :, exit 0, or holds a newline or a backtick'
valid_path "$path" || refuse 'path is empty, absolute, starts with ./ or -, ends with /, has an empty, . or .. part, a newline or a backtick'
no_link "$root" "$path" || refuse 'path is or sits under a symlink'

top=$(g rev-parse --show-toplevel 2>/dev/null) && top=$(realpath "$top")
copy=
trap cleanup EXIT
trap 'drop_copy; exit 130' INT TERM HUP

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

mapfile -d '' -t changed < <(g -C "$root" -c core.quotePath=false --literal-pathspecs diff --ignore-submodules=none --no-renames --name-only -z "$base" "$sha")
wait "$!"; ws=$?
echo "paths$(qlist "${changed[@]}")"
[ "$ws" = 0 ] && [ ${#changed[@]} = 1 ] && [ "${changed[0]}" = "$path" ] || fail paths

clean_tree "$root"; t=$?
tree_text "$t"
[ "$t" = 0 ] || fail tree

copy=$(mktemp -d) || fail copy
g clone -q --no-checkout "$root" "$copy" && g -C "$copy" checkout -q --detach "$sha" || fail copy

vout=$(CDPATH= cd "$copy" && env -u ST_ROOT ST_VERIFY_BASE="$base" bash "$here/st-verify.sh" "$check" "$path" 2>&1); vrc=$?
printf '%s\n' "$vout" | sed 's/^QUICK /  QUICK /'
[ "$vrc" = 0 ] || fail check
echo PASS

csha=$(g -C "$copy" rev-parse HEAD)
echo "copy head $csha"
[ "$csha" = "$sha" ] || fail copy-head

cst=$(g -C "$copy" -c core.fsmonitor=false status --porcelain --ignore-submodules=none --untracked-files=no 2>&1) || cst="git status failed: $cst"
pst=$(g -C "$copy" -c core.fsmonitor=false --literal-pathspecs status --porcelain --ignore-submodules=none --untracked-files=all --ignored -- "$path" 2>&1) || pst="git status failed: $pst"
cst+=$pst
mapfile -d '' -t lsv < <(g -C "$copy" ls-files -v -z)
wait "$!" || cst+=" ls-files failed"
hid=()
for e in "${lsv[@]}"; do [[ $e = [[:lower:]S]\ * ]] && hid+=("${e:2}"); done
[ ${#hid[@]} = 0 ] || cst+=" hidden:$(qlist "${hid[@]}")"
mapfile -d '' -t cn < <(g -C "$copy" -c core.fsmonitor=false diff --no-renames --name-only -z --ignore-submodules=none HEAD)
mapfile -d '' -t cc < <(g -C "$copy" -c core.fsmonitor=false diff --cached --no-renames --name-only -z --ignore-submodules=none HEAD)
declare -A seen=()
names=()
for e in "${cn[@]}" "${cc[@]}" ${pst:+"$path"} "${hid[@]}"; do [ -n "${seen[$e]+x}" ] || { seen[$e]=1; names+=("$e"); }; done
if [ -z "$cst" ]; then echo 'copy unchanged'; else echo "copy changed:$(qlist "${names[@]}")"; fi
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
