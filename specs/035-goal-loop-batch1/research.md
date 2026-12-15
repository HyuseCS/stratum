# Research: 035 goal loop batch 1

No `research/` folder and no st-research file. Facts below were read in this checkout on 2026-12-14.

## Sources

- `spec.md`, `decisions.md` (G1 to G14) of this feature.
- Code: `scripts/st-worker.sh`, `hooks/st-models.py`, `hooks/st-approve.py`, `skills/st-close/SKILL.md`, `skills/st-worker/SKILL.md`, `skills/st-model/SKILL.md`, `skills/st-status/SKILL.md`, `README.md`.
- Tests: `tests/test_st_worker.sh`, `tests/test_model_hook.py`, `tests/test_shortcuts.sh`, `tests/test_worker_rules.sh`, `tests/test_on_demand.sh`.
- Installed tools: git 2.56.1, Claude Code 2.1.337 (`/opt/claude-code/bin/claude`).

## Decisions

### R1. Symlink parent in the base commit

- Decision: for each parent prefix of the Owns path (for `a/b/c.ts`: `a`, then `a/b`), run one `git --literal-pathspecs ls-tree --full-tree "$sha" -- <prefix>`. A line that starts with `120000 ` means that parent is a symlink: refuse. A call that fails refuses with `Owns path <p>: cannot read the base commit.` (C3). A path with no `/` has no prefix and skips the call.
- Rationale: probe in a scratch repo with `lnk -> src`: `git --literal-pathspecs ls-tree <tree> -- lnk lnk/a apps apps/crm` printed only `120000 blob ... lnk` and exit 0. That probe did not show a symlink beside a valid parent. Review finding F1 (HIGH) of commit 79b30d0 showed that one call with several prefixes also listed sibling symlinks and refused valid paths, so the build checks each prefix alone. A prefix that is not in the tree (a new folder) prints nothing, so FR-004 holds. Checking only `dirname` misses `lnk/sub/a.py`, because `lnk/sub` is not in the tree at all. `--literal-pathspecs` stops a `:` prefix from being read as pathspec magic.
- Alternatives: `git cat-file -e "$sha:$d"` (the base check before this feature; cannot see the mode), `git ls-tree -r` (lists the whole tree), one call with all prefixes (refuses valid paths, see Rationale).

### R2. Symlink parent in the worktree

- Decision (G9): a small function `chklinks`, apart from `chkowns`, works over the `O` that `chkowns` already parsed. It runs one `rx` per Owns path that has a parent: `[ ! -L <WT>/<prefix> ]` for each prefix, quoted with `printf %q` into a local variable. `chkowns` keeps the path rules, the deny list and the base-commit `ls-tree` check.
- Rationale: `rx` runs locally (`bash -c`) or over ssh (`rsh`), so one form covers both machines. `chklinks` must not call `quote()`: `quote()` sets the global `Q`, and `followup` uses `Q` (set by `find_worker`) after these checks to write the round brief and the owns file. A separate function keeps `adopt` from running the path rules and the `ls-tree` twice.
- Alternatives: the worktree check inside `chkowns`, skipped while `WT` is empty (`adopt` would call `chkowns` twice), one ssh call for all paths (cannot name the path in the refusal line without parsing output).

### R3. Where `adopt` and `followup` check the worktree

- Decision: keep the first `chkowns` in `adopt` (under `if [ -n "$auto" ]`, before `h agent list`), and add `[ -z "$auto" ] || chklinks` right after `rx "$L" || fail "$(head -1 "$e")"`, the `.stratum` symlink loop. `followup` calls `chklinks` right after its `chkowns`.
- Rationale: in `adopt`, `WT` is known only after `WT=${fp#*$'\t'}`. The `rx "$L"` loop is the adopt folder check of G4, and nothing is written before `autoentry` and the `rx "$L && mkdir -p ..."` write further down. In `followup`, `find_worker` sets `WT` before `chkowns`.

### R4. Overlap check placement at `start`

