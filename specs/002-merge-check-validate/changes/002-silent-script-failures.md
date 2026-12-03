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
- `scripts/st-lock.sh` - in the wait loop, when `pid` is empty and the lock folder exists and is
  older than 1 minute (`find "$lock" -prune -mmin +1`; `-mmin` is not POSIX but GNU, macOS and Git
  Bash `find` all have it, the three systems FR-009 names), remove it. The owner runs the command
  only when its `pid` write succeeds, else it prints a `lock:` line, exits 1 and its trap frees the lock. Writing `pid` changes the
  folder time, so a live owner is never older than the two lines between `mkdir` and its `pid`
  write. Both remove branches (dead owner, old empty folder) go on only when `rm -rf` succeeds
  (`rm -rf "$lock" && continue`). A `mkdir` that fails for another reason (no write permission)
  finds no folder, so it falls through to the timeout and exits 75 as today. No `flock`
  (010 FR-009, test (i)). The lock stays in the git common dir.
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
- `tests/test_lock.sh` - (j) `rm -rf "$held"; mkdir "$held"; touch -t 202001010000 "$held"` (old, no
  `pid`), then `bash "$lock" --timeout 5 -- touch "$tmp/nopid"`: exit 0, file made, under 2 s,
  folder gone after. Red today: exit 75 after 5 s (issue repro).
- `tests/test_lock.sh` - (k) `mkdir "$held"` fresh with no `pid` (an owner between `mkdir` and its
  `pid` write), then `--timeout 1`: exit 75, nothing ran. Guards against removing a live owner.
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
- A live owner stalled more than 1 minute between `mkdir` and its `pid` write loses its lock to a
  waiter. The gap is two shell lines. An empty folder left by a kill waits up to 2 minutes before
  a waiter frees it (`-mmin +1` rounds).
- The read-only test does not work as root (`chmod` does not stop root). The test runs as the user.
- Exit 1 on SessionEnd and PreCompact: the hooks docs do not say where the stderr line shows for
  these events. The user may not see it.

## Round 2: two waiters on one stale lock

What: the Codex HIGH from the change review (2026-12-03T01:52:32Z). Two waiters that see the same
dead or old lock can both remove it, and the second can remove the lock the first just took.

### Files
- `scripts/st-lock.sh` - a waiter frees a lock only while it holds a guard folder `$lock.reap`
  (`mkdir`, POSIX). Inside the guard it reads the pid and the age again and removes the lock only
  if it is still stale (dead owner, or no pid and older than 1 minute). A lock just taken by another
  waiter has a live pid or a fresh folder, so it stays. Then it removes the guard and tries
  `mkdir "$lock"` again.
  A guard left by a killed waiter: when `$lock.reap` is older than 1 minute, the waiter takes the
  guard one level down (`$lock.reap/reap`, then `$lock.reap/reap/reap` and so on). The holder of
  the deepest guard removes the whole `$lock.reap` tree when it is done. No waiter ever removes a
  guard that a live waiter holds, so there is no new remove race. Each level needs one more killed
  waiter, so a leftover guard never blocks runs forever.
  A waiter that does not get the guard, or finds the lock no longer stale, falls through to the
  normal wait, so the timeout still counts.
  The `ponytail:` line about the race goes away.
- `tests/test_lock.sh` - two new cases, see Tests.

### Tests (written first)
- (l) Three rounds of 6 waiters at the same time on one dead lock. Each run makes `$tmp/in` with
  `mkdir` (else it logs an overlap), sleeps, and removes it. Expect no overlap and 18 runs. Red
  today: the second waiter removes the first waiter's new lock, so two runs overlap or a run is
  lost. The race is timing-bound, so (n) is the case that is red every time.
- (n) A dead lock while another waiter holds a fresh `$lock.reap`: `--timeout 1` exits 75, runs
  nothing, and the lock and the guard stay. Red today: the waiter removes the lock and runs.
- (o) An old empty lock that turns live between the first check and the check inside the guard (a
  fake `find` first on `PATH` writes a live pid after it runs): `--timeout 1` exits 75, runs
  nothing, the lock stays. It is red when the check inside the guard is missing.
- (m) A dead lock plus an old `$lock.reap` guard (`touch -t 202001010000`): the run starts in under
  2 s, and the guard tree is gone after. It guards the killed-waiter case.

### Risks
- A waiter stalled for more than 1 minute between its check and its `rm` inside the guard (for
  example a laptop that sleeps in exactly that line) can remove a lock taken in the meantime. The
  window is one shell line, the same class as the `mkdir`-to-`pid` stall above.
