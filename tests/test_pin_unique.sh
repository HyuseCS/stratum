#!/usr/bin/env bash
set -u
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0
files="test_advisor_config.sh test_advisor_rules.sh test_decision_rules.sh test_design_lane.sh test_inspect.sh test_lane_steps.sh test_lock_rules.sh test_model_files.sh test_on_demand.sh test_plan_rules.sh test_pr_loop_rules.sh test_pr_skill.sh test_research.sh test_risk_rules.sh test_screen_rules.sh test_shortcuts.sh test_state.sh test_test_scope.sh test_triage_rules.sh test_update_rules.sh test_worker_rules.sh"
re_tool='^[A-Z][A-Za-z]* tool$'
re_span='^(run )?`([^`]*)`\.?$'
re_cmd='^(git |gh |bash |xargs |sha256sum |python3 |node |command |HERDR_ENV=|d=|p=|<plugin root>/scripts/|st-[a-z-]+\.sh )'
re_sep='[.:] [A-Z]'
re_one='^`[^`]*`$'
re_list='^`[^`]+`((, (or |and )?| or | and )`[^`]+`)*\.?$'

classify() {
  local s=$1 c=$1
  local -a w
  read -ra w <<<"$s"
  nw=${#w[@]}
  kd=prose
  case $s in *" "*) ;; *) kd=token; return 0 ;; esac
  case $s in
    "name: "* | "tools: "* | "model: "* | "disable-model-invocation: "* | --*) kd=token; return 0 ;;
  esac
  [[ $s =~ $re_tool ]] && { kd=token; return 0; }
  [[ $s =~ $re_span ]] && c=${BASH_REMATCH[2]}
  [[ $c =~ $re_cmd && ! $c =~ $re_sep ]] && { kd=token; return 0; }
  [[ $s =~ $re_list && $nw -le 5 ]] && kd=r5
  return 0
}

check() {
  local base=$2 f t x k n key e=0
  local -A owner
  cn=0 ct=0 cp=0 cl=0 ci=0
  while IFS=$'\t' read -r f t x k; do
    case $t in skills/* | agents/* | procedures/* | templates/*) ;; *) continue ;; esac
    cn=$((cn + 1))
    classify "$x"
    if [ "$k" = item ]; then
      ci=$((ci + 1))
      grep -qF -- "$x" "$base/$t" 2>/dev/null || { echo "FAIL $f $t not on a line: $x"; e=1; }
      if [ "$kd" = prose ] && [ "$nw" -gt 5 ] && [[ ! $x =~ $re_one ]]; then echo "FAIL $f $t item over 5 words: $x"; e=1; fi
      continue
    fi
    if [ "$kd" = token ]; then
      ct=$((ct + 1))
      continue
    fi
    if [ "$kd" = r5 ]; then
      ct=$((ct + 1))
      grep -qF -- "$x" "$base/$t" 2>/dev/null || { echo "FAIL $f $t not on a line: $x"; e=1; }
      continue
    fi
    if [ "$k" = long ]; then
      cl=$((cl + 1))
    else
      cp=$((cp + 1))
      [ "$nw" -le 5 ] || { echo "FAIL $f $t over 5 words: $x"; e=1; }
    fi
    n=$(grep -cF -- "$x" "$base/$t" 2>/dev/null)
    [ "$n" = 1 ] || { echo "FAIL $f $t on $n lines: $x"; e=1; }
    key=$t$'\t'$x
    if [ -n "${owner[$key]:-}" ] && [ "${owner[$key]}" != "$f" ]; then
      echo "FAIL $f $t duplicate of ${owner[$key]}: $x"
      e=1
    fi
    owner[$key]=$f
  done <"$1"
  return $e
}

if [ $# -eq 0 ]; then set -- $files; all=1; else all=0; fi
log=$tmp/pins.log
touch "$log"
for arg in "$@"; do
  n=${arg##*/}
  case " $files " in *" $n "*) ;; *) echo "FAIL $n is not in the list"; fail=1; continue ;; esac
  ST_PIN_LOG=$log bash "$root/tests/$n" </dev/null >"$tmp/$n.out" 2>&1
  st=$?
  if [ $st -ne 0 ]; then
    echo "FAIL $n exits $st"
    cat "$tmp/$n.out"
    fail=1
  fi
  rows=$(awk -F'\t' -v f="$n" '$1 == f && $2 ~ /^(skills|agents|procedures|templates)\// { c++ } END { print c + 0 }' "$log")
  [ "$rows" -gt 0 ] || { echo "FAIL $n logs no row"; fail=1; }
done

if check "$log" "$root"; then echo "ok   pin rows"; else fail=1; fi

if [ $all -eq 1 ]; then
  if [ "$(grep -cF -- "shortest key words" "$root/agents/st-test.md")" = 1 ]; then
    echo "ok   st-test rule"
  else
    echo "FAIL agents/st-test.md shortest key words not on one line"
    fail=1
  fi
  echo "ok   census: $cn pins, $ct token, $cp prose, $cl long, $ci item"
  awk -F'\t' '$4 == "long" && $2 ~ /^(skills|agents|procedures|templates)\// { print "long " $2 " " $3 }' "$log"
fi

syn=$tmp/syn
mkdir -p "$syn/skills"
printf 'alpha beta gamma\nalpha beta gamma\none two three four five six\nother words here\n' >"$syn/skills/syn.md"
ctl() {
  local out st=0
  out=$(check "$1" "$syn") || st=$?
  if [ "$st" = "$2" ] && [[ $out == *"$3"* ]]; then echo "ok   control: $4"; else echo "FAIL control: $4"; fail=1; fi
}
printf 'test_a.sh\tskills/syn.md\talpha beta gamma\tpin\n' >"$tmp/c1.log"
ctl "$tmp/c1.log" 1 "on 2 lines" "prose row on two lines fails"
printf 'test_a.sh\tskills/syn.md\tone two three four five six\tpin\n' >"$tmp/c2.log"
ctl "$tmp/c2.log" 1 "over 5 words" "6-word prose row fails"
printf 'test_a.sh\tskills/syn.md\tother words here\tpin\ntest_b.sh\tskills/syn.md\tother words here\tpin\n' >"$tmp/c3.log"
ctl "$tmp/c3.log" 1 "duplicate of test_a.sh" "prose row logged by two files fails"
printf 'test_a.sh\tskills/syn.md\t`Phase: done`\tpin\n' >"$tmp/c4.log"
ctl "$tmp/c4.log" 1 "not on a line" "rule-5 token on 0 lines fails"
printf 'test_a.sh\tskills/syn.md\tother words here\tpin\n' >"$tmp/c5.log"
ctl "$tmp/c5.log" 0 "" "3-word prose row on one line passes"
printf 'test_a.sh\tskills/syn.md\tone two three four five six\titem\n' >"$tmp/c6.log"
ctl "$tmp/c6.log" 1 "item over 5 words" "6-word prose item fails"

exit $fail
