# Implementation Plan: Worker adopt, autonomous text and no-key push

**Branch**: `stratum-153` | **Date**: 2026-12-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/032-worker-adopt-push/spec.md`, grill answers D180 to D194, plan answers D195 and D196, Inspect answers D197 to D202 and Build and review answers D203 to D210 in [decisions.md](decisions.md), push design D156 in `specs/030-three-issue-run/decisions.md`.

## Summary

Three parts, each on files that exist today:

1. `st-worker.sh adopt` (US1) puts a hand-started or resumed Claude pane on the roster. It checks the pane, the worktree and the files first (D184, D198, D199, D200, D209), then writes only what the other commands look up (D182): the agent name, the tab label, `.stratum/worker`, `.stratum/git-guard.json`, and with `--autonomous` `.stratum/approve/owns` and `session`. It then runs the same lookups as `answer` and `wait` and undoes its work when they miss (D185). It works on a saved machine (D186). The hook puts `adopt` in `RISKY`; the skill and the README put it in the never lists (D187).
2. The `/stratum:st-autonomous on` reply (US2) gets one sentence (D192), in the skill and in the README.
3. The no-key push (US3). `start --autonomous --push` writes `"push": "auto"`, its pane id and the push URL digest (D188, D233). The git guard gives no question for `git push origin <B>` or `git push -u origin <B>` only when the push is the whole command (D197) and is bare, D156 (a), (b) and (c) hold, the shared autonomous test of `hooks/st-approve.py` says yes (D189), the push comes from the worker's own worktree and git config has no push target change (D203 to D205, D210). A `git remote` write asks in a worker session or while the mode is set (D190, D233). The approve hook denies a worker's write of `.stratum/git-guard.json` and lets reads pass (D191). README and the harness model stop saying that every push asks (D194).

Exact strings for every command line, message, reason and doc sentence are in [contracts/interfaces.md](contracts/interfaces.md). Each task cites them.

## Technical Context

**Language/Version**: Bash 5 (`scripts/st-worker.sh`), Python 3 stdlib (hooks), Markdown, LikeC4 DSL.

**Primary Dependencies**: `herdr` CLI (agent list, agent rename, tab rename, pane list, worktree list), `jq`, `git` 2.56, `ssh`. `likec4@1.60.0` through `npx` for `docs/harness/README.md` (checked: `bash tests/test_harness_model.sh rebuild validate` passes with no key).

**Storage**: files only (data-model.md).

**Testing**: `tests/test_st_worker.sh` (fake herdr, git, ssh, gh: lines 14-240), `tests/test_approve_hook.py` and `tests/test_git_guard.py` (real temp git repos), `tests/test_worker_rules.sh`, `tests/test_on_demand.sh`, `tests/test_lane_steps.sh`, `tests/test_state.sh`, `tests/test_harness_model.sh`. All are green before the change (checked 2026-12-11). `python3 -m unittest tests.<file>.<Class>.<test>` works from the repo root.

**Target Platform**: Linux and macOS shells that run Claude Code in herdr panes, local and on saved machines.

**Project Type**: developer harness (Claude Code plugin).

**Performance Goals**: none new. `tests/test_st_worker.sh` takes about 95 s, `tests/test_approve_hook.py` about 70 s.

**Constraints**: Change only the 16 files of the brief plus the feature folder. No new file under `scripts/`, `hooks/`, `skills/`, `agents/`, `procedures/`, `statusline/`, and no new test file. No change to `.claude-plugin/plugin.json`. No push. Tests use fakes only.

**Scale/Scope**: about 120 lines of Bash, 60 lines of Python, 10 doc lines, and tests.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- No `.stratum/constitution.md` exists in this repo (base repo, by the user's earlier decision). No app has an `ORDINANCE.md`. No gate to check.
- `spec.md` has no `Program:` line, so no program decisions file is read.
- Rules of the worker brief: met. Every planned change is in the allowed file list. `agents/st-monitor.md` and `specs/022-worker-monitors/contracts/monitor-agent.md` do not change (D187). `skills/st-status/SKILL.md` does not change (D193). `docs/harness/atlas/data.mjs` does not change (D180).
- Re-check after design: pass. No file outside the list is needed.

## Security notes

Each part touches access rules. None touches secrets, personal data or minors' data.

1. **Approve hook lock (`hooks/st-approve.py`)**: `adopt` joins `RISKY`, so a worker session cannot run it. The new lock on `.stratum/git-guard.json` is condition (c) of D156: without it a worker could set its own `branch` or `push` key. Edit tools are checked by path. A Bash command that names the file fails closed: it passes only when each command is one of nine read tools with no redirect but to `/dev/null`, no `$(`, backtick, heredoc or `<`. Both checks match the name in lower case, so a case change does not get past them on a case-insensitive file system (D201). Limit: this is a text match like the rest of lock 2. A path built at run time, a glob, ANSI-C quoting (`$'...'`, D207), a move of the whole `.stratum` folder, or a script that names the file, written with the Write tool and then run, gets past it (spec Assumptions). Effect of that hole: the worker could push some other non-default branch to `origin`. It still cannot push `main`, `master` or the main checkout's branch, and cannot force, delete, mirror or prune. Autonomous build mode is shown by the autonomous entry and the session file. The same text lock covers both, so through the same hole a worker could write them too. The session file is in the worktree. The entry is in the main checkout, outside the worktree, where Claude Code's own permission check also judges a write (as for D208 and D210). So "no push while autonomous build mode is off" holds only while the text lock and that check both hold. Known limits, not fixed: `remote.origin.pushurl` and `url.<base>.pushInsteadOf` can send the push to another host (D208; the rule needs `CLAUDE_PROJECT_DIR` in the hook env, which the live check W4 confirms); a fake git dir that the worker writes outside its worktree (D210); an ssh drop (exit 255) during `adopt`'s write or undo on a saved machine ends the run with the `stopped:` line, with no undo of the rest, and can leave the worker files.
2. **Git guard (`hooks/st-git-guard.py`)**: the only new allow is for the two bare forms of D189, and only when the push is the whole command (D197): an earlier segment such as `export GIT_CONFIG_*=...;` or a `git() {...}` function could send the push to another host or branch, so any other segment, before or after, gives the question of today. Each input is read again at run time: the file's `push` and `branch`, the HEAD branch, the main checkout's branch, the autonomous entry. Any read failure, or a failed load of `hooks/st-approve.py`, gives the question of today. The `push` key is read from the file only, never from a plugin option (D188). The push must come from the session's own worktree: the git toplevel is `CLAUDE_PROJECT_DIR`, the git dir is outside the toplevel, and the guard file is `<toplevel>/.stratum/git-guard.json` (D204, D210). One `git config` read rejects a `remote.origin.push` key, a `branch.<B>.merge` other than `refs/heads/<B>`, and a true `push.followTags` (D203, D205). Any read error asks. A `git remote` write asks in a worker session or while the mode is set (D190, D233). A hand edit of the shared git config outside the worktree is not seen by the guard: that write prompts, or the classifier judges it (D190).
3. **External service**: the allowed push goes to the `origin` remote (GitHub). No agent approves a push: the approve channel and the push lines of the never lists do not change (FR-012). A live push is checked only after the merge, with the user present (W4).
4. **`st-worker.sh adopt`**: it writes worker files in another worktree and renames herdr names. It refuses the orchestrator's own pane, a pane in the orchestrator's tab and the orchestrator's own folder (D198), the main checkout, a default branch (D199), a worktree of another main checkout (D200), another worker's pane, worktree or branch, and every symlink on its write paths before it writes, and again inside the write. D209 adds a tab with another agent, an empty `HERDR_PANE_ID`, a pane folder that holds this session's folder, and a roster row of another machine. An undo that fails says `Adopt not undone` and names what is left. It sends no key or text to the pane, so it cannot approve anything.

## Project Structure

### Documentation (this feature)

```text
specs/032-worker-adopt-push/
├── spec.md
├── decisions.md
├── plan.md              # this file
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── interfaces.md    # exact command lines, messages, reasons and doc sentences
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-worker.sh                  # adopt command (US1), push key in start (US3)
hooks/st-approve.py                   # autonomous_live() (shared), RISKY + adopt (US1), guard file lock + REASON (US3)
hooks/st-git-guard.py                 # own-branch push rule, git remote rule (US3)
skills/st-worker/SKILL.md             # step 13 and the never list (US1)
skills/st-autonomous/SKILL.md         # on reply (US2)
README.md                             # never list (US1), autonomous line (US2), guard text (US3)
docs/harness/model/skills-tools.c4    # st-worker.sh runs list (US1)
docs/harness/model/hooks.c4           # git guard summary (US3)
docs/harness/README.md                # made again by likec4 export markdown
tests/test_st_worker.sh               # adopt and push key cases, fake agent rename
tests/test_approve_hook.py            # autonomous_live, adopt row, guard file lock
tests/test_git_guard.py               # WorkerPushTest class
tests/test_worker_rules.sh            # W5, W15, AU12, AU13, push and c4 pins
tests/test_on_demand.sh               # adopt command pin
```

**Structure Decision**: single project. Every change goes into a file that exists. The `adopt` code is one new `case` branch of `scripts/st-worker.sh` that reuses `look`, `find_worker`, `pick`, `marked`, `owns`, `chkowns`, `rx`, `quote` and `worker`. The remote autonomous entry line of `start` moves into one helper that `start` and `adopt` both call. The worker guard JSON of `start` (:402-403) moves into one function, `guardjson`, that `start` and `adopt` both call.

## Design

### US1: `adopt` in `scripts/st-worker.sh`

Line numbers are of commit `ef4583b`.

1. Usage line (:3) gets the adopt form. The command case (:24) gets `adopt`. The option parse (:32-71) gets `adopt --autonomous`, `adopt --pane`, `adopt --roster`, `adopt --task`; `--machine` is taken by the general row. The required check (:72-80) needs `--pane` and `--roster`, and `--task` exactly when `--autonomous` is given. The pane id must match `^[A-Za-z0-9][A-Za-z0-9:_-]{0,63}$`, else usage (exit 2).
2. The worker block (:88-95) runs for `adopt` always (worker worktree refusal). Its autonomous-entry test runs for `adopt` only with `--autonomous`.
3. The task-file check (:100) runs for `adopt --autonomous`. The roster parse (:112-127) runs for `start` and `adopt`; the lane check stays `start` only. For `adopt --machine --autonomous` the row needs the fifth field, which becomes `repo`. A row whose machine is not the `--machine` value refuses (A25, D209).
4. The new `adopt)` branch, in this order. Every refusal comes before the first write.
   1. Own pane: local only, `--pane` equal to `HERDR_PANE_ID`; an empty `HERDR_PANE_ID` refuses (A23). The run must be inside a git repo (A26).
   2. With `--autonomous`: `sha=$(git rev-parse -q --verify "refs/heads/<row branch>" || git rev-parse HEAD)`, then `chkowns`.
   3. `h agent list`: the entry with this `pane_id` must have `agent` `claude`. Its name is `.name // ""` (the live list gives `null`). A name that starts with `worker-` and is not `N` refuses. Another entry with name `N` refuses. Another agent in the pane's tab refuses (A22, D209).
   4. `h tab list`: the pane's tab (from the agent entry) with a `worker-` label other than `N` refuses. Another tab labelled `N` refuses.
   5. `h pane list --workspace <ws>`: the first pane of the tab must be this pane. Its `cwd` is `C`. Local only: no other pane of the tab is `HERDR_PANE_ID` (A18), and `C` is not `git rev-parse --show-toplevel` of the run (A19), nor a parent of that toplevel or of `CLAUDE_PROJECT_DIR` (A24, D209).
   6. `h worktree list --cwd C`. The first entry with `is_linked_worktree == false` is the main checkout. Refuse a row branch of `main`, `master` or that entry's branch (A20). Local: refuse when that entry's path is not `MAIN` (:91). Saved machine with `--autonomous`: refuse when it is not the row's repo path, made absolute with `rsh "cd <path> && pwd -P"` (A21). No such entry counts as a mismatch for A21. Then an entry with `path == C`, `is_linked_worktree == true` and `branch ==` the row branch, else refuse (A13).
   7. File checks through `rx` (local and remote): no symlink at `.stratum`, `.stratum/worker`, `.stratum/git-guard.json`, `.stratum/approve`, `.stratum/approve/owns`, `.stratum/approve/session`. A `.stratum/worker` that holds another id refuses. A `.stratum/git-guard.json` whose `branch` is another branch refuses.
   8. Writes. With `--machine --autonomous`: the remote autonomous entry, through the helper that `start` uses. Then one `rx` string, which starts with the A14 symlink check again (D209): make `.stratum`, remove `.stratum/approve`, write the guard file `G`, write `.stratum/worker`, and with `--autonomous` make `.stratum/approve` with `owns` and `session` (built with `printf %q` as `start` does at :458-468). `G` comes from `guardjson <row branch>`: the main checkout's file with `commit: auto`, `branch: <row branch>` and no `push`, `pane` or `url` key (D183).
   - `guardjson <branch>` (new function, made in T005): read `<git rev-parse --show-toplevel>/.stratum/git-guard.json` of the orchestrator's folder, as `start` does today; use `{}` when that file is missing or empty; apply `.commit="auto" | .branch=$b | del(.push, .pane, .url)`; set `G` in the main shell. Bad JSON: `stop "cannot read <file>"`, as `start` does today. `adopt` calls it at the end of step 7, before the first write of step 8, so a bad main file refuses with no write (C1.2 A17). T005 makes `start` call it in place of :402-403, so `start` keeps its output for S1, S1b, S1c and S10 and also drops a copied `push`, `pane` or `url` key. T019 (US3) adds the `push: auto` part, which only `start --push` sets (D233).
   9. Renames, each only when the old value differs: `agent rename <pane> worker-<id>`, `tab rename <tab> worker-<id>`. Raw calls, not `h`, so a failure reaches the undo.
   10. Check (D185): `v=$(look && find_worker && printf '%s\t%s\t%s' "$PANE" "$WT" "$BR")` in a subshell, so `stop` and `fail` inside end only the subshell. `v` must be `<pane>\t<C>\t<row branch>`.
   11. Undo on any failure in 8 to 10: rename the agent back (old name, or `--clear` when it had none) and the tab back to its old label, each only when step 9 renamed it; remove `.stratum/worker`, `.stratum/git-guard.json` and `.stratum/approve`, as `close` does. If the undo fails, the line is `Adopt not undone` and names what is left (D209). The remote autonomous entry stays (as with `start`); `autonomous-off` removes it.
   12. Success: set `TAB`, `PANE`, `BR`, `WT` and print the `worker` line (:151). Exit 0.

