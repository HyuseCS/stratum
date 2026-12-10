# Research: Three-issue run

## Sources

- `research/worker-run-facts.md`, Round 1 (Q1 to Q7, ways K1 to K6). Cited below as WRF.
- Code read for this plan: `scripts/st-worker.sh` (usage `:3`, `goalp` `:128-131`, `owns` and `chkowns` `:329-339`, `brief` `:369-389`, `start` `:392-493`, `followup` `:514-540`), `hooks/st-git-guard.py:261-297`, `hooks/st-approve.py:10-60`, `skills/st-worker/SKILL.md`, `agents/st-monitor.md`, `skills/st-pr/SKILL.md`, `skills/st-advisor/SKILL.md`, `skills/st-full/SKILL.md`, `skills/st-define/SKILL.md:12-60`, `procedures/specify.md:33-42`, `skills/st-close/SKILL.md:64-72`, `.github/workflows/ci.yml`.
- `decisions.md` D135 to D156. The Codex plan review (C1 to C3) and the advisor review (A1 to A7) of 2026-12-11, given by the orchestrator. `report.md` (triage of 2026-12-10, untracked, read only).
- Local facts, 2026-12-11: Claude Code 2.1.337. `~/.claude/settings.json` has `modelSettings."claude-opus-5-5".effortLevel` = `xhigh`. `.stratum/models.json` has no `st-worker` key. `.stratum/autonomous/` does not exist yet. No folder `/home/hyuse/Desktop/stratum-*` and no branch with 140, 143 or 153 in its name exists. Claude Code transcripts (`~/.claude/projects/<slug>/*.jsonl`) hold `"model":"<id>"` and `"output_config":{"effort":"<level>"}`.

## Decisions

### R1. Doc commits: way K1, proved on the #140 worker

- Decision: Use K1 (WRF Q1 1k). Change no harness file. A plain `git add <paths> && git commit -m ... -m ...` on the worker's own branch gets no guard decision (`hooks/st-git-guard.py:279-283`), so the auto-mode classifier decides it, and the approve channel and the `Owns:` list are not read. The first doc commit of the #140 worker is the live probe (FR-018). "Passed" is the `probe` check of `contracts/check-commands.md` and no `needs you` report for a commit from the monitor before that commit.
- Rationale: K2 to K6 each need a harness change, a key from the user, or a split of the Full lane (WRF Q1 1k). Only K1 can give 0 keys in this run.
- Fallback when a dialog shows: none of K2 to K5 gives a commit with no key and no harness change while the user is away. So the fallback is spec scenario 1.4: the #140 pane stays at the dialog, the #153 worker does not start, and both go on the "Needs the user" list. FR-018 settles this.
- Alternatives considered: K2 (stub folders on main) breaks Define (WRF 1e, 1f). K3 needs a lane split per round. K4 goes against the lane commit steps. K5 asks in the orchestrator session. K6 is a harness change, out of scope of 030.

### R2. Spec folder number

- Decision: The task text tells the worker to make `specs/<NNN>-<short-name>/` with 031, 032 or 033 in place of the next free number. Nothing is made on main.
- Rationale: Each worktree starts at the base commit, where the next free number is 031 for all three. The phase hook finds a folder that is new since Define started (`hooks/st-phase.py:150-155`), so a folder that the worker makes is found. Define must start with a non-empty description: with none, it is a redo on `HEAD:.stratum/state.json` (`specs/009-design-lane`, WRF 1g). The task text says this.

### R3. Branch names

- Decision: `stratum-140_140` (`--issue 140 --issue-task`, id `140`), `stratum-153`, `stratum-143`. The `fresh` check runs before each start.
- Rationale: `stratum-140` has the merged PR #154, and `skills/st-pr/SKILL.md:18-21` has no step for a merged PR (WRF Q2).

### R4. Owns lists

- Decision: The `Owns:` lines of `workers/140.md` and `workers/153.md`. They hold code, test and doc files only. A worker's own spec folder is not in its list (its folder is not in the base commit) and is allowed by rule R1 of the task text.
- Rationale: `chkowns` refuses a path whose folder is not in the base commit (`scripts/st-worker.sh:336-337`). With K1, the list is a rule for the worker and the input of the FR-002 check, not a commit gate.
- Shared files: none between #140 and #153. `docs/harness/atlas/data.mjs:169-170` speaks of pushes, and the #140 worker owns it, so the #153 worker does not change it: it goes on the list as "waits for the #140 merge".

### R5. Test command of a worker

- Decision: The CI loop in one line (`contracts/worker-task-text.md`). D151 says the round ends at "full test green".
- Rationale: A targeted command misses pins in other test files. The CI loop is what the PR needs later.
- Risk: two workers run the full suite at the same time. Three test files hold `/tmp/` text (`tests/test_git_guard.py`, `tests/test_shell_writes.sh`, `tests/test_st_worker.sh`). By reading, these are command strings under test, not shared files. The suite was not run for this plan.

### R6. Gate answers

