#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
tmp=$(mktemp -d)
trap 'chmod -R u+w "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/xdg" GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
unset HERDR_ENV HERDR_WORKSPACE_ID
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
[ $# -gt 0 ] || set -- script parity skill init readme
out= rc= w= r= before= h0= homefail=0 nl=$'gpt-5\n'
forms='forms: advisor | advisor default | advisor [mode auto|codex|both|off] [model <name>|model default] [effort <level>|effort default]'
tab='An open Codex tab keeps its old values until you close it.'
commit='Commit .stratum/advisor.json to share it.'

sha() { [ -e "$1" ] || { echo missing; return; }; { sha256sum "$1" 2>/dev/null || shasum -a 256 "$1"; } | cut -d' ' -f1; }
file_is() { printf '%s\n' "$2" | cmp -s - "$1"; }
put() { printf '%s' "$2" > "$1"; }
fresh() { repo=$(mktemp -d "$tmp/r.XXXXXX") && cd "$repo" && git init -q && git commit -q --allow-empty -m init && mkdir .stratum && printf '{"risk": "none"}\n' > .stratum/state.json && sf=$repo/.stratum/advisor.json; }
run() { out=$(bash "$root/scripts/st-advisor-config.sh" "$@" 2>&1); rc=$?; [ -z "$(ls -A "$HOME")" ] || homefail=1; }

ask_row() {
  n=$1; w=$2; shift 2
  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run "$@"
  t="ask: which key is \"$w\" for: model, effort or mode? Nothing changed."
  check "$n asks, forms line, bytes same" '[ $rc = 3 ] && grep -qF -- "$t" <<<"$out" && grep -qxF -- "$forms" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'
}

form_row() {
  n=$1; shift
  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run "$@"
  check "$n refused with forms line, bytes same" '[ $rc = 1 ] && grep -qxF -- "$forms" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'
}

mkpr() {
  pr=$(mktemp -d "$tmp/p.XXXXXX")
  git -C "$pr" init -q && git -C "$pr" commit -q --allow-empty -m init && mkdir "$pr/.stratum" "$pr/feat" && printf '{"risk": "none"}\n' > "$pr/.stratum/state.json" && touch "$pr/feat/spec.md"
  f=$pr/.stratum/advisor.json
}
writer() {
  if [ "$1" = 0 ] && [ -e "$3" ]; then echo accept
  elif [ "$1" = 1 ] && [ "$(sha "$3")" = "$2" ]; then echo refuse
  else echo error; fi
}
reader() {
  out=$(cd "$1" && bash "$root/scripts/st-advisor.sh" decisions "$1/feat" "$1/feat/spec.md" 2>&1); rc=$?
  if [ $rc = 0 ] && ! grep -qF BLOCKED <<<"$out"; then echo open
  elif grep -qF 'BLOCKED: bad advisor.json' <<<"$out"; then echo blocked
  else echo error; fi
}
agree() { case "$1/$2" in accept/open | refuse/blocked) echo same ;; *) echo mismatch ;; esac; }
prow() {
  n=$1; k=$2; shift 2
  mkpr; h=$(sha "$f")
  (cd "$pr" && bash "$root/scripts/st-advisor-config.sh" "$@" >/dev/null 2>&1); rc=$?
  w=$(writer "$rc" "$h" "$f")
  if [ $k = bad ]; then
    python3 -I -c 'import json, sys; print(json.dumps(dict(zip(sys.argv[1::2], sys.argv[2::2]))))' "$@" > "$f"
    want_w=refuse; want_r=blocked; r=$(reader "$pr")
  else
    want_w=accept; want_r=open; r=none; [ "$w" = accept ] && r=$(reader "$pr")
  fi
  check "parity $n writer=$w reader=$r" '[ "$w" = "$want_w" ] && [ "$r" = "$want_r" ] && [ "$(agree "$w" "$r")" = same ]'
}
pfile() {
  n=$1; mkpr; printf '%s' "$2" > "$f"; h=$(sha "$f")
  (cd "$pr" && bash "$root/scripts/st-advisor-config.sh" effort low >/dev/null 2>&1); rc=$?
  w=$(writer "$rc" "$h" "$f"); r=$(reader "$pr")
  check "parity $n writer=$w reader=$r" '[ "$w" = refuse ] && [ "$r" = blocked ] && [ "$(agree "$w" "$r")" = same ]'
}

