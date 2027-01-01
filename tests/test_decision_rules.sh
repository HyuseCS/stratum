#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[ $# -gt 0 ] || set -- texts floor

pins() {
  local id=$1 f=$root/$2 p ok=1
  shift 2
  for p in "$@"; do has "$f" "$p" || ok=0; done
  check "$id ${f#"$root"/}" '[ $ok = 1 ]'
}

g_texts() {
  local r=skills/st/record.md
  pins DT1 $r 'One record for each question' 'had no recommended option' 'said "you decide"' 'the user asks something back' 'changes nothing in the project'
  pins DT2 $r "python3 '<plugin root>/scripts/st-decisions.py' add" 'nothing joined to it' 'an apostrophe as'
  pins DT3 $r 'also with a small addition' 'takes out or replaces' 'no sign of another sender' 'through another session, an agent' 'you cannot tell' 'Answer of an agent, not'
  pins DT4 $r 'say nothing about the record'
  pins DT5 $r 'no other record of this' 'Why not <the recommended option>?' 'It is the last line' 'directly above the next work' 'Go on with the work' 'do not ask for it' 'how the reply ends: leave' 'although the script said'
  pins DT6 $r 'first, before a new record' 'the value of a secret' 'answer already says why' 'Never make up a reason' 'A "no" alone is no' 'goes to the id of' 'Words about the earlier choice' 'last records of this repo'
  pins DT7 $r 'also not in other words' 'requirement, in neutral words' 'send only the choice'
  pins DT8 $r 'starts with `fault:`' 'run it one more time' 'lifts a stop, a gate'
  pins DT9 skills/st-grill/SKILL.md 'Recommended: <recommended option>. Rejected:' 'One exception: the "why" line' 'never into this file'
  pins DT10 skills/st-design/SKILL.md 'is no such file'
  pins DT11 skills/st-handoff/SKILL.md 'reason from a private record'
  pins DT12 skills/st-define/SKILL.md 'quote holds only the choice' '<recommended option>. Rejected: <other>.`, with' '<recommended option>. Rejected: <other>.`, and'
  pins DT13 skills/st-worker/SKILL.md "user's choice in the task" 'never the reason (`skills/st/record.md`)' 'goes to the monitor as' 'and the record command of'
  pins DT14 skills/st-init/SKILL.md 'follow `<plugin root>/skills/st/record.md`' 'only in a session that'
}

floor_line() { grep -o 'Floor stops, always: .*' "$1"; }
floor_same() {
  local a b
  a=$(floor_line "$1") b=$(floor_line "$2")
  [ -n "$a" ] && [[ $a != *$'\n'* ]] && [ "$a" = "$b" ]
}
floor_words() {
  local a w
  a=$(floor_line "$1")
  for w in release access secrets money 'also not `risk-high`' 'No record, no rule and no question lifts'; do
    grep -qF -- "$w" <<<"$a" || return 1
  done
}
floor_ok() { floor_same "$1" "$2" && floor_words "$1"; }

floor_control() {
  local w where s=$tmp/skill r=$tmp/readme
  floor_line "$root/skills/st/SKILL.md" >"$s"
  floor_line "$root/README.md" >"$r"
  floor_ok "$s" "$r" || return 1
  for w in release access secrets money; do
    for where in skill readme both; do
      floor_line "$root/skills/st/SKILL.md" >"$s"
      floor_line "$root/README.md" >"$r"
      [ $where = readme ] || sed -i.bak "s/$w//g" "$s"
      [ $where = skill ] || sed -i.bak "s/$w//g" "$r"
      ! floor_ok "$s" "$r" || return 1
    done
  done
}

g_floor() {
  check "FS1 one equal floor stop line in the skill and README" 'floor_same "$root/skills/st/SKILL.md" "$root/README.md"'
  check "FS2 the floor stop line has the new words" 'floor_words "$root/skills/st/SKILL.md"'
  check "FS3 control: a missing word turns FS1 or FS2 red" floor_control
}

for g in "$@"; do
  case $g in
    texts|floor) "g_$g" ;;
    *) echo "FAIL unknown group $g"; fail=1 ;;
  esac
done
exit $fail