- Decision: The task text pre-answers each question of the Full lane in round 1: the grill, the spec gate, the Plan and Inspect decisions, the build gate, and the Close gate (no push). The PR gate moves to the PR round.
- Rationale: SC-002 asks for 0 keys for worker lane gates while the user is away. D146 names only open decisions, the build and the PR gate. `agents/st-monitor.md:49` sends every lane gate to the orchestrator, and the classifier blocks the orchestrator's key on a lane gate (WRF, and the 2026-12-09 runs).
- This extends the D146 sentence. Answered as OD1 = A (D153). The briefs add that a Recommended option never accepts a real HIGH or CRITICAL finding, also at a round limit.

### R7. Atlas files of #140

- Decision: Edit `data.mjs`, `SYSTEM.md` and `atlas.html` by hand. Do not run `META.buildCmd`.
- Rationale: The rebuild copies files from `~/.claude/skills/system-atlas` (`docs/harness/atlas/data.mjs:6`). A path with `.claude` is on the never list (`hooks/st-approve.py:37`), so a dialog for it is the user's.

### R8. Model and effort check (D150)

- Decision: Check the worker's transcript, not its pane: the `model` check of `contracts/check-commands.md`.
- Rationale: While a monitor runs, the orchestrator reads no pane text of that worker (`skills/st-worker/SKILL.md:27`). The transcript holds the model id and the effort.

### R9. #153 P2 live test (D143)

- Decision: "Passed" means both halves show in this conversation, on a probe worker in a scratch git repo (not this repo):
  1. With no allow rule, the orchestrator's `st-worker.sh answer <probe> --screen <hash> --keys 1` for a lane-gate question in the probe pane is blocked by the classifier.
  2. After the user adds `Bash(bash /home/hyuse/Desktop/stratum/scripts/st-worker.sh answer:*)` to `permissions.allow`, the same call for a second, same question runs with no block, and the probe pane shows the answer.
  Half 1 with no block means the rule changes nothing: not passed. A half that cannot run: not passed.
- Rationale: A test that cannot fail proves nothing. The orchestrator may not write a permission rule (issue #153 text, the classifier). `HEAD:README.md:311` says "Never put `st-worker.sh` on a permission allow list", so P2 also goes against a rule of the repo.
- Default: the user is away, so the test cannot run before the #153 start, and P2 is not built (spec edge case). Answered as OD2 = B (D154).

### R10. Push and review while the user is away (D151)

- Decision: No push at night. Round 1 ends at green tests, a commit and `result.md`. The orchestrator runs `/stratum:st-advisor <base>` in the plain form in each worker worktree, where `<base>` is the base commit of the run. Real findings go back with `st-worker.sh followup`. The PR, the main push and the merges are tasks with the state `waits for the user`.
- Rationale: Every push asks (`hooks/st-git-guard.py:297`), and no agent may give that key (`skills/st-worker/SKILL.md:45`). `scripts/st-advisor.sh review` takes a base ref and does not refuse a worktree with untracked `brief.md` and `result.md`.
- Review record: `scripts/st-advisor.sh:130-134` writes it to `<main checkout>/.stratum/advisor/branch/<branch>.md`, so for each worker it is in `/home/hyuse/Desktop/stratum/.stratum/advisor/branch/`, not in the worktree. Each round adds a header `## <point> | <time> | sha256 <hash> | <verdict>` and one `- [<severity>] <location>: ...` line per finding (`:287-322`). `check review` reads it, so a review task can fail.
- PR order (Codex plan review C1): the #153 PR opens only after the #140 merge, in one round that takes main, runs the tests and runs st-pr. The #143 PR does the same after the #153 merge. This saves one push key and one CI wait per later PR.

### R13. Push design for #153 (D155, changed by D156)

- Decision: The #153 brief states the D156 design as decided, with no grill on it: a push mode in the worker's `.stratum/git-guard.json`, written by `start --autonomous` next to its commit mode (`scripts/st-worker.sh:402-403`). The guard gives no `ask` only for `git push origin <own branch>` and `git push -u origin <own branch>`, and only when (a) the worktree's session has a live autonomous entry (`hooks/st-approve.py:296-306`), (b) the branch is the file's branch, the HEAD branch and not the default branch, and (c) a worker cannot write `.stratum/git-guard.json`. Today's rule holds for every other case, each pinned by a test. Tests use the suite's fakes only.
- Rationale: A worker that grills itself would decide a security design alone (advisor review). The approve channel stays out, so no agent approves a push. Inspect F1: the lock (`hooks/st-approve.py:110-111`) does not cover `.stratum/git-guard.json`, so D155 trusted a file the worker can change. The guard removes only its own `ask`: the classifier still judges each push, so a live push check waits for the user (W4).

### R11. Main during the run

- Decision: One commit on main before the first start holds the 030 docs (D149). After it, the orchestrator edits `tasks.md` and `decisions.md` with no commit, until the user is back. Then it commits them and pushes main once with the user's key, before the first PR.
- Rationale: A local main commit after the push makes `git pull` after a GitHub merge a merge commit. One commit before the main push keeps `git pull --ff-only` possible.

### R12. The D149 suite run

- Decision: Run the CI loop once in a clone of `HEAD` (`git clone -q --no-local /home/hyuse/Desktop/stratum <scratchpad>/head-check`), after the base commit and before the first start. It is an operator check that gates the first `start`.
- Rationale: The main checkout has the uncommitted `README.md` of another session, and README text is pinned by tests. A clone tests what the workers get. A clone needs no `git worktree remove` later.
