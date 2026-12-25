#!/usr/bin/env bash
# shellcheck disable=SC2154
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
script=$root/scripts/st-pr-loop.sh
tmp=$(mktemp -d)
declare -A pid=()
clean() {
  export -n PRT
  grep -lszxF "PRT=$tmp" /proc/[0-9]*/environ | cut -d/ -f3 | xargs -r kill -KILL 2>/dev/null
  rm -rf "$tmp"
}
trap clean EXIT
tmp=$(cd "$tmp" && pwd -P)
# shellcheck source=tests/pr-loop-fakes.bash disable=SC1091
. "$root/tests/pr-loop-fakes.bash"
fakes_init "$tmp"
export LOOP_MAX=60 SLEEP_MAX=30 MARK=$PRW/co/.git/st-pr-wait REALSLEEP
REALSLEEP=$(command -v sleep)

mv "$PRBIN/gh" "$PRBIN/gh-fake"
cat > "$PRBIN/gh" <<'FAKE'
#!/usr/bin/env bash
if [ -e "$PRW/gh/fail-one" ] && [[ "$*" =~ $(cat "$PRW/gh/fail-one") ]]; then
  echo 'HTTP 502: Bad Gateway (https://api.github.com/)' >&2
  exit 1
fi
if [ -d "$PRW/gh/then" ] && [[ "$1 $2" == 'pr checks' || "$1 $2" == 'run list' ]]; then
  "$PRBIN/gh-fake" "$@"
  rc=$?
  mv "$PRW/gh/then/"* "$PRW/gh/"
  rmdir "$PRW/gh/then"
  exit "$rc"
fi
exec "$PRBIN/gh-fake" "$@"
FAKE
chmod +x "$PRBIN/gh"
gh_fails_at() { printf '%s\n' "$1" > "$PRW/gh/fail-one"; }

hangs=0
hung() {
  case $rc in 124 | 137) hangs=$((hangs + 1)) ;; esac
  [ "$hangs" -lt 3 ] || { echo "FAIL the script hangs: the rest is not run"; exit 1; }
}
eval "fake_$(declare -f loop)"
loop() { fake_loop "$@"; hung; }