### US1: hook, skill, docs

- `hooks/st-approve.py:17`: add `"adopt"` to `RISKY`. `MONITOR_SUBS` (:57) does not change.
- `skills/st-worker/SKILL.md`: line 45 list ends `` `followup`, `watch` or `adopt` ``. New step 13 after step 12 (text in contracts). The step number 13 keeps the K22 check (`sed -n '/^12\. /,$p'`) true.
- `README.md:311`: the same list change. `docs/harness/model/skills-tools.c4:160`: `adopt` in the runs list.

### US2: reply text

- `skills/st-autonomous/SKILL.md:12`: the on reply of D192. Step 2 stays one line.
- `README.md:120`: the same sentence at the end of the line.

### US3: no-key push

1. `scripts/st-worker.sh`: `guardjson` gets a second argument. `start` passes `$apush`; when it is not empty the filter also sets `.push="auto"`. `adopt` passes none. The `--push` option (`apush`), its refusal (:87) and the `pane` and `url` block (:458, `$apush`) also change (D233). Brief rule 4 (:383) gets the sentence of contracts 5.5 (D202), so the push that /stratum:st-pr runs is the whole command (D197). No other line of `start` changes.
2. `hooks/st-approve.py`: new `autonomous_live(root)` holds the test of `request()` :293-306 and returns a bool. `request()` calls it. This is the first US3 phase (Phase 6), so US1 and US2 do not wait for it.
3. `hooks/st-approve.py` lock 2: the guard-file lock of contracts section 3 (lower-case match, D201) and the new `REASON`.
4. `hooks/st-git-guard.py`:
   - Load: bind `autonomous_live` and `worker_session` from the module in the same `try` as `unjudgeable` (:46-53). On a load error they are `None`.
   - The main loop (:435-440) gets `segs = list(segments(text))` for each text and calls `check(seg, only=len(segs) == 1)`. `only` is a new keyword argument, default false, so the `ValueError` fallback call `check(seg, True)` (:483) never frees a push (D197).
   - `check()` (:400-433) passes `bare = only and i == 0 and seg[0] == "git" and seg[1:2] == [sub]` to `judge()` as a new last argument.
   - `judge()` push branch (:289-297): after the delete and force checks, `return None, ""` when `bare`, not `elsewhere`, and `own_push(args, gitdir)` holds. Else the ask of today.
   - `own_push(args, gitdir)`: the rule of contracts 2.1, items 3 to 10: the toplevel equals `CLAUDE_PROJECT_DIR`, the git dir is outside the toplevel (D210), one `git config` read (D203, D205), the main checkout's branch and `autonomous_live`. The config read calls `subprocess.run` with a 5 s timeout, and a failed read returns false. The other reads use the guard's own `git()` helper. An empty answer counts as a failure.
   - `judge()` gets a `remote` branch for D190 and D233 before the `alias.*` check: `worker_session(gitdir)` (`None` after a load error), `worker_session` of the hook's working folder, or the push mode in a guard file asks.