g_script() {
  fresh; put "$sf" '{"mode": "codex"}'; run model gpt-5 effort high
  want='{"mode": "codex", "model": "gpt-5", "effort": "high"}'; t='mode codex, Codex model gpt-5, Codex effort high'
  check "US1-1 model and effort written, reply shown" '[ $rc = 0 ] && file_is "$sf" "$want" && grep -qF -- "$t" <<<"$out"'

  fresh; put "$sf" '{"mode": "codex", "model": "gpt-5", "effort": "high"}'; run effort low
  want='{"mode": "codex", "model": "gpt-5", "effort": "low"}'
  check "US1-2 effort low changes only effort" '[ $rc = 0 ] && file_is "$sf" "$want"'

  fresh; put "$sf" '{"mode": "codex", "model": "gpt-5", "effort": "high"}'; run model default
  want='{"mode": "codex", "effort": "high"}'
  check "US1-3 model default removes only model" '[ $rc = 0 ] && file_is "$sf" "$want"'

  fresh; put "$sf" '{"mode": "codex", "model": "gpt-5", "effort": "high"}'; run default
  want='{"mode": "codex"}'
  check "US1-4 default removes model and effort, keeps mode" '[ $rc = 0 ] && file_is "$sf" "$want"'

  for w in "effort low" "model default" "default" "mode both"; do
    fresh; put "$sf" '{"mode": "codex", "model": "gpt-5", "effort": "high"}'; run $w
    check "US1-5 [$w] tab note and commit note" '[ $rc = 0 ] && grep -qF -- "$tab" <<<"$out" && grep -qF -- "$commit" <<<"$out"'
  done

  if [ "$(id -u)" = 0 ]; then
    echo "skip R-write: root writes into a 555 folder"
  else
    fresh; put "$sf" '{"mode": "codex"}'; chmod 555 .stratum; before=$(sha "$sf")
    run effort low; chmod 755 .stratum
    t='refused: cannot write'
    check "R-write refused once, bytes same" '[ $rc = 1 ] && [ "$(grep -cF -- "$t" <<<"$out")" = 1 ] && [ "$(sha "$sf")" = "$before" ]'
  fi

  fresh; h0=$(git rev-parse HEAD); s0=$(git status --porcelain --untracked-files=all)
  run mode off effort high
  s1=$(git status --porcelain --untracked-files=all)
  check "US1-6 same HEAD" '[ "$(git rev-parse HEAD)" = "$h0" ]'
  check "US1-6 status differs only by the advisor.json line" '[ $rc = 0 ] && [ "$(grep -vxF -- "?? .stratum/advisor.json" <<<"$s1")" = "$s0" ] && grep -qxF -- "?? .stratum/advisor.json" <<<"$s1"'

  fresh; put "$sf" '{"mode": "codex", "model": "gpt-5"}'; run effort high
  want='{"mode": "codex", "model": "gpt-5", "effort": "high"}'
  check "FR-007 mode and model kept, effort added last" '[ $rc = 0 ] && file_is "$sf" "$want"'

  for w in "model -x" "mode codex model -x effort high"; do
    fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run $w
    t='refused: model "-x" does not match'
    check "US2-1 [$w] refused once, bytes same" '[ $rc = 1 ] && [ "$(grep -cF -- "$t" <<<"$out")" = 1 ] && [ "$(sha "$sf")" = "$before" ]'
  done

  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run effort High
  t='refused: effort "High" does not match'
  check "US2-2 effort High refused, bytes same" '[ $rc = 1 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  for w in "mode Auto" "mode on"; do
    fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run $w
    t='is not auto, codex, both or off'
    check "US2-3 [$w] refused, bytes same" '[ $rc = 1 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'
  done

  bad=('not json' '[]' '{"mode": "codex", "x": "y"}' '{"mode": 1}' '{"effort": "High"}')
  why=('not valid JSON' 'not a JSON object' 'unknown key "x"' '"mode" is not a string' 'effort "High" does not match [a-z]{1,16}')
  for i in 0 1 2 3 4; do
    fresh; put "$sf" "${bad[i]}"; before=$(sha "$sf"); run effort low
    t="fails the advisor rules: ${why[i]}. Nothing changed."
    check "US2-4 [${bad[i]}] refused, bytes same" '[ $rc = 1 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'
  done

  ask_row "US2-5 gpt-5" gpt-5 gpt-5
  ask_row "US2-5 gpt-5 effort high" gpt-5 gpt-5 effort high
  ask_row "US2-5 codex high" codex codex high
  ask_row "edge temperature 1" temperature temperature 1
  ask_row "edge modle gpt-5" modle modle gpt-5

  form_row "edge model a model b" model a model b
  form_row "edge model default model x" model default model x
  form_row "edge default model x" default model x
  form_row "edge mode default" mode default
  form_row "edge model alone" model

  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run mode off model "$nl"
  t='refused: model "gpt-5\n" does not match'
  check "FR-005 newline model refused on one line, bytes same" '[ $rc = 1 ] && [ "$(grep -c "" <<<"$out")" = 1 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  fresh; put "$sf" '{"mode": "codex", "effort": "high"}'; before=$(sha "$sf"); run effort high
  t='Nothing changed.'
  check "no change: Nothing changed, no write" '[ $rc = 0 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf")
  git worktree add -q --detach "$tmp/wt-a" && mkdir "$tmp/wt-a/.stratum" && put "$tmp/wt-a/.stratum/advisor.json" '{"mode": "off"}'
  cd "$tmp/wt-a" || exit 1; run effort low
  want='{"mode": "off", "effort": "low"}'
  check "FR-008 own file changes, main file stays, commit note" '[ $rc = 0 ] && file_is "$tmp/wt-a/.stratum/advisor.json" "$want" && [ "$(sha "$sf")" = "$before" ] && grep -qF -- "$commit" <<<"$out"'

  fresh; put "$sf" '{"mode": "codex"}'; main=$(pwd -P)
  git worktree add -q --detach "$tmp/wt-b"; cd "$tmp/wt-b" || exit 1; run effort low
  want='{"mode": "codex", "effort": "low"}'
  t="Commit $main/.stratum/advisor.json in the main checkout to share it."
  check "FR-008 no own file: main file changes, main commit note" '[ $rc = 0 ] && file_is "$sf" "$want" && grep -qF -- "$t" <<<"$out" && [ ! -e "$tmp/wt-b/.stratum/advisor.json" ]'

  fresh; main=$(pwd -P)
  git worktree add -q --detach "$tmp/wt-c"; cd "$tmp/wt-c" || exit 1; run mode off model gpt-5
  want='{"mode": "off", "model": "gpt-5"}'
  t="Commit $main/.stratum/advisor.json in the main checkout to share it."
  check "FR-008 no file in either: main file made, main commit note" '[ $rc = 0 ] && file_is "$sf" "$want" && grep -qF -- "$t" <<<"$out" && [ ! -e "$tmp/wt-c/.stratum/advisor.json" ]'

  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf"); run
  t="Codex model default (Codex's own), Codex effort default (Codex's own)"
  check "US3-1 codex, no words: defaults shown, bytes same" '[ $rc = 0 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  fresh; put "$sf" '{}'; before=$(sha "$sf"); run
  t='mode auto (no mode key)'
  check "US3-1 {}, no words: mode auto shown, bytes same" '[ $rc = 0 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  fresh; run
  t='advisor: mode not set, so the advisor is off.'
  check "US3-2 no file, no words: off, no file made" '[ $rc = 0 ] && grep -qF -- "$t" <<<"$out" && [ ! -e "$sf" ]'

  fresh; put "$sf" 'not json'; before=$(sha "$sf"); run
  t='fails the advisor rules: not valid JSON. Nothing changed.'
  check "US3-2 bad file, no words: refused, bytes same" '[ $rc = 1 ] && grep -qF -- "$t" <<<"$out" && [ "$(sha "$sf")" = "$before" ]'

  fresh; run effort high
  t='ask: no advisor.json yet.'
  check "US4-1 no file, effort: asks the mode, no file made" '[ $rc = 3 ] && grep -qF -- "$t" <<<"$out" && [ ! -e "$sf" ]'
  run mode off effort high
  want='{"mode": "off", "effort": "high"}'
  check "US4-1 then mode off effort high writes the file" '[ $rc = 0 ] && file_is "$sf" "$want"'

  fresh; run mode off model gpt-5
  want='{"mode": "off", "model": "gpt-5"}'
  check "US4-2 no file, mode off model: both keys, no ask" '[ $rc = 0 ] && file_is "$sf" "$want" && ! grep -qF -- "ask:" <<<"$out"'

  fresh; run default
  t='Nothing changed.'
  check "edge no file, default: nothing changed, no file made" '[ $rc = 0 ] && grep -qF -- "$t" <<<"$out" && [ ! -e "$sf" ]'

  fresh; run effort High
  t='refused: effort "High" does not match'
  check "edge no file, effort High: value refusal before the ask" '[ $rc = 1 ] && grep -qF -- "$t" <<<"$out" && ! grep -qF -- "ask:" <<<"$out" && [ ! -e "$sf" ]'

  fresh; rm -r .stratum; run mode off effort high
  want='{"mode": "off", "effort": "high"}'
  check "edge no .stratum folder, mode off effort high writes the file" '[ $rc = 0 ] && file_is "$sf" "$want"'

  fresh; put "$sf" '{"mode": "codex"}'; mkdir sub; cd sub || exit 1; run effort low
  want='{"mode": "codex", "effort": "low"}'
  check "F2 subfolder run writes the root file, this-checkout commit note" '[ $rc = 0 ] && file_is "$sf" "$want" && [ ! -e .stratum ] && grep -qxF -- "$commit" <<<"$out"'

  fresh; put "$sf" '{"mode": "codex"}'; before=$(sha "$sf")
  git worktree add -q --detach "$tmp/wt-d" && mkdir "$tmp/wt-d/.stratum" "$tmp/wt-d/sub" && put "$tmp/wt-d/.stratum/advisor.json" '{"mode": "off"}'
  cd "$tmp/wt-d/sub" || exit 1; run effort low
  want='{"mode": "off", "effort": "low"}'
  check "F2 worktree subfolder run changes the worktree file, main file stays" '[ $rc = 0 ] && file_is "$tmp/wt-d/.stratum/advisor.json" "$want" && [ "$(sha "$sf")" = "$before" ] && grep -qxF -- "$commit" <<<"$out"'

  fresh; put "$repo/real.json" '{"mode": "codex"}'; ln -s ../real.json "$sf"; run effort low
  want='{"mode": "codex", "effort": "low"}'
  check "F3 symlinked advisor.json stays a link, its target gets the values" '[ $rc = 0 ] && [ -L "$sf" ] && file_is "$repo/real.json" "$want"'

  check "FR-013 HOME stays empty after every script row" '[ "$homefail" = 0 ]'
}

