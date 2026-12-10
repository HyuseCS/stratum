# Implementation Plan: Three-issue run

**Branch**: `main` (030 changes no harness code) | **Date**: 2026-12-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/030-three-issue-run/spec.md`

## Summary

The orchestrator session on `main` runs two pane workers at night: #140 (C1, Q-N1) and #153 (P1 `adopt`, P3, and the no-key push of D151 with the design of D155). Each runs `/stratum:st-full` in its own worktree from its brief (`workers/140.md`, `workers/153.md`). The gate answers are in the brief (D153). Each round ends at green tests and a commit. No push at night (D151). The orchestrator reviews each branch with `/stratum:st-advisor` on the local range and sends real findings back with `followup`. The #143 grill, the #143 worker, the pushes, the PRs and the merges wait for the user. Doc commits use way K1 (no harness change), proved on the #140 worker alone before #153 starts (FR-018). `tasks.md` is the live task list.

## Technical Context

**Language/Version**: Bash 5 and Markdown for the run files. The workers change Bash, Python 3.14 and Markdown files of the harness.

**Primary Dependencies**: `scripts/st-worker.sh`, `stratum:st-monitor`, `/stratum:st-advisor` (Codex, `.stratum/advisor.json` mode `codex`), herdr, `gh`, Claude Code 2.1.337 in auto mode.

**Storage**: Files in `specs/030-three-issue-run/`, git branches, worker worktrees in `/home/hyuse/Desktop/`, review records in `/home/hyuse/Desktop/stratum/.stratum/advisor/branch/`.

**Testing**: `bash specs/030-three-issue-run/check <name>` (`contracts/check-commands.md`). Workers: the CI loop in one line (`contracts/worker-task-text.md`).

**Target Platform**: This Linux machine. All workers are local.

**Project Type**: Run of a Claude Code plugin on its own repo.

**Performance Goals**: The #140 and #153 rounds and their reviews end while the user sleeps.

**Constraints**: No push and no merge at night (D151). No change on main outside `specs/030-three-issue-run/`. No staging of `README.md`, `docs/harness-audit.md`, `docs/workflow-architecture.svg` or `report.md` in the main checkout. The `/goal` text is 4000 characters or fewer.

**Scale/Scope**: 3 workers, 2 at night. 47 tasks.

## Constitution Check

`.stratum/constitution.md` does not exist (this is the base repo). No app ordinance applies. The feature has no `Program:` line.

Rules that apply in place of a constitution:

- `skills/st-worker/SKILL.md`: the orchestrator runs only `scripts/st-worker.sh`, git and review skills for workers; never approves a push; never writes `brief.md`, `result.md` or `.stratum/approve/owns`; never turns autonomous mode on (FR-015). The plan keeps each.
- `HEAD:README.md:311`: "Never put `st-worker.sh` on a permission allow list". P2 of #153 goes against it, so P2 is not built (D154).
- The user's rules: no push without the user (D151 keeps this), commit with exact paths, no AI attribution.

Result: pass. Re-checked after the design: pass.

## Project Structure

### Documentation (this feature)

```text
specs/030-three-issue-run/
├── spec.md, decisions.md, checklists/, research/   (Define)
├── plan.md, research.md, data-model.md, quickstart.md, tasks.md
├── contracts/
│   ├── orchestrator-goal.txt      the /goal text the user typed
│   ├── worker-task-text.md        parse rules, start options, round-1 form, later round forms
│   └── check-commands.md          the checks of the run
├── check                          Bash checks (written in T001)
├── roster.tsv                     worker roster (T005)
└── workers/
    ├── 140.md, 153.md             round-1 briefs, written by the plan (checked in T003, T004)
    ├── 143.md                     written after the grill (T036)
    └── <id>-fix<n>.md, <id>-pr.md, <id>-main-pr.md   later rounds
```

### Source Code

No source file of the repo changes in 030. The workers change files on their own branches:

```text
stratum-140_140  docs/harness/atlas/{data.mjs,SYSTEM.md,atlas.html}, tests/test_harness_model.sh, specs/031-*/
stratum-153      scripts/st-worker.sh, hooks/{st-approve.py,st-git-guard.py}, skills/{st-worker,st-autonomous}/SKILL.md,
                 agents/st-monitor.md, specs/022-worker-monitors/contracts/monitor-agent.md, README.md,
                 docs/harness/model/{skills-tools.c4,hooks.c4}, docs/harness/README.md, tests/..., specs/032-*/