- Decision: put the overlap loop in `start` after `path="$(dirname "$repo")/$B"` and before `[ -z "$auto" ] || [ -z "$m" ] || autoentry`.
- Rationale: `--repo ~/x` on a saved machine is made absolute only by the `rsh "cd $Q && pwd"` block after `h tab list`. `autoentry` writes `.stratum/autonomous` on the machine and the `git worktree add` comes next, so this is the last point before anything is made. `h tab list` is a read.
- Row rules (G10): `R` holds 4 fields per row (name, machine, branch, task). Skip the row whose name is `$N`. Find each other row's worktree by its branch, not by `<repo parent>/<branch>`: in `git worktree list --porcelain`, take the `worktree <path>` line of the entry whose `branch` line is `refs/heads/<branch>`. Row machine equal to `${m:-local}`: list with `rx "git -C <repo> worktree list --porcelain"`, read the owns file with `rx "[ ! -f F ] || cat -- F"`. Row machine `local` while `m` is set: list with `git -C "$MAIN" worktree list --porcelain` and read the file directly (`MAIN` is set for every `--autonomous` run at `scripts/st-worker.sh:98`). Each machine is listed at most once. Any other row: skip, with a `ponytail:` marker. No entry for the branch, or no owns file: not live (G5). Each Owns path is matched as a whole line (`grep -qxF -- "$p"`). The roster parser checks only the field count and the `worker-*` name, so the branch field is not trusted, and the listed path is data too: every path is quoted with `printf %q` before it goes into an `rx` string. A failed list refuses with `Cannot list the worktrees on <machine>.` (row B17). A failed read refuses with `Cannot read the Owns list of <worker>.` (row B16). On both, ssh exit 255 still stops through `rsh`.
- Why by branch: a worktree made by hand, or by `st-worktree.sh` with a naming rule, need not sit at `<repo parent>/<branch>`. The roster names the branch, and git knows where that branch is checked out.
- Test stubs (G10): the `git` stub in `tests/test_st_worker.sh` fakes only `fetch`, `-C <d> worktree add -q -b`, `-C <d> worktree remove`, `remote get-url` and `-C <d> branch -D`, and ends with `exec "$STUB_REAL_GIT" "$@"`, so `worktree list` reaches the real git. The `ssh` stub with `STUB_SSH_EXEC=1` runs `bash -c "$c"` under the same PATH. A worktree made by the stubbed `start` is a plain folder that real git does not list, so the overlap rows add real worktrees with the real git in the test body (the test body runs git without the stub folder on PATH, as the ADP20 rows do). Their folder names hold a space and a literal `$`, so a missing `printf %q` fails a row. For the local list failure, the stub gets one `STUB_GIT_FAIL=list` case; the script's other `worktree list` calls go to herdr, not git. The base-commit read failure (B10d) uses `STUB_GIT_FAIL=lstree`, which fails `ls-tree`. The branch line is matched with an exact string compare in bash, not with `awk -v`, which reads backslash escapes.
- Alternatives: before `h tab list` (the `~` path is not resolved yet), at `chkowns` (also runs for `adopt` and `followup`, which FR-007 does not ask for).

### R5. Models hook warning

- Decision: print `systemMessage` at the top level of the hook's JSON, next to `hookSpecificOutput` when the called agent has an entry, alone when it has none.
- Rationale: the hook output schema in Claude Code 2.1.337 has `systemMessage: ...describe("Warning message shown to the user").optional()` beside `continue`, `suppressOutput`, `stopReason` and `decision` (strings in `/opt/claude-code/bin/claude`). The same binary caps `systemMessage` at 4000 characters, so the 10-line cap in `text()`, which `deny()` and the warning both call, stays (`test_warn_many_problems_capped` keeps the length bound).
- Split: `problems()` is called twice, once with only the called agent's key and once with every other key. The `test_entry_sets_only_model_and_effort` test patches `problems` with a one-argument lambda that returns a list, so `problems` keeps its signature. On a deny, the other keys' problems still go out as a `systemMessage` next to `hookSpecificOutput` (G14), so a whole-file check as `stratum:st-inspect` sees every problem.

### R6. Headless test stub

- Decision: the S-P2 test task changes the `claude` stub in `tests/test_st_worker.sh` from `sed -E 's/.*; read (.*) first and follow it$/\1/'` to `sed -E 's/.*[;:] read (.*) first and follow it\.?$/\1/'`, which matches the old and the new prompt.
- Rationale: the stub finds the brief path in the prompt. The new prompt has `: read` and ends with a period, so with the old pattern `brief.path` holds the whole prompt and M5 and M6 fail for the wrong reason. With a pattern that matches both forms, M5 and M6 stay green before the build, and only the H1 argv and brief-facts rows are red.

### R7. Close routine row

- Decision: text only, in `skills/st-close/SKILL.md` step 6 (G7). `scripts/st-shortcuts.sh` and `agents/st-close.md` step 4 stay. `skills/st-fast/SKILL.md` step 8 says to handle rows "as in" the st-close Shortcuts step, so Fast follows the new rule. G8 still lists `skills/st-fast/SKILL.md:34` for the orchestrator, who decides whether that line needs a change.

### R8. Callers of the hook as a whole-file check

- Fact: `skills/st-model/SKILL.md` step 6 and `skills/st-status/SKILL.md` step 7 run the hook as `stratum:st-inspect` to check the whole file. After S-P5, a bad entry for another agent prints a `systemMessage`, not a deny, so st-model says "Applies on the next start." with no warning, and st-status says agents "will not start" when only the agent of the bad entry will not.
- Decision (G12): fix both in this feature with the C7 text, pins first in `tests/test_model_files.sh` (T007, T008). Both files are outside the brief's Owns: the orchestrator approves that commit.
- Alternatives: leave them for the Open line with the G8 docs (the regression would ship with S-P5).