g_parity() {
  for v in gpt-5 o3 a a_b gpt-6.2-astra org/model:tag-1 "$(printf 'a%.0s' {1..64})"; do prow "good model $v" good mode off model "$v"; done
  for v in low xhigh max "$(printf 'a%.0s' {1..16})"; do prow "good effort $v" good mode off effort "$v"; done
  for v in auto codex both off; do prow "good mode $v" good mode "$v"; done
  for v in -x .a _a "a b" "$(printf 'a%.0s' {1..65})" "" "$nl"; do prow "bad model $(printf '%q' "$v")" bad mode off model "$v"; done
  for v in High hi1 x-high "$(printf 'a%.0s' {1..17})" ""; do prow "bad effort $(printf '%q' "$v")" bad mode off effort "$v"; done
  for v in Auto on ""; do prow "bad mode $(printf '%q' "$v")" bad mode "$v"; done
  pfile 'bad file not json' 'not json'
  pfile 'bad file []' '[]'
  pfile 'bad file unknown key x' '{"mode": "codex", "x": "y"}'
  pfile 'bad file mode 1' '{"mode": 1}'
  pfile 'bad file effort High' '{"effort": "High"}'
  check "parity negative control: writer accepts and reader blocks is a mismatch" '[ "$(agree accept blocked)" = mismatch ]'
  check "parity negative control: writer refuses and reader opens is a mismatch" '[ "$(agree refuse open)" = mismatch ]'
}

