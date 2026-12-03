# 002 silent-script-failures

What: GitHub issue #136. Three scripts fail with no signal. `st-verify.sh` passes on a path that
does not exist. `st-lock.sh` waits forever on a lock folder with no `pid` file. `st-handoff-facts.sh`
hides a failed write. Each one now says what happened and fails where it must.
FRs: no FR in 002 covers these scripts. Lock: 010 FR-009 ("a lock whose
owner process is gone MUST be freed", no `flock`). Verify: DESIGN D22 and 004
`contracts/commands.md` FR-004 row. Handoff facts: no FR.
Impact area: core runtime

## Files
- `scripts/st-verify.sh` - after the test command ran, `export GIT_LITERAL_PATHSPECS=1`, so a path
  like `a.p?` is a literal name for the verifier's own git calls and the test command keeps git
  patterns. Then check each listed path, `.md` included. A path is known when it is in the index, on
  disk, or `git diff --quiet "$base" -- "$f"` exits exactly 1 (a `git rm` deletion; this form also
  takes an absolute path; exit 128, a git error, is not known). For each unknown path print
  `FAIL unknown path: <f>` and exit 1 before the comment check. Count only the non-`.md` files that
  were diffed. When the command is exactly `true`, the last line is
  `ok test skipped (command true), no added comments in N files`. Else it stays
  `ok test green, no added comments in N files: <cmd>`. Exit codes stay 0, 1 and 2.
- `scripts/st-lock.sh` - an empty lock folder no longer blocks. Round 1 freed it by age
  (`find -mmin`). Round 2 below replaces that: liveness is by pid only, and the lock never exists
  without its pid. No `flock` (010 FR-009, test (i)). The lock stays in the git common dir.
- `hooks/st-handoff-facts.sh` - replace `$file.tmp` with `tmp=$(mktemp "$dir/handoff.md.XXXXXX")`
  (same folder, so `mv` is a rename on one file system). Set a flag and write nothing when: the old
  handoff exists but `sed` cannot read it (else the user's notes are lost), `mktemp` fails, the write
  fails, `handoff.md` is a folder (`[ -d "$file" ]`, where `mv` would move the file into it), or
  `mv` fails. Remove the temp file on failure. After the `{ ... } 2>/dev/null` block, when the flag
  is set, print `handoff: could not write .stratum/handoff.md, old file kept` on stderr and
  `exit 1`. Else `exit 0` as today. Exit 1 on SessionEnd and PreCompact (`hooks/commands.json:93,100`)
  is a non-blocking hook error: compaction still runs (https://code.claude.com/docs/en/hooks).
  Exit 2 would block compaction, so it is not used.
- `tests/test_verify.sh` - change `files=(a.py notes.md "new file.py" new.md)` to
  `files=(a.py notes.md)`. Add `"new file.py"` and `new.md` to the call only in the two cases that
  make those files. The old list names paths that do not exist and would go red.
- `tests/test_lock.sh` - new cases (j) and (k), see Tests.
- `tests/test_session_hooks.sh` - five new handoff cases, see Tests.

No change: `hooks/st-session-start.sh` (the handoff stays a file, so its `-f` read at line 19 is
right). `tests/test_lock_rules.sh` (the phrases do not change). No caller skill changes (see F3).

## Tests (written first, must fail before the build)
Command for all: `bash tests/test_verify.sh && bash tests/test_lock.sh && bash tests/test_lock_rules.sh && bash tests/test_session_hooks.sh`

- `tests/test_verify.sh` - `verify true typo.py`: exit 1, `FAIL` line names `typo.py`, no `ok`
  line. Red today: exit 0 with an `ok` line (issue repro).
- `tests/test_verify.sh` - `verify true typo.md`: exit 1. Red today: the `.md` skip runs first.
- `tests/test_verify.sh` - `verify true a.py` prints `test skipped`. `verify "exit 0" a.py` prints
  `test green` and not `skipped`. Red today: no skip text.
- `tests/test_verify.sh` - `verify true a.py notes.md` says `in 1 files`. Red today: `in 2 files` (`$#`).
- `tests/test_verify.sh` - `rm a.py`, then `verify true a.py`: exit 0. Then
  `git rm -q a.py`, `verify true a.py`: exit 0. Restore with `git reset -q` and
  `git checkout -- a.py`. The `git rm` case is red after a naive fix that checks only
  `ls-files` and `-e`. It passes today, so it guards the build, not the current code.
- `tests/test_verify.sh` - `verify true 'a.p?'`: exit 1 (a pattern-shaped name that is no file).
  `git rm -q a.py`, then `verify true "$proj/a.py"`: exit 0 (absolute path of a staged deletion).
- `tests/test_lock.sh` - (j) and (k): replaced in Round 2 (see there).
- `tests/test_session_hooks.sh` - issue repro: remove `handoff.md`, `mkdir handoff.md.tmp`, run the
  hook: exit 0 and `handoff.md` is a file with `st-facts:start`. Red today: `handoff.md` is an
  empty folder.
- `tests/test_session_hooks.sh` - `handoff.md` is a folder: hook exits non-zero, stderr starts with
  `handoff:`, no `handoff.md.*` file is left except the `.tmp` folder from the case above (or
  remove that folder first). Red today: exit 0, no output.
- `tests/test_session_hooks.sh` - a `handoff.md` file with `Next step: write tests.`, then
  `chmod a-w .stratum` and run the hook: non-zero exit, stderr starts with `handoff:`, `handoff.md`
  is still `-f` with the old text. Then `chmod u+w .stratum`. Red today: exit 0, no output.
- `tests/test_session_hooks.sh` - a `handoff.md` with `Next step: write tests.` and `chmod 000`:
  non-zero exit, stderr starts with `handoff:`, after `chmod 644` the old bytes are unchanged.
  Red today: exit 0 and the notes are replaced by a facts-only file.
- `tests/test_session_hooks.sh` - a fake `mv` that exits 1, first on `PATH`: non-zero exit, stderr
  starts with `handoff:`, the old bytes are unchanged, no `handoff.md.*` temp file is left.
- `tests/test_verify.sh` - `verify true /nonexistent/x.py` (a path outside the repo, git exit 128):
  exit 1, no `ok` line. `verify "git ls-files --error-unmatch -- 'a.p?'" a.py`: exit 0 (the test
  command keeps git patterns).
- Negative controls after the build: remove the unknown-path check, the no-pid branch, and the
  `-d` guard one at a time. Each time only its own test goes red. Then restore the line.

## Risks
- The read-only test does not work as root (`chmod` does not stop root). The test runs as the user.
- Exit 1 on SessionEnd and PreCompact: the hooks docs do not say where the stderr line shows for
  these events. The user may not see it.

## Round 2: two waiters on one stale lock

What: the Codex HIGH from the change review (2026-12-03T01:52:32Z). Two waiters that see the same
dead or old lock can both remove it, and the second can remove the lock the first just took.

The first fix (commit 2a4bfbd: a `$lock.reap` guard plus a 1-minute age rule) got two new HIGHs
from `review main`. A paused owner (between `mkdir` and its pid write) or a paused reaper (inside
an old guard) looked dead by age, so a second run could start. The age rule was the cause, so it
is gone.

### Files
- `scripts/st-lock.sh` - the lock stays the folder `$lock` with `pid` and `since` (010 data model,
  `tests/test_advisor_matrix.sh` (k5) makes one by hand).
  - Take (`take`): fill the private folder `$common/stratum-<name>.new.<pid>` with `pid` and
    `since`, then `mv` it to the lock path. A rename is atomic, so the lock never exists without
    its pid. If the path already exists, `mv` puts the folder inside it. The waiter then finds a
    pid that is not its own, removes its own folder from there, and waits.
  - Liveness (`alive`): only `kill -0` on the pid file. No age rule anywhere, no `find`. A paused
    process is alive, so its lock or guard stays.
  - Free (`reap`): a lock folder with no live pid (dead owner, or no pid at all, the legacy empty
    folder) is removed only by the waiter that holds the guard `$lock/reap`. The guard is taken the
    same way as the lock, so it also holds a pid. A guard with a live pid blocks other reapers. A
    guard with a dead pid is passed by taking `$lock/reap/reap`, and so on. Inside the guard the
    waiter checks the lock again, and removes the whole lock folder (guards included) only if no
    live pid is in it. The guard lives inside the lock it frees, so it can never apply to a newer
    lock. Nothing is removed by age, so a pause cannot make two runs.
  - A regular file at the lock path is never removed: `mv` cannot replace a file with a folder,
    and `reap` runs only for a folder. The run waits and exits 75.
  - The CLI, exit codes 0, 1, 2 and 75, both `lock:` lines and the `  sleep 1` line that (k5)
    patches stay the same.
- `tests/test_lock.sh` - see Tests.

### Tests (written first, red on 2a4bfbd unless named)
- (j) An empty lock folder, then `--timeout 3`: the run starts in under 2 s and the folder is gone
  (the third pass below ages the folder first).
- (k) An old regular file at the lock path: exit 75, nothing ran, the file and its text stay.
- (l) Three rounds of 6 waiters at once on one dead lock: no overlap, 18 runs. Timing-bound.
- (m) A dead lock plus a guard of a dead waiter (`$lock/reap/pid` dead): the run starts in under
  2 s and the folder is gone. Green on 2a4bfbd too. It guards the killed-waiter case.
- (n) A dead lock while a live waiter holds `$lock/reap`: exit 75, nothing ran, lock and guard stay.
- (p) H2: a fake `rm` first on `PATH` pauses waiter A for 2 s just before it removes a dead lock.
  The test then ages every guard and starts waiter B. Expect no overlap and 2 runs.
- (q) H1: a fake `mv` pauses waiter A for 2 s while it takes the lock, then waiter B starts.
  Expect no overlap and 2 runs. Green on 2a4bfbd too, because that code calls no `mv`. It guards
  the take step.

### Risks
- A reused pid makes a dead lock or guard look alive: the run waits until its timeout and runs
  nothing (no overlap).
- A waiter killed between its `mkdir` and its `mv` leaves `stratum-<name>.new.<id>` in the git
  common dir. It blocks nothing.

## Round 2, third pass: review of 5f72198

`review main` on 5f72198 gave three HIGHs. The user chose one more POSIX round, with a 10-second
rule for a folder with no pid.

### Files
- `scripts/st-lock.sh`
  - Owner proof: each run makes one id (`<pid>.<random>.<epoch>`). The private folder is
    `stratum-<name>.new.<id>` and holds the file `id`. A take or a guard counts as won only when the
    `id` at the target is this run's id (`mine`), not when the pid matches. Two runs with the same
    pid number (two containers on one checkout) can no longer both win. `take` returns at once when
    the target exists, so a failed take does not touch the lock folder's time.
  - Own guard: a waiter that holds a guard in a lock that turns out live keeps that guard. Later it
    walks past its own guard (`mine`) and frees the lock itself when the owner dies. Other waiters
    see a live guard and wait. Before, the waiter's own live guard blocked even itself.
  - Old-version owner: a lock folder with no pid is freed only when it is older than 10 s (`stat`,
    GNU `-c %Y` or BSD `-f %m`). An owner on the old `mkdir` version between `mkdir` and its pid
    write keeps its lock for 10 s.
- `tests/test_lock.sh` - see Tests.

### Tests (red on 5f72198)
- (j) now ages the empty folder (`touch -t 202001010000`): it is freed at once.
- (j2) A fresh empty folder: `--timeout 1` exits 75, nothing ran, the folder stays.
- (r) A fake `mv` swaps the dead lock for a live one just before the waiter takes its guard. The
  live owner is then killed. The waiter must run.
- (s) A fake `mv` makes the lock with the waiter's own pid number just before its rename: exit 75,
  nothing ran, the lock stays.
- (q) now also checks that the `mv` pause happened.
- Negative controls (scratch copies): pid equality in place of `mine` makes only (s) red; no
  `mine` in the guard walk makes only (r) red; no 10-second rule makes only (j2) red.

### Risks
- The issue's literal repro (`mkdir`, then `--timeout 3`) exits 75 again for a folder younger than
  10 s. A later try frees it. This is the user's choice, to keep an old-version owner safe.
- `stat` and `date +%s` are not POSIX. GNU, BSD and Git Bash have them.
- Liveness across pid namespaces: `kill -0` cannot see a process in another container, so a lock
  from another container can look dead.

## Round 3: flock where it exists

The review of 7726497 still gave three HIGHs (guard race, old-version grace, pid from another
container). The user chose O1: amend 010 FR-009 so the lock uses `flock` when it is installed.
The kernel frees a `flock` when its owner dies, so all three go away. The round 2 guard, unique
id, `stat` and 10-second code is deleted.

### Files
- `scripts/st-lock.sh`
  - `flock` path (when `command -v flock` finds it and no folder is at the lock path): open the
    file `$common/stratum-<name>.lock` on fd 9, `flock -n`, else print the waiting line and
    `flock -w <timeout>`; on timeout print the same `lock: waited ...; ran nothing` line and exit
    75. The owner writes `<pid> <since>` into the file and runs the command with fd 9 closed, so a
    background child does not keep the lock. The file stays after the run.
  - Fallback (no `flock`, or a folder already at the path): the `mkdir` lock from round 1 (dead
    pid freed, empty folder freed after 1 minute, failed pid write runs nothing). The empty-folder
    check now needs a folder (`find -type d`), so a regular file at the path is never removed.
    One `ponytail:` line names the two-waiter race and the upgrade (install flock).
- `tests/test_lock.sh` - cases (a) to (k) run twice: with `flock`, and with a PATH that has no
  `flock`. Test (i) now allows `flock`. The round 2 guard cases (m), (n), (p), (q), (r), (s) are
  dropped. New on the flock path: (e) the lock is a file, (k) an old file at the path is the lock
  file, (l) 18 runs with no overlap, (t) an owner killed with SIGKILL frees the lock at once, (u)
  a background child of the command does not hold the lock.
- `tests/test_advisor_matrix.sh` (k5) - the held lock is a real `st-lock.sh` run around `sleep`,
  so it holds on both paths. The copy's sed also turns `flock -w "$timeout"` into `flock -w 0`.
- `specs/010-workflow-overhaul/spec.md` FR-009, `decisions.md` D31, `contracts/scripts.md`
  section 3: `flock` where present, POSIX fallback with a named race.

### Tests
- Red on 7726497: (e) the lock is a file, (k) on the flock path.
- Negative control: without `9>&-`, (t) and (u) go red.

### Risks
- The fallback keeps the round 1 two-waiter race (`ponytail:`).
- A machine with `flock` that finds an old folder at the path uses the folder path for that run.
  After it, the folder is gone and later runs use `flock`.
- `specs/010-workflow-overhaul/data-model.md` section 4 still describes only the folder. It is
  outside this round's files.

### Fix round: review of de962c4
`review main` on de962c4 gave four HIGHs. Fixes in `scripts/st-lock.sh`:
- A killed wrapper freed the lock while its command ran: the command now keeps fd 9. The owner
  removes the lock file on exit, so a background child holds only a removed file and blocks
  nothing. A waiter that gets the flock checks that the path still names its file
  (`[ "$lock" -ef /dev/fd/9 ]`), else it opens the path again.
- The leftover file blocked runs without `flock`: the owner now removes it on exit.
- The fallback's `rm -rf` could remove a `flock` file: it now empties the folder and uses
  `rmdir`, which never removes a file.
- A symlink or FIFO at the lock path: only a regular file is used, anything else exits 2.
- MEDIUM: a `flock` error that is not a timeout exits 2, not 75 (`-E 75`). The flock cases run only
  where `flock` exists.
Tests: (a) leaves nothing at the lock path, (t) a wrapper killed with SIGKILL leaves its command
holding the lock, then the next run starts at once, (v) a symlink at the path exits 2 and keeps
its target. All three are red on de962c4. k5's sed now turns `-w "$timeout" 9` into `-w 0 9`.

## Round 4: simplify the flock lock

The review of 9b43395 gave five HIGHs. They came from two choices: deleting the flock file, and
one path shared by the flock file and the fallback folder. Round 4 removes both choices.

### Files
- `scripts/st-lock.sh` (56 lines, 9b43395 had 61)
  - A symlink at `stratum-<name>.lock` or `stratum-<name>.lock.d` stops the run before anything
    is opened or removed: `lock: <path> is a symlink; ran nothing`, exit 2 (HIGHs 1, 2).
  - `flock` path: open the file once (`exec 9<>`), `flock -n`, else the waiting line and one
    `flock -E 75 -w <timeout>`. No path check, no retry loop, no delete (HIGHs 3, 4, 5). The owner
    writes `<pid> <since>` through fd 9. The command keeps fd 9.
  - Fallback: the folder `stratum-<name>.lock.d`, so a flock file never blocks it (HIGH 5).
    Cleanup is `rm -f pid since` plus `rmdir`, never `rm -rf` (HIGH 1). The `ponytail:` line also
    names that callers with and without `flock` on one machine do not exclude each other.
- `tests/test_lock.sh` - cases run with `flock` and with `flock` hidden. Holders signal with a
  marker file, because a leftover flock file is now normal. Dropped: the round 3 cases for a
  removed file and for a background child that does not hold the lock.
- `specs/010-workflow-overhaul/spec.md` FR-009, `decisions.md` D31, `contracts/scripts.md`
  section 3, `data-model.md` section 4.

### Tests (red on 9b43395)
- (v) H1: a symlink to a folder with a stale pid at either path: exit 2, a `lock:` line, nothing
  ran, the target's files stay. H2: a dangling symlink at either path: exit 2, the target is not
  made.
- (u) H3: a command leaves a background child that keeps fd 9; a later run waits too (exit 75),
  and the run that was already queued runs once the child ends. H4: that queued run ends inside
  its one deadline. (c) also checks that `--timeout 2` ends in 2 to 3 s.
- (t) H5: after a flock wrapper is killed with SIGKILL and its command ends, a caller without
  `flock` runs at once.
- (d), (j), (j2), (k) now use the `.lock.d` folder on the fallback.

### Risks
- A background child that keeps fd 9 now holds the lock until it ends. Later runs wait for it and
  time out with exit 75.
- A folder left at `stratum-<name>.lock` by the pre-flock version makes a flock caller exit 2
  ("cannot open"). It must be removed by hand once. (Fixed in round 5.)

## Round 5: two lock fixes from the review of 87fb9dd

### Files
- `scripts/st-lock.sh`
  - HIGH 1: the `flock` file has its own name, `stratum-<name>.flock`. The `mkdir` fallback goes
    back to the released folder `stratum-<name>.lock`, so it excludes owners on the released
    version, and a folder left there never touches the `flock` path.
  - HIGH 2: anything at the `flock` path that is not a regular file stops the run before it is
    opened (`lock: <path> is not a regular file; ran nothing`, exit 2). The holder line is read
    only from a regular file.
  - Everything else stays as in round 4.
- `tests/test_lock.sh` - the paths follow the new names. New: (o) a stale folder of the released
  version at `stratum-test.lock` does not stop a `flock` run, and the folder stays; (x) a FIFO and
  a folder at the `flock` path give exit 2 and run nothing (bounded with `timeout`). Both are red
  on 87fb9dd.
- `specs/010-workflow-overhaul/spec.md` FR-009, `decisions.md` D31, `contracts/scripts.md`
  section 3, `data-model.md` section 4: the new path names.

### Dropped
- HIGH 3 of the review of 87fb9dd (a lock path swapped for a symlink while a run waits): not
  fixed. Swapping a path inside `.git` needs write access to `.git`, which already allows
  rewriting the git hooks, so it crosses no trust boundary (orchestrator's call).

## Round 6: wait for a live released-version owner

### Files
- `scripts/st-lock.sh`
  - HIGH (review of 742bd18, st-lock.sh:21): after `flock` succeeds, the run waits 1 s at a time
    while the folder `stratum-<name>.lock` holds a live pid (`kill -0`), so a run on the released
    version and an upgraded `flock` run do not overlap during a rollout. The seconds count from
    the start of the `flock` wait, so it is one `--timeout`. On timeout it exits 75 with the usual
    line naming that pid; the `flock` is freed when the process ends. A folder with no pid or a
    dead pid does not block.
  - MEDIUM (st-lock.sh:22): the "not a regular file" check on the `.flock` path now runs before
    the `flock` or fallback choice, so it also stops a run with no `flock` installed.
- `tests/test_lock.sh` - new: (r) a live released-version owner makes a `flock` run wait and exit
  75 naming its pid in 2 to 3 s; once the owner ends, the run starts. (x) a FIFO and a folder at
  the `.flock` path give exit 2 with `flock` hidden too. All are red on 742bd18. (o) stays green.
- `specs/010-workflow-overhaul/spec.md` FR-009, `decisions.md` D31, `contracts/scripts.md`
  section 3.

## Round 7: drop the released-version wait, write down the upgrade rule

The review of 3504585 showed the round 6 wait only half works: a released-version run that
starts after the check still overlaps. One lock both versions honor would bring back the folder
races, so the rule is that released runs drain before a rollout.

### Files
- `scripts/st-lock.sh` - the round 6 `kill -0` poll on `stratum-<name>.lock` in the `flock` path
  is removed. The round 6 move of the "not a regular file" check before the `flock` or fallback
  choice stays. The `ponytail:` line also names that callers on the released folder lock and
  callers on the `flock` file do not exclude each other, so locked tests must finish before
  Stratum is updated.
- `tests/test_lock.sh` - (r) is removed. (x) stays. The fallback (x) cases run only when the
  `timeout` command exists, else the test prints a `skip` line (MEDIUM at tests/test_lock.sh:116
  and :119).
- `specs/010-workflow-overhaul/spec.md` FR-009, `decisions.md` D31, `contracts/scripts.md`
  section 3: the upgrade rule, and the wait text removed.

## Round 8: text only, from the review of be998e5

No code change and no Codex run. The orchestrator checked both HIGHs against the source.

- HIGH 1 (specs/010-workflow-overhaul/spec.md:282): the drain rule now covers locked tests and
  running Codex reviews, because `scripts/st-advisor.sh` locks each Codex workspace through
  `st-lock.sh`. Written in FR-009, D31 and one line in the README update section.
- HIGH 2 (scripts/st-lock.sh:43): the fallback's known limit, accepted by the user with the flock
  plus fallback choice. The fallback `ponytail:` line now also names it: an owner paused more
  than 1 minute between `mkdir` and its pid write can lose the lock. Only that comment changed.