## Complexity Tracking

None. No constitution violation.

## Validate

Date: 2026-12-11. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | bash 5.3.20, Python 3.14.10, git 2.56.1, jq 1.8.2, herdr 0.9.5 (`agent rename <TARGET> <NAME>\|--clear`, `tab rename` present), node v24.14.1, npx with likec4 1.60.0 in the cache. Full suite exits 0 at 667f0fc (382 s). Round 2 changed only files in this folder. `python3 -m unittest tests.<file>.<Class>.<test>` runs from the repo root. |
| 2. Test coverage per requirement | CONCERN | F12, F13 (both LOW). Round 1 F4, F10, F11: fixed (contracts/interfaces.md:274, :275, :280). |
| 3. Breaking changes | PASS | Round 1 F1: fixed. The check function of `tests/test_pin_unique.sh`, run on AD1, AU12, AU12a and `#153 adopt` against the contract text, exits 0, and each phrase is on one line. PU4, PU5 and C4B are in `README.md` and `docs/`, where the 5-word rule does not apply. The new `hooks.c4` summary has 194 characters and 2 sentences. |
| 4. Security and privacy | PASS | Round 1 F2, F3, F6, F7, F8: fixed (D197 to D201). Each of the six D197 cases of C8 test 3 gives exactly `("ask", "git push sends commits to the remote.")` on the current guard, and `segments()` splits each into two or more segments, so `only` is false after the build. A18 to A21 can be tested with the fakes. |

This is round 2 of Inspect. F1 to F11 are from round 1 and are fixed. The new findings are below.

F12. contracts/interfaces.md:280 (rows A3 and A8). Both rows use `--autonomous`. The worker block (with A2) runs before the task-file check and `chkowns`. Without `autoset "$sid"` and `CLAUDE_CODE_SESSION_ID="$sid"`, both rows get the A2 line and not A3 or A8. -> In the A3 and A8 rows, say that they run with `autoset "$sid"` and `CLAUDE_CODE_SESSION_ID="$sid"`, as the `--autonomous` row does. Goes to st-plan.

F13. contracts/interfaces.md:47-48, :280, plan.md:108. A20 and A21 read "the entry with `is_linked_worktree == false`" as if there is only one. The A13 row ("worktree entry `is_linked_worktree:false`") makes a second such entry, after the `$repo` entry that `adoptset` sets. Code that takes the last such entry reads the adopted folder. A20 then refuses first, because that branch is the row branch, and the row fails for correct code. -> Write "the first entry with `is_linked_worktree == false`" in A20, A21 and plan.md:108. Goes to st-plan.