g_skill() {
  f=$root/skills/st-model/SKILL.md
  d=$(grep -m1 '^description:' "$f")
  t="advisor's mode, model and effort"
  e='st-test on high effort'
  log "$f" "$t"; log "$f" ".stratum/models.json"; log "$f" "$e"
  check "K1 description adds the advisor sentence, keeps models.json and the examples" 'grep -qF -- "$t" <<<"$d" && grep -qF -- ".stratum/models.json" <<<"$d" && grep -qF -- "$e" <<<"$d"'

  t1='`advisor` is not an agent.'
  t2='follow only the section Target'
  log "$f" "$t1"; log "$f" "$t2"
  l1=$(grep -nF -- "$t1" "$f" | head -1 | cut -d: -f1)
  u=$(grep -n '^1\. Unknown agent' "$f" | head -1 | cut -d: -f1)
  check "K2 route line before step 1" 'grep -F -- "$t1" "$f" | grep -qF -- "$t2" && [ -n "$l1" ] && [ -n "$u" ] && [ "$l1" -lt "$u" ]'

  h=$(grep -nF -- '## Target `advisor`' "$f" | head -1 | cut -d: -f1)
  s6=$(grep -n '^6\. ' "$f" | head -1 | cut -d: -f1)
  check "K3 heading after step 6" '[ -n "$h" ] && [ -n "$s6" ] && [ "$h" -gt "$s6" ]'
  t3='run `bash <plugin root>/scripts/st-advisor-config.sh <words>`'
  check "K3 run line" 'has "$f" "$t3"'
  t4='Never guess the key'
  check "K3 no clear key word rule" 'has "$f" "$t4"'
  t5='never change its case'
  t5q='own single-quoted argument.'
  check "K3 case and quoting rule" 'has "$f" "$t5" && has "$f" "$t5q"'
  t6='Exit 0 or 1: show'
  check "K3 exit 0 or 1 rule" 'has "$f" "$t6"'
  t7='ask the advisor mode question'
  check "K3 ask the mode question rule" 'has "$f" "$t7"'
  t8='Never commit.'
  check "K3 never commit rule" 'has "$f" "$t8"'
  t9='remove `model` and `effort`, keep'
  check "K3 default table row" 'has "$f" "$t9"'
  check "K2 route skips steps 1 to 6" 'has "$f" "not steps 1 to 6."'
  check "K3 no key word pass rule" 'has "$f" "value with no clear" && has "$f" "it is, with no"'
  check "K3 each value as written rule" 'has "$f" "each value as the user" && has "$f" "Give each word as"'
  check "K3 no question of its own rule" 'has "$f" "Ask no question of your"'
  check "K3 mode answer rerun rule" 'has "$f" "step 2 again with \`mode" && has "$f" "No answer: write nothing."'
  check "K3 Claude advisor unchanged rule" 'has "$f" "does not change the Claude"'
  t10='## Target `why`'
  check "K4 why target heading" 'has "$f" "$t10"'
  t11="st-decisions.py' setting"
  check "K4 why setting command" 'has "$f" "$t11"'
  t12="setting days '5'"
  check "K4 why value in its own quotes" 'has "$f" "$t12"'
  t13='follow only Target `why`'
  check "K4 why route" 'has "$f" "$t13"'

  check "FR-015 st-status has no advisor word" '[ -f "$root/skills/st-status/SKILL.md" ] && ! grep -qiw advisor "$root/skills/st-status/SKILL.md"'
}