stratum-143      after the grill, specs/033-*/
```

**Structure Decision**: Run files in the feature folder. One worker per issue, one branch and one worktree each.

The #153 Owns list was checked against D155. The push design needs `scripts/st-worker.sh`, `hooks/st-git-guard.py`, their tests, `README.md` and `docs/harness/model/hooks.c4` with `docs/harness/README.md`. `hooks/st-approve.py`, `tests/test_approve_hook.py`, `agents/st-monitor.md` with its contract copy, `skills/st-worker/SKILL.md`, `tests/test_on_demand.sh` and `docs/harness/model/skills-tools.c4` stay for P1 (`adopt` reaches `RISKY`, `MONITOR_SUBS` and the command lists). `skills/st-autonomous/SKILL.md` and `tests/test_worker_rules.sh` stay for P3. No path was dropped.

## Run flow

1. Before the user sleeps: T001 to T007. The user turned on autonomous mode and typed the goal (T007 done).
2. Base: T008 commits the 030 docs on main. T009 runs the full suite on a clone of `HEAD` (gate G1 for T011).
3. #140 alone: start (T011), the full suite in its worktree (gate G3, T012), model check (T013), doc-commit probe (T014).
4. #153: starts only when T012, T013 and T014 are green (T015), then G3 in its worktree (T016). A red T014: #153 does not start, and both go to "Needs the user".
5. Both build. The orchestrator updates `tasks.md` at each worker event (`data-model.md`).
6. Review per branch: round 1, one fix round, at most one confirming round (T022 to T025). `check review` reads the review record.
7. Night end (T026): the orchestrator shows `tasks.md`, the "Needs the user" list and the list of decisions it took (D152). The goal ends.
8. User back: main push, then the #140 PR round. After the #140 merge, one #153 round takes main, runs the tests and opens its PR. #143 grill and worker; its PR round takes main after the #153 merge. Merge order #140, #153, #143. Then version bump, autonomous off, effort back to `high`.

## Security notes

- S1. Access and approvals: workers start with `--autonomous`. The approve channel approves only small, safe requests (`skills/st-worker/SKILL.md:42-45`). K1 means doc and code commits on the worker's own branch are not checked against the Owns list at commit time. The check is `check branch` at review time (T019, T020, T039), as `HEAD:README.md:311` says.
- S2. Push: no push at night. The #153 worker builds the no-key push of D155: a push mode in the worker's `.stratum/git-guard.json`, and no `ask` only for a plain push of the worker's own branch to `origin`. Force, delete, mirror, prune, another branch, another refspec and another remote keep the rule of today, each pinned by a test. The approve channel and the never lists do not change, so no agent approves a push. It takes effect only after the user merges it. The worker tests it with fakes only: no real herdr, no real remote, no real push.
- S3. Permission rules: P2 needs a `permissions.allow` entry that only the user may write, and it goes against `HEAD:README.md:311`. Not built (D154).
- S4. External services: `gh` (PR list and checks) and Codex (reviews) see branch names and diffs of this private repo only.
- S5. User settings: T047 writes `~/.claude/settings.json` (effort back to `high`, D150). No permission key is touched.
- S6. No secrets and no personal data are in any run file.

## Risks

- R1. K1 may fail on Claude Code 2.1.337: the classifier may show a dialog for the doc commit. Then #140 waits for the user and #153 does not start (FR-018).
- R2. The brief of `scripts/st-worker.sh:362`, `:385` says "Run only task <id>" and "Do not edit tasks.md". The task text explains both, but a worker can still read them as a ban on its own `tasks.md`.
- R3. A worker can still start Define with no description and redo `specs/009-design-lane`. The task text forbids it. `check probe` then fails, so the orchestrator sees it before #153 starts.
- R4. The full suite runs in two worktrees at the same time, and G3 runs it in a worktree while its worker works. No shared file was found by reading. The suite was not run for this plan.
- R5. The `README.md` change of another session in the main checkout: after the user merges #153, `git pull --ff-only` stops if the merge changed the same lines. The user must commit or put aside that change first.
- R6. Each worker writes `.stratum/state.json` through the hook in its worktree. The file is tracked there with no skip-worktree bit, so it shows as changed. R5 of the task text keeps it out of commits.
- R7. Codex reviews run in three places (two workers, the orchestrator). A Codex tab open at another folder makes a review run headless (`skills/st-advisor/SKILL.md:25`).
- R8. The effort `xhigh` in `~/.claude/settings.json` also applies to every other Opus 5.5 session on this machine until T047.
- R9. `followup` refuses when the worker's `.stratum/approve/session` is not the id of this session (`scripts/st-worker.sh:523`). So the fix, PR and main-and-PR rounds need the same orchestrator session. `/clear` also removes the goal. The "Needs the user" list says this.
- R10. A worker's own Codex advisor point can open a Codex tab that waits on a prompt. The worker answers allow-list prompts itself (`skills/st-build/advisor.md:16-18`). Any other prompt becomes a worker question, then a `needs you` report. A Codex tab has no monitor (`skills/st-worker/SKILL.md:26`).
- R11. A worker pane loads the plugin from the main checkout `/home/hyuse/Desktop/stratum` (seen in the skill base folders of the #139 worker transcript). So the #153 worker's changes to `hooks/st-git-guard.py` and `scripts/st-worker.sh` are not live in its own pane. Its tests are the only proof.

## Open decisions (answered)

OD1. Round-1 gate answers. D146 names only open decisions, the build and the PR gate. SC-002 needs 0 keys for each worker lane gate. Pre-answer the grill, the spec gate and the Close gate too, and move the PR gate to the PR round?
  A: yes, the "Gate answers" text of `contracts/worker-task-text.md`.   B: keep the D146 sentence as it is.
  Answer: A (D153). The briefs also say that a Recommended option never accepts a real HIGH or CRITICAL finding.

OD2. #153 P2. Its live test (research R9) needs the user to add an allow rule and to be awake. It also goes against `HEAD:README.md:311`.
  A: the user runs the test now, before sleep.   B: P2 is not built in this run; it stays open on #153.
  Answer: B (D154).

Settled in this plan, shown for the user: the doc-commit way (K1, research R1), its fallback (spec scenario 1.4), the branch `stratum-140_140` (R3), the atlas hand edit (R7), the model check in the transcript (R8), the full suite as the worker test (R5), the push design of D155 in the #153 brief, and the goal text as the user's draft (`contracts/orchestrator-goal.txt`).

## Complexity Tracking

None.