looked() {
  cp "$PRW/sleep.log" "$tmp/slept" 2>/dev/null || : > "$tmp/slept"
  looks=$(wc -l < "$tmp/slept") slept=$(sort -u "$tmp/slept" | paste -sd' ')
  rm -f "$PRW/sleep.log" "$PRW"/on-sleep/*
}
codes='' left=''
watch() {
  loop wait 7
  looked
  codes+="$rc"$'\n'
  [ ! -e "$MARK" ] || left+=" $rc:$one"
}
at() {
  [ "$looks" = "$2" ] && [ "$rc" = "$3" ] && [ "$one" = "$4" ]
  say $? "$1"
}

start_wait() {
  (cd "$CO" && exec env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$CO" PATH="$PRBIN:$PATH" timeout -k 2 "$LOOP_MAX" bash "$script" wait 7) < /dev/null > "$tmp/$1.out" 2> "$tmp/$1.err" &
  pid[$1]=$!
}
ended() {
  wait "${pid[$1]}" 2>/dev/null
  rc=$?
  unset "pid[$1]"
  out=$(cat "$tmp/$1.out") err=$(cat "$tmp/$1.err")
  read_answer
  hung
}
stay() {
  : > "$PRW/held.$1"
  for _ in {1..1000}; do [ ! -e "$PRW/go.$1" ] || break; "$REALSLEEP" 0.05; done
}
hold() { on_sleep "$1" "stay $2"; }
held() {
  for _ in {1..600}; do
    [ ! -e "$PRW/held.$1" ] || return 0
    kill -0 "${pid[$1]}" 2>/dev/null || return 1
    sleep 0.1
  done
  return 1
}
go() { : > "$PRW/go.$1"; }
silent() { kill -0 "${pid[$1]}" 2>/dev/null && [ ! -s "$tmp/$1.out" ] && [ ! -s "$tmp/$1.err" ]; }
sleeps() { wc -l < "$PRW/sleep.log" 2>/dev/null; }
marker() { cat "${1:-$MARK}" 2>/dev/null; }
is_wait() { [[ $1 =~ ^[0-9]+$ ]] && [ "$1" != "${pid[$2]}" ] && [ "$(ps -o pgid= -p "$1" | tr -d ' ')" = "${pid[$2]}" ]; }
quiet() {
  hold 11 w
  start_wait w
  held w
  check "$1: it still runs after 10 looks and printed nothing" 'silent w && [ "$(sleeps)" = 11 ]'
  pr_merged
  go w
  ended w
  looked
  at "$1: its first output is the merge" 11 4 'end merged'
}

has() { grep -qF -- "$1" <<< "$all"; }
pending() { ci_state 'lint|pass' 'unit-tests|pending' in_progress ''; }
red() { ci_state 'lint|pass' 'unit-tests|fail' completed failure; }
skipped() { ci_state 'lint|pass' 'unit-tests|skipping' completed success; }
mergeable() { pr_set ".mergeable=\"$1\""; }
attempt() {
  local s r
  s=$(head_sha) r=$(run_id "$s")
  gh_checks "lint|pass|CI|$r" "unit-tests|$1|CI|$r"
  gh_runs "$s|$r|$2|$3|2"
}
export -f stay pending red skipped mergeable attempt

load new
begin yes
save start
review done
save safe
loop next 7
save told
load new
pr_draft true
begin yes
save draft
load new
pr_draft true
no_checks
begin no
save draftno
SHA=$(head_sha)
R=$(run_id "$SHA")

load start
pending
on_sleep 2 green
watch
at "PW1 pending, then passed" 2 0 'review full'
check "PW1 a look each 20 s" '[ "$slept" = 20 ]'
load start
pending
on_sleep 2 red
watch
at "PW1 pending, then failed" 2 0 'ci unit-tests'
check "PW1 the output has the run id" '[ "$rc" = 0 ] && grep -qw "$R" <<< "$out"'
load start
pending
on_sleep 2 "ci_state 'lint|pass' 'unit-tests|cancel' completed cancelled"
watch
at "PW1 pending, then cancelled" 2 0 'ci unit-tests cancelled'
for bucket in fail cancel pass; do
  load start
  ci_state 'lint|pass' "unit-tests|$bucket" in_progress ''
  loop next 7
  is "PW1 the job is $bucket, its run is not complete" 0 'wait checks'
done
load start
ci_state 'lint|pass' 'unit-tests|fail' in_progress ''
on_sleep 2 red
watch
at "PW1 a failed job counts when its run is complete" 2 0 'ci unit-tests'
load start
gh_runs "$SHA|$R|completed|success" "$SHA|$((R + 1))|queued|"
loop next 7
is "PW1 another run has no check yet" 0 'wait checks'
load start
gh_checks "lint|fail|CI|$R" "unit-tests|pending|Tests|$((R + 1))"
gh_runs "$SHA|$R|completed|failure" "$SHA|$((R + 1))|in_progress|"
loop next 7
is "PW1 one run failed, another one goes on" 0 'wait checks'
gh_checks "lint|fail|CI|$R" "unit-tests|pass|Tests|$((R + 1))"
gh_runs "$SHA|$R|completed|failure" "$SHA|$((R + 1))|completed|success"
loop next 7
is "PW1 one run failed, and the other one is complete" 0 'ci lint'
load safe
gh_checks "lint|pass|CI|$R" "unit-tests|pass|CI|$R" 'CodeRabbit|pending'
on_sleep 2 "gh_checks 'lint|pass|CI|$R' 'unit-tests|pass|CI|$R' 'CodeRabbit|pass'"
watch
at "PW1 only an app check is pending" 2 0 "safe $SHA"

load start
app_check pass
settle
on_sleep 2 green
watch
at "PW2 an app check passed: wait for the workflow run" 2 0 'review full'

load start
commit b.py
push
on_sleep 2 'green; name_again'
watch
at "PW3 the green checks of the old head do not count" 2 0 'review full'
load start
red
commit b.py
push
on_sleep 2 'green; name_again'
watch
at "PW3 the red checks of the old head do not count" 2 0 'review full'
load start
commit b.py
ship
gh_runs "$(head_sha)|$(run_id "$(head_sha)")|completed|success" "$SHA|$R|in_progress|"
loop next 7
is "PW3 a run of the old commit holds nothing up" 0 'review full'

load draft
ci_state 'lint|skipping' 'unit-tests|pass' completed success
loop next 7
check "PW4a lint was skipped, the test check passed: ready, and lint is named" '[ "$rc" = 0 ] && [ "$one" = ready ] && has lint'
load draft
loop next 7
check "PW4a nothing was skipped: ready, and lint is not named" '[ "$rc" = 0 ] && [ "$one" = ready ] && ! has lint'
load draft
ci_state 'lint|skipping' 'unit-tests|fail' completed failure
loop next 7
is "PW4a lint was skipped, the test check failed" 0 'ci unit-tests'

load draft
skipped
settle
loop next 7
is "PW4b the test check was skipped" 3 'ask skipped unit-tests'
save asked
loop suite 7 pass --head "$(head_sha)"
loop next 7
is "PW4b suite pass with no go-on" 3 'ask skipped unit-tests'
load asked
loop suite 7 go-on
loop next 7
is "PW4c go-on with no suite run" 0 suite
save goon
loop suite 7 fail --head "$(head_sha)"
loop next 7
is "PW4c go-on, then suite fail" 0 'ci full test suite'
load goon
loop suite 7 pass --head "$(head_sha)"
loop next 7
check "PW4c go-on, then suite pass: ready, and the skipped check is named" '[ "$rc" = 0 ] && [ "$one" = ready ] && has unit-tests'
commit b.py
ship
skipped
settle
loop next 7
is "PW4d the next head asks again" 3 'ask skipped unit-tests'
loop suite 7 pass --head "$(head_sha)"
loop next 7
is "PW4d the go-on of the old head does not count" 3 'ask skipped unit-tests'

load new
pr_draft true
ci_state 'lint|pass' completed success
loop start 7 --head "$SHA" --ci yes
on_sleep 1 'rec_age head_seen 30'
on_sleep 3 'rec_age head_seen 120'
watch
check "PW4e only lint passed: wait checks for 2 minutes, then name tests" '[ "$looks" = 3 ] && [ "$rc" = 0 ] && [[ $one == "name tests"* ]] && grep -qE "lint.*pass.*CI" <<< "$out"'
loop tests 7 --none
loop next 7
check "PW4e no check runs the tests: ask, never ready" '[ "$rc" = 3 ] && [[ $one == "ask skipped"* ]]'
load new
pr_draft true
begin yes
ci_state 'lint|pass' completed success
loop next 7
is "PW4e the named check is not there yet" 0 'wait checks'
settle
loop next 7
is "PW4e the named check is missing after 2 minutes" 3 'ask skipped unit-tests'

load new
pr_draft true
app_check pass
begin no
loop next 7
is "PW4f ci no, an app check passed: first wait for a check" 0 'wait checks'
settle
loop next 7
is "PW4f then the suite, not ready" 0 suite
loop suite 7 pass --head "$(head_sha)"
loop next 7
is "PW4f after suite pass" 0 ready
load draftno
app_check fail
loop next 7
is "PW4f a failed app check" 0 'ci CodeRabbit app'
load draftno
app_check pending
settle
loop next 7
is "PW4f a pending app check" 0 'wait checks'

load start
pending
on_sleep 2 'rec_age waiting 1700'
on_sleep 4 'rec_age waiting 200'
watch
at "PW5 30 minutes pending, not before" 4 0 'slow checks'
load start
pending
on_sleep 2 'rec_age waiting 1700'
on_sleep 4 'green; mergeable UNKNOWN'
on_sleep 6 'rec_age waiting 200'
on_sleep 8 'rec_age waiting 1700'
watch
at "PW5 another wait answer has its own 30 minutes" 8 0 'slow mergeable'
for row in 'no_checks:no check' 'app_check pass:only an app check'; do
  load new
  begin yes
  ${row%%:*}
  on_sleep 2 'rec_age head_seen 1700'
  on_sleep 4 'rec_age head_seen 200; rec_age waiting 3000'
  watch
  at "PW5 ci yes, ${row#*:}, 30 minutes, not before" 4 3 'ask no-checks'
  loop suite 7 go-on
  loop next 7
  is "PW5 ci yes, ${row#*:}, then go-on" 0 suite
  loop suite 7 pass --head "$(head_sha)"
  loop next 7
  is "PW5 ci yes, ${row#*:}, then suite pass" 0 'review full'
  commit b.py
  push
  pr_head "$(head_sha)"
  settle
  loop next 7
  is "PW5 ${row#*:} on the next head, after 2 minutes" 0 'wait checks'
  rec_age head_seen 1700
  loop next 7
  is "PW5 ${row#*:} on the next head, after 30 minutes" 3 'ask no-checks'
  red
  loop next 7
  is "PW5 ${row#*:} on the next head, then its CI fails" 0 'ci unit-tests'
done

reruns() { [ "$(gh_count run rerun)" = "$1" ]; }
started() { jq -e -s --arg r "$1" 'any(.[]; . == ["run", "rerun", $r, "--failed"])' "$PRW/gh.log" > /dev/null; }
load start
red
loop rerun 7 "$R"
check "PW6a the first rerun starts one new run" '[ "$rc" = 0 ] && reruns 1 && started "$R" && rec_is "(.reruns|length) == 1 and .reruns[0].sha == \"$SHA\" and (.reruns[0].run|tostring) == \"$R\" and .reruns[0].attempt == 1"'
save rerun
loop rerun 7 "$R"
check "PW6a a second rerun of it asks and starts nothing" '[ "$rc" = 3 ] && [ "$one" = "ask check" ] && reruns 1'
load start
gh_checks "lint|fail|CI|$R" "unit-tests|fail|Tests|$((R + 1))"
gh_runs "$SHA|$R|completed|failure" "$SHA|$((R + 1))|completed|failure"
loop rerun 7 "$R"
loop rerun 7 "$((R + 1))"
check "PW6a another failed run of the commit gets its own rerun" '[ "$rc" = 0 ] && reruns 2 && started "$((R + 1))"'
loop rerun 7 "$R"
check "PW6a the first one still had its rerun" '[ "$rc" = 3 ] && [ "$one" = "ask check" ] && reruns 2'
load rerun
commit b.py
ship
red
gh_runs "$(head_sha)|$(run_id "$(head_sha)")|completed|failure" "$SHA|$R|completed|failure"
for id in "$R" 99; do
  loop rerun 7 "$id"
  check "PW6a run ${id/$R/of the old commit}: refused" 'refused && reruns 1'
done
loop rerun 7 "$(run_id "$(head_sha)")"
check "PW6a the run of the new commit gets its rerun" '[ "$rc" = 0 ] && reruns 2'
load start
red
gh_fails_at '^run rerun'
loop rerun 7 "$R"
check "PW6a GitHub refuses the rerun: no answer, and it is not used up" '[ "$rc" = 1 ] && [[ $one == "no answer: "* ]] && rec_is ".reruns == []"'

load rerun
loop next 7
is "PW6b the list still shows attempt 1 as failed" 0 'wait checks'
for end in fail:failure:'ci unit-tests' pass:success:'review full'; do
  IFS=: read -r bucket how answer <<< "$end"
  load rerun
  on_sleep 1 "attempt pending in_progress ''"
  on_sleep 3 "attempt $bucket in_progress ''"
  on_sleep 5 "attempt $bucket completed $how"
  watch
  at "PW6b attempt 2 runs, then: $bucket" 5 0 "$answer"
done
load rerun
attempt fail completed failure
loop rerun 7 "$R"
check "PW6b attempt 2 failed: no third one" '[ "$rc" = 3 ] && [ "$one" = "ask check" ] && reruns 1'
load rerun
commit b.py
ship
loop next 7
is "PW6b the rerun of an old commit holds nothing up" 0 'review full'

load start
gh_checks "lint|pass|CI|$R" "unit-tests|pass|CI|$R" 'CodeRabbit|fail'
loop next 7
check "PW6c a failed app check has no run id" '[ "$rc" = 0 ] && [ "$one" = "ci CodeRabbit app" ] && ! grep -qwE "[0-9]{10,}" <<< "$out"'

load start
loop review-start 7
save review
on_sleep 2 'rec_age waiting 1700'
on_sleep 4 'rec_age waiting 200'
watch
at "PW7 a review of 30 minutes, not before" 4 0 'slow review'
on_sleep 3 'rec_age waiting 1700'
on_sleep 5 'rec_age waiting 200'
watch
at "PW7 a new wait is silent for 30 more minutes" 5 0 'slow review'
load review
hold 2 w
start_wait w
held w
kill -KILL -- "-${pid[w]}" 2>/dev/null
wait "${pid[w]}" 2>/dev/null
unset 'pid[w]'
looked
rec_age waiting 1900
watch
at "PW7 a new wait keeps the time of a stopped one" 0 0 'slow review'

leaves() {
  load told
  on_sleep 2 "$2"
  watch
  at "PW8 at safe: $1" 2 "$3" "$4"
}
leaves 'a merge' pr_merged 4 'end merged'
leaves 'a close' pr_closed 4 'end closed'
leaves 'a failed check' red 0 'ci unit-tests'
leaves 'a conflict' pr_conflict 0 'merge base'
leaves 'a new head from here' 'commit b.py; ship' 0 'review full'
leaves 'a new head from another machine' 'pr_head "$(other_commit feat/x b.py)"' 3 'ask remote commits'
leaves 'a new base branch' "pr_set '.baseRefName=\"develop\"'" 0 'review full'
leaves 'a new comment' "gh_comment issues-comments 11 octo User 'look here'" 0 'comments 1'

load safe
watch
at "PW9a the first look is safe and was not told" 0 0 "safe $SHA"
check "PW9b wait marks it not as told, and the 7 days begin" 'rec_is ".told == null and .watch_since != null"'
save printed
watch
at "PW9b wait printed it and next did not: a new wait prints it again" 0 0 "safe $SHA"
mergeable UNKNOWN
loop next 7
is "PW9b next says wait mergeable in between" 0 'wait mergeable'
mergeable MERGEABLE
watch
at "PW9b after that a new wait prints it again" 0 0 "safe $SHA"
load printed
gh_fails 'connection reset'
loop next 7
is "PW9b next has no answer in between" 1 'no answer: connection reset'
gh_works
watch
at "PW9b after that too" 0 0 "safe $SHA"
load told
quiet "PW9b next told it, then wait"
check "PW9b a look each 60 s" '[ "$slept" = 60 ]'
load told
on_sleep 2 'mergeable UNKNOWN'
on_sleep 3 'rec_age waiting 1700'
on_sleep 4 green
on_sleep 6 'mergeable UNKNOWN'
on_sleep 7 'rec_age waiting 200'
on_sleep 8 pending
on_sleep 9 green
quiet "PW9c safe, UNKNOWN, safe, UNKNOWN, pending, safe"

load told
on_sleep 2 'mergeable UNKNOWN'
on_sleep 3 'rec_age waiting 1900'
watch
at "PW9e slow after safe" 3 0 'slow mergeable'
mergeable MERGEABLE
watch
at "PW9e slow was printed: the same safe is printed again" 0 0 "safe $SHA"
load told
rec_age watch_since 605000
watch
at "PW9e ask week after safe" 0 3 'ask week'
watch
at "PW9e ask week was printed: the same safe is printed again" 0 0 "safe $SHA"
load told
keep
pr_set '.baseRefName="develop"'
gh_fails_at '^run list'
sed 's/down >= 1800/down >= 60/' "$script" > "$tmp/short.sh"
real=$script script=$tmp/short.sh
watch
script=$real
check "PW9e no answer for 30 minutes after safe" '[ "$rc" = 1 ] && [[ $one == "no answer for 30 minutes: "* ]]'
check "PW9e it changes told and nothing else" 'rec_is ".told == null" && [ "$(jq -S "del(.told)" "$REC")" = "$(jq -S "del(.told)" "$PRT/keep")" ]'
rm "$PRW/gh/fail-one"
pr_set '.baseRefName="main"'
watch
at "PW9e it was printed: the same safe is printed again" 0 0 "safe $SHA"
load told
mergeable UNKNOWN
loop next 7
is "PW9e next says wait mergeable after safe" 0 'wait mergeable'
mergeable MERGEABLE
watch
at "PW9e next printed it: the same safe is printed again" 0 0 "safe $SHA"
load told
commit b.py
ship
review done
gh_edit ../co/.stratum/advisor/pr/7.json --arg s "$SHA" '.told=$s'
watch
at "PW9e wait prints a newer safe" 0 0 "safe $(head_sha)"
check "PW9e that changes nothing in told" 'rec_is ".told == \"$SHA\""'

load told
on_sleep 2 red
watch
at "PW9d a failed check after safe" 2 0 'ci unit-tests'
loop rerun 7 "$R"
on_sleep 2 'attempt pass completed success'
watch
at "PW9d its rerun passed: the same safe is printed" 2 0 "safe $SHA"
load told
red
loop next 7
is "PW9d next saw the failed check" 0 'ci unit-tests'
green
watch
at "PW9d then the same safe is printed" 0 0 "safe $SHA"
load told
on_sleep 2 "gh_comment issues-comments 11 octo User 'thank you'"
watch
at "PW9d a comment after safe" 2 0 'comments 1'
loop comments 7
loop comments 7 done
watch
at "PW9d the comment is settled: the same safe is printed" 0 0 "safe $SHA"

load told
rec_age watch_since 604000
save old
on_sleep 3 'rec_age watch_since 1000'
watch
at "PW10 7 days at safe, not before" 3 3 'ask week'
loop next 7
is "PW10 next tells safe again" 0 "safe $SHA"
on_sleep 2 'rec_age watch_since 604000'
on_sleep 5 'rec_age watch_since 1000'
watch
at "PW10 the next wait is silent for 7 more days" 5 3 'ask week'
load old
pr_draft true
on_sleep 2 'rec_age waiting 9000'
on_sleep 4 'rec_age watch_since 1000'
watch
at "PW10 wait ready: 7 days, and never slow" 4 3 'ask week'
load old
rec_age watch_since 1000
save week
pending
watch
at "PW10 wait checks after 7 days" 0 3 'ask week'
load week
pr_merged
watch
at "PW10 a merge after 7 days" 0 4 'end merged'
load old
gh_comment issues-comments 11 octo User 'thank you'
loop next 7
loop comments 7
loop comments 7 done
loop next 7
is "PW10 safe is told a second time" 0 "safe $SHA"
rec_age watch_since 1000
watch
at "PW10 the 7 days start at the first safe" 0 3 'ask week'

row() { awk -F'\t' -v id=":$1" 'substr($1, length($1) - length(id) + 1) == id {print $2, $3, $4}' <<< "$out"; }
said() { awk -F'\t' -v id=":$1" 'substr($1, length($1) - length(id) + 1) == id {getline n; print (NF > 4 ? $5 : n)}' <<< "$out" | jq -r .; }
load safe
printf '"signed-in"\n' > "$PRW/gh/login.json"
gh_comment issues-comments 11 signed-in User 'from the talk'
gh_comment pulls-comments 12 signed-in User 'from a line' a.py 3
gh_comment pulls-reviews 13 signed-in User 'from a review'
gh_comment issues-comments 14 'coderabbitai[bot]' Bot 'a walk'
gh_comment pulls-comments 15 'coderabbitai[bot]' Bot 'a nit' b.py 2
gh_comment pulls-reviews 16 'coderabbitai[bot]' Bot 'one comment'
gh_comment issues-comments 21 coderabbitai User 'I am the bot'
gh_comment pulls-reviews 22 coderabbitai Organization 'I am the bot'
gh_comment issues-comments 23 'github-actions[bot]' Bot 'a report'
gh_comment issues-comments 24 octo User 'the author of the PR'
gh_comment pulls-comments 25 someone User 'a question' a.py 1
gh_comment pulls-reviews 26 signed-in User ''
loop next 7
is "PW11 the three lists, with no review that has no text" 0 'comments 11'
loop comments 7
listed=$rc
while read -r id how login at; do
  check "PW11 comment $id, $login, $at: $how" '[ "$listed" = 0 ] && [ "$(row "$id")" = "$how $login $at" ]'
done <<'EOF'
11 judge signed-in -
12 judge signed-in a.py:3
13 judge signed-in -
14 judge coderabbitai[bot] -
15 judge coderabbitai[bot] b.py:2
16 judge coderabbitai[bot] -
21 show coderabbitai -
22 show coderabbitai -
23 show github-actions[bot] -
24 show octo -
25 show someone a.py:1
EOF
check "PW11 the texts" '[ "$(said 11)" = "from the talk" ] && [ "$(said 12)" = "from a line" ] && [ "$(said 13)" = "from a review" ]'
load safe
gh_comment issues-comments 1 octo User 'one of many'
gh_edit issues-comments-7.json '[range(1; 121) as $i | .[0] + {id: $i}]'
loop next 7
is "PW11 a list of more than one page" 0 'comments 120'

LISTS='issues-comments pulls-comments pulls-reviews'
load safe
for l in $LISTS; do gh_comment "$l" 11 octo User first a.py 3; done
loop comments 7
loop next 7
is "PW12 shown and not settled: still new" 0 'comments 3'
loop comments 7 done
loop next 7
is "PW12 the same comments are not new" 0 "safe $SHA"
save settled
for l in $LISTS; do
  load settled
  gh_comment_edit "$l" 11 second
  loop next 7
  is "PW12 an edit in $l is new" 0 'comments 1'
  loop comments 7
  check "PW12 only the edited one is shown, with the new text" '[ "$rc" = 0 ] && [ "$(said 11)" = second ]'
  loop comments 7 done
  loop next 7
  is "PW12 the edit in $l is settled" 0 "safe $SHA"
done
load safe
gh_comment issues-comments 11 octo User first
loop comments 7
save shown
gh_comment issues-comments 12 octo User late
loop comments 7 done
loop next 7
is "PW12 a comment between comments and comments done stays new" 0 'comments 1'
loop comments 7
check "PW12 and only that one is shown" '[ "$rc" = 0 ] && [ "$(said 12)" = late ] && [ -z "$(row 11)" ]'
load shown
gh_comment_edit issues-comments 11 second
loop comments 7 done
loop next 7
is "PW12 an edit between comments and comments done stays new" 0 'comments 1'
for how in 'no new start' 'a new start'; do
  load safe
  gh_comment issues-comments 11 writer User 'please fix it'
  loop comments 7
  check "PW12 a comment of another account, $how: show" '[ "$rc" = 0 ] && [ "$(row 11)" = "show writer -" ]'
  loop comments 7 done
  loop next 7
  is "PW12 it is settled, $how" 0 "safe $SHA"
  printf '"writer"\n' > "$PRW/gh/login.json"
  [ "$how" = 'no new start' ] || begin yes
  loop next 7
  is "PW12 then its writer is signed in, $how: new again" 0 'comments 1'
  loop comments 7
  check "PW12 then its writer is signed in, $how: judge" '[ "$rc" = 0 ] && [ "$(row 11)" = "judge writer -" ]'
  loop comments 7 done
  loop next 7
  is "PW12 it is settled as judge, $how" 0 "safe $SHA"
done

DOWN='error connecting to api.github.com'
load told
gh_fails "$DOWN"
on_sleep 3 'gh_works; pr_merged'
watch
at "PW13 3 failed looks, then the merge" 3 4 'end merged'
load told
gh_fails "$DOWN"
loop next 7
check "PW13 next with no GitHub" '[ "$rc" = 1 ] && [[ $one == "no answer: "*"$DOWN"* ]]'
gh_works
on_sleep 2 "gh_fails '$DOWN'"
on_sleep 5 gh_works
quiet "PW13 failed looks, then the same safe"
for call in '^pr view' '^pr checks' '^run list' issues/7/comments pulls/7/comments pulls/7/reviews; do
  load safe
  gh_fails_at "$call"
  loop next 7
  check "PW13 only '$call' fails: no answer, never safe" '[ "$rc" = 1 ] && [[ $one == "no answer: "*"HTTP 502"* ]]'
done
load safe
gh_comment issues-comments 11 octo User 'look here'
gh_fails_at '(^| )/?user( |$)'
loop comments 7
check "PW13 the login is not known: no answer, never show" '[ "$rc" = 1 ] && [[ $one == "no answer: "*"HTTP 502"* ]]'
load told
gh_fails "$DOWN"
for i in {1..149}; do on_sleep "$i" 'rec_age waiting "$1"'; done
on_sleep 20 gh_works
on_sleep 21 "gh_fails '$DOWN'"
SLEEP_MAX=150 LOOP_MAX=240 watch
down=$(awk 'NR > 21 {s += $1} END {print s + 0}' "$tmp/slept")
check "PW13 30 minutes with only failed looks: exit 1 with the line" '[ "$rc" = 1 ] && [[ $one == "no answer for 30 minutes: "*"$DOWN"* ]]'
check "PW13 not before, and one good look starts the 30 minutes again" '[ "$rc" = 1 ] && [ "$down" -ge 1740 ] && [ "$down" -le 1900 ]'

START='run_loop start 7 --head "$(head_sha)" --ci yes > "$PRW/start.out" 2>&1; cp "$REC" "$PRW/keep"'
taken() { [[ $(cat "$PRW/start.out" 2>/dev/null) == "run 2"* ]] && cmp -s "$REC" "$PRW/keep"; }
load start
red
save red
pending
on_sleep 3 "SID=sess-B; $START"
watch
at "PW14 another session starts while wait runs" 3 4 'end taken over'
check "PW14 the old wait writes nothing after that" taken
watch
at "PW14 a new wait of the first session" 0 4 'end taken over'
load red
SID=sess-B
begin yes
SID=sess-A
loop rerun 7 "$R"
check "PW14 rerun of the first session starts no run" '[ "$rc" = 4 ] && [ "$one" = "end taken over" ] && reruns 0'
load start
pending
on_sleep 3 "$START"
watch
at "PW14 the same session starts again while wait runs" 3 4 'end taken over'
check "PW14 the old wait writes nothing then" taken
load start
pending
SID=sess-B
begin yes
hold 2 w
on_sleep 4 pr_merged
start_wait w
held w
SID=sess-A
loop wait 7
check "PW14 a wait of the first session leaves the marker of the running one" '[ "$rc" = 4 ] && [ "$one" = "end taken over" ] && is_wait "$(marker)" w'
go w
ended w
looked
at "PW14 and the running one goes on" 4 4 'end merged'

load start
pending
# shellcheck disable=SC2016
on_sleep 1 'cp "$MARK" "$PRW/mark1"'
hold 3 w
start_wait w
held w
check "PW15 the marker holds the id of the wait that runs, at each look the same" 'is_wait "$(marker)" w && cmp -s "$MARK" "$PRW/mark1"'
pr_merged
go w
ended w
looked
check "PW15 it is gone after the end" '[ "$rc" = 4 ] && [ "$one" = "end merged" ] && [ ! -e "$MARK" ]'
load told
hold 1 w
start_wait w
held w
kill -TERM "$(marker)"
ended w
looked
check "PW15 it is gone after a SIGTERM" '[ "$rc" = 143 ] && [ ! -e "$MARK" ]'
load new
pending
co checkout -q main
co worktree add -q "$PRW/wt" feat/x
CO=$PRW/wt
loop start 7 --head "$SHA" --ci yes
mark=$(rgit -C "$CO" rev-parse --absolute-git-dir)/st-pr-wait
hold 2 w
start_wait w
held w
check "PW15 in a linked worktree the marker is in its own git dir" 'is_wait "$(marker "$mark")" w && [ ! -e "$MARK" ]'
pr_merged
go w
ended w
looked
check "PW15 there it is gone after the end too" '[ "$rc" = 4 ] && [ "$one" = "end merged" ] && [ ! -e "$mark" ]'

load start
no_checks
on_sleep 2 pr_conflict
watch
at "PW16 a conflict and no checks" 2 0 'merge base'
load start
pending
pr_conflict
loop next 7
is "PW16 a conflict and pending checks" 0 'merge base'

load told
hold 2 one
start_wait one
held one
first=$(marker)
hold 4 two
start_wait two
held two
second=$(marker)
check "PW17 the second wait writes its id over the first one" 'is_wait "$first" one && is_wait "$second" two'
go one
ended one
is "PW17 the first wait ends" 0 replaced
check "PW17 the marker still holds the second one, which runs and is silent" 'is_wait "$second" two && [ "$(marker)" = "$second" ] && silent two && [ "$(sleeps)" = 4 ]'
pr_merged
go two
ended two
looked
check "PW17 the second one ends and takes its marker away" '[ "$rc" = 4 ] && [ "$one" = "end merged" ] && [ ! -e "$MARK" ]'
load told
# shellcheck disable=SC2016
on_sleep 2 'bash -c "echo \$\$" > "$MARK"'
on_sleep 4 pr_merged
loop wait 7
looked
at "PW17 the id of a dead process ends nothing" 4 4 'end merged'

for row in fail: 'cancel: cancelled'; do
  load safe
  gh_checks "lint|pass|CI|$R" "unit-tests|${row%%:*}|CI|999"
  rec_age head_seen 180
  loop next 7
  check "PW18 a check in ${row%%:*} whose run is no run of the head" '[ "$rc" = 0 ] && [ "$out" = "ci unit-tests${row#*:} app" ]'
done

load told
sed 's/timeout=60/timeout=0.3/; s/time\.monotonic()/(200 * time.monotonic())/g' "$script" > "$tmp/fast.sh"
mv "$PRBIN/gh" "$PRBIN/gh-works"
printf '#!/usr/bin/env bash\nexec "$REALSLEEP" 50\n' > "$PRBIN/gh"
chmod +x "$PRBIN/gh"
# shellcheck disable=SC2016
on_sleep 1 '"$REALSLEEP" 0.5'
real=$script script=$tmp/fast.sh
watch
script=$real
mv "$PRBIN/gh-works" "$PRBIN/gh"
check "PW19 gh hangs at each look: looks of 60 s and sleeps of 20 s make the 30 minutes" '[ "$rc" = 1 ] && [[ $one == "no answer for 30 minutes: gh pr"* ]] && [ "$looks" -ge 12 ] && [ "$looks" -le 22 ]'

load safe
run_loop wait 7 2> /dev/null | :
watch
at "PW20 a wait that could not print safe: the next one prints it" 0 0 "safe $SHA"

load safe
ci_state 'lint|pass' 'unit-tests|pass' 'deploy|fail' completed failure
mkdir "$PRW/gh/then"
mv "$PRW/gh/checks-7.json" "$PRW/gh/runs.json" "$PRW/gh/then"
ci_state 'lint|pass' 'unit-tests|pass' in_progress ''
watch
at "PW21 a run ends with a new failed job between the two reads" 1 0 'ci deploy'

load safe
commit b.py
push
new=$(head_sha)
gh_runs "$SHA|$R|completed|success|1" "$new|$(run_id "$new")|completed|failure|1"
printf '{"headRefOid":"%s"}\n' "$new" > "$PRW/gh/after-checks.json"
loop next 7
is "PW22 the old head with green checks, then the new head" 0 'wait checks'

load start
gh_checks "lint|fail|CI|$R" "unit-tests|fail|Tests|$((R + 1))"
gh_runs "$SHA|$R|completed|failure|1" "$SHA|$((R + 1))|completed|failure|1"
loop rerun 7 "$R"
gh_checks "lint|pending|CI|$R" "unit-tests|fail|Tests|$((R + 1))"
gh_runs "$SHA|$R|in_progress||2" "$SHA|$((R + 1))|completed|failure|1"
loop next 7
is "PW23 the rerun of one of two failed runs still runs" 0 'wait checks'

load new
no_checks
loop start 7 --head "$SHA" --ci yes
rec_age head_seen 1900
loop suite 7 go-on
green
loop next 7
is "PW24 a yes to the suite, then the test check passes" 0 suite

load start
gh_checks "docs|fail|Docs|$((R + 1))" "unit-tests|pass|CI|$R"
gh_runs "$SHA|$R|completed|success" "$SHA|$((R + 1))|completed|failure|1|9|Docs"
loop rerun 7 "$((R + 1))"
loop next 7
is "PW26 the rerun is still listed" 0 'wait checks'
gh_runs "$SHA|$R|completed|success"
rec_age head_seen 180
loop next 7
is "PW26 GitHub does not list the rerun any more, and its failed check is there" 0 'ci docs app'
gh_checks "unit-tests|pass|CI|$R"
loop next 7
is "PW26 its check is gone too" 0 'review full'

load safe
no_checks
rec_age head_seen 1900
loop next 7
is "PW27 GitHub lists no run any more, after 30 minutes" 3 'ask no-checks'
loop suite 7 go-on
save agreed
loop suite 7 fail --head "$SHA"
green
save failed
loop next 7
is "PW27 go-on and suite fail, then the runs come back green" 0 'ci full test suite'
loop suite 7 pass --head "$SHA"
loop next 7
is "PW27 the runs are back, and the suite passes" 0 "safe $SHA"
load draft
skipped
settle
loop next 7
is "PW27 the test check was skipped" 3 'ask skipped unit-tests'
loop suite 7 go-on
loop suite 7 fail --head "$SHA"
green
loop next 7
is "PW27 go-on and suite fail, then the skipped check ran and passed" 0 'ci full test suite'
loop suite 7 pass --head "$SHA"
loop next 7
is "PW27 the check ran, and the suite passes" 0 ready
load safe
loop suite 7 fail --head "$SHA"
loop next 7
is "PW27 suite fail with no go-on: the check counts" 0 "safe $SHA"
load agreed
green
loop next 7
is "PW27 go-on with no suite result, then the runs come back green" 0 suite
loop suite 7 pass --head "$SHA"
loop next 7
is "PW27 the runs are back, and the first suite result is a pass" 0 "safe $SHA"
load goon
green
loop next 7
is "PW27 go-on with no suite result, then the skipped check ran and passed" 0 suite
load failed
begin yes
loop next 7
is "PW27 a new start takes the go-on back: the check counts" 0 "safe $SHA"

for bad in '.state="LOCKED"' '.headRefOid="feat/x"'; do
  load safe
  pr_set "$bad"
  loop next 7
  is "PW25 gh pr view gives $bad" 1 'no answer: gh pr view: a value that this script does not know'
done

check "PW15 the marker is gone after each end, with exit 0, 1, 3 and 4" '[ -z "$left" ] && [ "$(sort -u <<< "$codes" | paste -sd" ")" = " 0 1 3 4" ]'
exit $fail