g_init() {
  f=$root/skills/st-init/SKILL.md
  s=$(awk '/^11\. /{on=1} /^12\. /{on=0} on' "$f")
  t='later: run `/stratum:st-model advisor`,'
  t2='`/stratum:st-model advisor model <name> effort <level>`'
  log "$f" "$t"
  log "$f" "$t2" item
  check "D1 step 11 names the command and has no edit the file" '[ -n "$s" ] && grep -qF -- "$t" <<<"$s" && grep -F -- "$t" <<<"$s" | grep -qF -- "$t2" && ! grep -qF -- "edit the file" <<<"$s"'
}

g_readme() {
  f=$root/README.md
  d2='| `st-model <agent> <value>...`, `st-model advisor [<key> <value>]...`, `st-model reviews <n>`, `st-model why [<word> [<n>]]` | Set an agent'\''s model or effort for this project. Plain words work too: "make st-close use opus". With `advisor`: show or set the Codex advisor'\''s mode, model and effort in `.stratum/advisor.json`. With `reviews`: show or set how many reviews one PR may get before `st-pr` asks, in `.stratum/review-limit`. With `why`: show or set when Stratum stops asking why you went against a recommendation, for you in all repos. |'
  d3='  Run `/stratum:st-model advisor` to see the mode, the model and the effort, and `/stratum:st-model advisor mode <mode>`, `model <name>`, `effort <level>` or `default` to set them. It checks each value with the rules of `scripts/st-advisor.sh` and never writes a file that a point would block. It does not commit: commit `.stratum/advisor.json` to share it.'
  n=$(grep -nF -- 'Optional `model` and `effort` keys in the same file' "$f" | head -1 | cut -d: -f1)
  a=$(grep -nxF -- 'bash tests/test_advisor.sh' "$f" | head -1 | cut -d: -f1)
  check "D2 st-model row" 'grep -qxF -- "$d2" "$root/docs/commands.md"'
  check "D3 advisor bullet line after the optional keys line" '[ -n "$n" ] && sed -n "$((n+1))p" "$f" | grep -qxF -- "$d3"'
  check "D4 Tests line after test_advisor.sh" '[ -n "$a" ] && sed -n "$((a+1))p" "$f" | grep -qxF -- "bash tests/test_advisor_config.sh"'
}

for g in "$@"; do
  case $g in
    script|parity|skill|init|readme) "g_$g" ;;
    *) echo "FAIL unknown group $g"; fail=1 ;;
  esac
done
exit $fail
