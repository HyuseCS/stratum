#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
items() {
  local id=$1 file=$2 lead=$3 item
  check "$id" 'has "$root/$file" "$lead"'
  while IFS= read -r item; do
    log "$root/$file" "$item" item
    check "$id $item" 'grep -F -- "$lead" "$root/$file" | grep -qF -- "$item"'
  done
}

while IFS='|' read -r id file phrase; do
  check "$id" 'has "$root/$file" "$phrase"'
done <<'TABLE'
A1|skills/st-build/advisor.md|only MEDIUM and LOW findings
A2|skills/st-build/advisor.md|CRITICAL or HIGH fix changed
A3|skills/st-build/advisor.md|The approach changed when
A4|skills/st-build/advisor.md|Two rounds at most
A5|skills/st-inspect/SKILL.md|root>/scripts/st-advisor.sh waive plan
A6|skills/st-inspect/SKILL.md|`WAIVED` line and its reason.
A7|skills/st-build/advisor.md|`WAIVED sha256 <hash>`:
A8|skills/st-build/SKILL.md|Skip the end-of-Build advisor pass
A9|skills/st-build/SKILL.md|changes after the last review
A10|skills/st-build/SKILL.md|Note `git rev-parse HEAD` after
A11|skills/st-build/SKILL.md|root>/scripts/st-advisor.sh count <feature dir>`
A12|skills/st-build/advisor.md|root>/scripts/st-advisor.sh note <point>
A13|skills/st-build/advisor.md|`no change since <base>: skip`:
A15|skills/st-build/advisor.md|show the paths. Revert nothing.
A16|README.md|Each review in the tab compares HEAD and the changed and untracked files before and after the turn. Any difference ends the point `BLOCKED` with the files named. Nothing is reverted.
A17|skills/st-build/advisor.md|watch` with the Monitor tool,
A18|skills/st-build/advisor.md|read the screen lines
A18|skills/st-build/advisor.md|Pass the hash from that
A18|skills/st-build/advisor.md|from that `codex tab waits:`
A18|skills/st-build/advisor.md|leave the tab open.
A21|skills/st-build/advisor.md|tab has no time limit;
A27|skills/st-build/advisor.md|no changed or new file
A27|skills/st-build/advisor.md|Else the prompt goes to
A27|skills/st-build/advisor.md|prompt goes to the user.
A24|README.md|A review in the tab has no time limit. It ends early only when the tab ends (you close it or Codex exits): the point is then `BLOCKED`, and it does not run the review in the background. Press Esc in the tab to stop a hung review.
A28|skills/st-build/advisor.md|answer --screen <hash> --keys <key>`.
A26|skills/st-build/advisor.md|`-fprint`, `-fprint0`, `-fprintf`
A29|skills/st-build/advisor.md|`BLOCKED: <reason>`:
A30|skills/st-build/advisor.md|accept goes to the user
A17|skills/st-build/advisor.md|no file in that folder
A18|skills/st-build/advisor.md|after it. A prompt
A18|skills/st-build/advisor.md|Every other prompt:
A18|skills/st-build/advisor.md|show the user the exact
A27|skills/st-build/advisor.md|only when the project has
A7|skills/st-build/advisor.md|changed only by fixes, and
A7|skills/st-build/advisor.md|passes until the input changes
A1|skills/st-build/advisor.md|each finding and do not
A2|skills/st-build/advisor.md|point again only when a
A3|skills/st-build/advisor.md|files is not an
A13|skills/st-build/advisor.md|nothing changed after the last
A21|skills/st-build/advisor.md|early only this way.
A21|skills/st-build/advisor.md|the user presses Esc
A10|skills/st-build/SKILL.md|each story's
A8|skills/st-build/SKILL.md|when every story had an
A8|skills/st-build/SKILL.md|had an `st-review`
A8|skills/st-build/SKILL.md|no code changed after the
A5|skills/st-inspect/SKILL.md|at Inspect only by fixes
A5|skills/st-inspect/SKILL.md|with no approach change,
T-C1 st-review new agent|skills/st-review/SKILL.md|never a resumed one
T-C1 st-review no findings|skills/st-review/SKILL.md|no earlier findings or
T-C1 st-build new agent|skills/st-build/SKILL.md|never a resumed one
T-C1 st-build no findings|skills/st-build/SKILL.md|no earlier findings or
T-C1 st-fast new agent|skills/st-fast/SKILL.md|never a resumed one
T-C1 st-fast no findings|skills/st-fast/SKILL.md|no earlier findings or
T-C1 st-advisor new agent|skills/st-advisor/SKILL.md|never a resumed one
T-C1 st-advisor no findings|skills/st-advisor/SKILL.md|no earlier findings or
T-C1 advisor.md new agent|skills/st-build/advisor.md|never a resumed one
T-C1 advisor.md no findings|skills/st-build/advisor.md|no earlier findings or
T-C1 README new agent|README.md|never a resumed one
T-C1 README no findings|README.md|no earlier findings or
T-C3 talk exception|skills/st-build/advisor.md|talk round is the one
T-C3 views input|skills/st-build/advisor.md|with the input of the
T-C3 test path|skills/st-build/advisor.md|the test file path and
T-C3 new chat|skills/st-build/advisor.md|new Codex chat with /clear
T-C4 st-review agent never|agents/st-review.md|- Never `specs/*/advisor.md`: it holds
T-C4 st-review agent each diff|agents/st-review.md|End each `git diff` with
T-C4 st-review agent diff|agents/st-review.md|HEAD -- ':(top,exclude,glob)**/specs/*/advisor.md'
T-C4 st-review agent records|agents/st-review.md|Never a file in a
T-C4 st-review agent brief|agents/st-review.md|Only PR mode reads its
T-C4 st-fast diff|skills/st-fast/SKILL.md|HEAD -- ':(top,exclude,glob)**/specs/*/advisor.md'
T-C4 st-fast advisor diff|skills/st-fast/SKILL.md|the diff of step 5
T-C4 st-fast new files|skills/st-fast/SKILL.md|plus new files, but no
T-C4 st-fast records|skills/st-fast/SKILL.md|and no file in
T-C4 advisor.md views diff|skills/st-build/advisor.md|first review with its exclusion
T-C5 README round inputs|README.md|round also names that point's
T-C5 README record line|README.md|ends with `session: <id>`
T-C5 README clear|README.md|Stratum sends `/clear` before each
TABLE

items A15 skills/st-build/advisor.md 'show the paths. Revert nothing.' <<'ITEMS'
`BLOCKED: Codex changed files during the review: <paths>`
`BLOCKED: files or HEAD changed during the review: <paths>`
ITEMS

items A21 skills/st-build/advisor.md 'tab has no time limit;' <<'ITEMS'
`BLOCKED: the Codex tab ended during the review`
`BLOCKED: the Codex tab failed during the review: ...`
ITEMS

items A3 skills/st-build/advisor.md 'The approach changed when' <<'ITEMS'
task was added or removed
a file outside the plan's
choice in `plan.md` was replaced.
ITEMS

items A10 skills/st-build/SKILL.md 'Note `git rev-parse HEAD` after' <<'ITEMS'
review fixes are committed
ITEMS

items A17 skills/st-build/advisor.md 'watch` with the Monitor tool,' <<'ITEMS'
st-advisor.sh <point>
ITEMS

items A14 skills/st-build/advisor.md 'Codex only reviews:' <<'ITEMS'
never creates
changes or deletes a file
never builds
or fixes anything
ITEMS

items A22 skills/st-build/advisor.md 'one-time yes only' <<'ITEMS'
"Yes, proceed"
"Yes, just this once"
ITEMS

items A22 skills/st-build/advisor.md 'Never pick an option' <<'ITEMS'
"don't ask again"
"allow ... for this session"
"in the future"
"for these files"
one that names a host
ITEMS

items A19 skills/st-build/advisor.md 'Allow list:' <<'ITEMS'
read a file
or list a folder anywhere
except a `.env` file
a key, credential, token
or other secret file
`~/.claude/stratum`
run one command only
with no `;`
`&&`
`||`
`|`
`$(`
or backticks
`git log`
`git diff`
`git show`
`git status`
`git blame`
`ls`
`cat`
`head`
`tail`
`wc`
`grep`
`rg`
`find`
with no `>`
`>>`
`tee`
`--output`
`--pre`
`-fprint`
`-fprint0`
`-fprintf`
`-fls`
`-delete`
`-exec`
`-execdir`
`-ok`
`-okdir`
project's test or lint command
with no `--fix`
`--write`
`-w`
`-u`
`--update-snapshots`
no `VAR=` before the command
no option between `git`
and its subcommand
`-c`
`--config-env`
`--exec-path`
no `--ext-diff`
ITEMS

items A20 skills/st-build/advisor.md 'Never approve' <<'ITEMS'
file write, move or delete
a git change
`commit`
`checkout`
`switch`
`reset`
`restore`
`stash`
`add`
`rm`
`mv`
`merge`
`rebase`
`pull`
`fetch`
`push`
`tag`
`branch`
`clean`
`apply`
`am`
an install
network use
a `.env` file or secret
a read in `~/.claude/stratum`
a change to Codex settings
or folder trust
ITEMS

while IFS='|' read -r id file phrase; do
  check "$id gone" '! grep -qF -- "$phrase" "$root/$file"'
done <<'TABLE'
G1|skills/st-build/advisor.md|Then run the same point once more on the changed input.
G2|skills/st-build/advisor.md|consult the advisor if one is set (`/advisor`) on the feature's full
G3|skills/st-build/advisor.md|No background run, no polling.
G4|skills/st-plan/SKILL.md|in the foreground, with a Bash timeout of 600000 ms
G5|skills/st-build/advisor.md|st-advisor.sh answer --keys
T-C6|docs/harness/model/scripts.c4|reads the answer JSON back from the tab
TABLE

exit $fail
