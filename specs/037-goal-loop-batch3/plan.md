# Implementation Plan: Goal loop batch 3 (issue #160 S-P8 commit grant, S-P9 auto gates)

**Branch**: `stratum-160-b3` | **Date**: 2026-12-16 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/037-goal-loop-batch3/spec.md`, decisions D10 to D80 in `decisions.md`.

## Summary

The user grants two things for one run, only in words they type: "commit auto" (owned commits on a feature branch run with no prompt until the build ends) and "auto gates" (the Fast plan gate, Plan choices and the Inspect gate pass on the recommended option after an advisor review, unless a stop applies).

Approach, from research.md:

- A new plugin module `hooks/st-typed.mjs` handles `prompt.submit` on every prompt and writes a one-use typed stamp per session, `.stratum/typed/<session id>.json`, with a SHA-256 only for the host's `composer` origin (R1, R2, D37, D72).
- `hooks/st-phase.py` reads the stamp at `UserPromptSubmit`, finds the phrases in their exact positions, and writes `.stratum/st-grant.json`. It also ends the grant at the build end, the run end, a feature or lane change, a refused gate (D43), a new run, another session's change of the state (D73) and a session end (D39). An end mark is never cleared.
- `hooks/st-git-guard.py` lets a commit in mode `ask` run with no prompt when the grant holds for this session, the record's lane, the feature, the phase, the state's session and a non-default branch (D49, D50, D62, D77). Every other check stays.
- `hooks/st-approve.py` denies Claude tool writes to `st-grant.json`, `st-gates.json`, the stamp folder `.stratum/typed` and the old name `st-typed.json`, in every session (D48, D72).
- The gate behavior is prompt text in five skills, pinned by `tests/test_lane_steps.sh`, and proven by one live trace.

## Technical Context

**Language/Version**: Python 3 (hooks, tests), Node 24 ESM (`.mjs` module, its test), Bash (text tests), Markdown (skills).

**Primary Dependencies**: Claude Code 2.1.337 hook inputs and the early-access module API (`prompt.submit`, `$.fs`, `$.session.id`). No new package.

**Storage**: three JSON files in `.stratum/` (data-model.md E1 to E3), git-ignored.

**Testing**: `unittest` files run as scripts with `-k`, `node` for the module test, Bash `rows` pins.

**Target Platform**: Linux and macOS, on both of the user's machines. Nothing in it is local to one machine.

**Project Type**: Claude Code plugin (harness).

**Performance Goals**: the hooks stay within their 10 s timeouts. The guard reads two small files and runs two `git` calls more per commit.

**Constraints**: D25 (a guard `ask` is never approval), D32 (only the hook writes the grant), D36 (positions, worker rule), D38 (pane keys are an accepted limit).

**Scale/Scope**: 1 new module, 1 new test file, 3 hook scripts and 2 hook registrations changed, 5 skills changed, docs.

## Constitution Check

No `.stratum/constitution.md` in this repo and no app ordinance, so there are no gates to check. The spec has no `Program:` line, so no program file was read.

Rules from the plan brief that hold: test first for every FR, no new command (D27), the smallest change.

## Design

### D-1. Typed stamp (FR-001, FR-014)

`hooks/st-typed.mjs` (contract C8, data-model E1) writes `.stratum/typed/<session id>.json` on every `prompt.submit` (D72), in the first folder with `.stratum` walking up from the session's cwd (D57). `sha256` (the hex SHA-256 of the prompt's exact UTF-8 bytes, from the global `crypto.subtle.digest`; no import, research.md R2.8) is set only for `origin.kind === "composer"` with no `isMeta`. The module writes before it calls `next(e)`, so the stamp is written before `st-phase.py` runs (research.md R2.5). It never throws and always calls `next(e)` once.

`hooks/st-phase.py` reads and removes the stamp on each `UserPromptSubmit` and at `SessionEnd` (D69). A grant needs all of these:

- the payload has no `agent_id`;
- the stamp's `session` equals the hook's `session_id`;
- its `sha256` equals `hashlib.sha256(prompt.encode("utf-8", "replace")).hexdigest()` of the hook's `prompt`;
- its age is 30 s or less;
- `worker_session(cwd)` is false.

`st-phase.py` classifies the prompt first (C1 form or `LANE`) and runs the cheap checks first. It reads the transcript or calls `worker_session` (which runs `git`) only for a prompt that could grant. Every stamp is still removed, on every `UserPromptSubmit`.

`worker_session` is loaded from `hooks/st-approve.py` with the same `importlib` block that `hooks/st-git-guard.py` uses. If the load fails, no grant is made.

### D-2. Grant writer and ends (FR-002, FR-003, FR-004 hook side)

Contract C1 fixes the three forms:

- a task line with trailing phrases;
- a build gate answer while `phase` is `inspect` or Fast is at its gate, with the offer seen in the previous reply;
- a grill answer while `phase` is `define`, with each phrase offered.

The previous reply comes from `turn_text(transcript_path, None)`. At `UserPromptSubmit` that is the last turn's text: the headless probe showed this prompt's line is not written yet. In case an interactive session has already written it, the reader first skips one trailing user line whose text equals the prompt (contract C1). Tests G4 and G5 run both ways.

Data-model E2 fixes the merge, the binding of `feature` and `lane`, and the end table. A record covers one run, and the feature when the run has a spec folder (D45). A gate answer other than a yes form ends both grants with `refused` (D43, contract C1 "Refused gate"): under a grant, the skills end only the build gate offer and a floor stop under auto gates with the C2 gate mark (D47), and the build gate offer at a build gate state counts as a mark too. Grill questions, the spec gate, Plan open decisions without auto gates, Inspect finding questions and the Close gate get no mark, so an answer there ends nothing. `st-phase.py` reads the record once per hook event, applies every transition in memory, and saves it at most once, with `save()`, when it changed. The new `SessionEnd` and `SessionStart resume|clear` hooks call `st-phase.py` (contract C7).

The hook prints `Stratum: grant written: ...` on a grant, and `Stratum: commit mode is auto.` on every prompt while the commit mode is `auto` (contract C3). On a main-thread prompt of the owning session the hook also prints `Stratum: auto gates on.` while the record passes its checks, and each main-thread lane start prints `Stratum: auto gates on.` or `off.` (D63, D78). Each gate runs the read-only `st-phase.py --gates` check first (D79). The second note tells the orchestrator not to offer "commit auto" (FR-006). The orchestrator cannot read the plugin option, because `CLAUDE_PLUGIN_OPTION_*` is not in the Bash environment.

### D-3. Guard (FR-004 guard side, FR-005, FR-006, FR-007)

In `judge()` for `commit`, the condition `m == "auto" and not amend and not elsewhere and not trailer` becomes `not amend and not elsewhere and not trailer and (m == "auto" or m == "ask" and granted(gitdir, session))`. The cheap checks come first, so `granted()` reads files and runs `git` only for a commit it could allow.

- `judge()` gets a new keyword parameter `session=None`. `check()` in `main()` passes `data.get("session_id")`. There is no new module-level value.
- `granted(gitdir, session)` implements data-model E2 "Read by the guard", including the lane check (the record's lane equals the state's and is not `quick` or `design`, D45, D62), the state's session (D77), the common git dir (D49) and the full-ref branch check (D50).
- It reads `st-grant.json` and `state.json` from `stratum_dir(os.environ.get("CLAUDE_PROJECT_DIR") or gitdir)` (research.md R7).
- It finds the default branch as research.md R8 says: `refs/heads/main`, `refs/heads/master` and the branch `origin/HEAD` points to (D40, D50).

The commit-message deny, `FORM_DENY`, the worker `off_branch` check and every other rule run as today. `staged_summary()` gets the contract C4 text.

### D-4. Write lock (FR-013)

A new function in `hooks/st-approve.py` implements contract C5. `main()` runs it first on every `PreToolUse`, in the main session too. `lock2` and the monitor check stay as they are.

### D-5. Skill rules (FR-006 offers, FR-008 to FR-012, FR-015)

Contract C9 S1 to S5, pinned by C10.

The advisor review for each gate:

- Fast: the `st-advisor.sh change` verdict that step 2 already runs.
- Inspect: the `check plan` line.
- Plan: `/advisor` on each choice.

With no review, the gate stops. That is the floor stop "gives no review" in S1.

### D-6. Files and docs

- `.gitignore` and `scripts/st-update.sh` `IGNORE` get the three files.
- `DESIGN.md` D13a gets three `own` rows (`tests/test_local_files.sh`).
- README gets the grant and the gate settings, with the D36 and D38 limits.
- The harness model in `docs/harness/` gets the module and the three files (`tests/test_harness_model.sh`).

## Security notes

Every task below touches access rules: who may commit with no prompt, and who may skip a lane gate.

- **T005, T006 (typed stamp, grant writer).** A grant rests on the host's `composer` stamp, which the model cannot set. A Skill call, a hand-back, another session's message and a wakeup carry another origin, so they get `sha256: null` (SC-002). T001 checks ScheduleWakeup, `/loop`, CronCreate and another session's SendMessage live (D42).
  - The stamp is used once and must match the session, the SHA-256 of the exact prompt and a 30 s window.
  - A pane worker writes none (FR-014).
  - Limit D38: keys sent into the main pane read as typed.
  - Limit: the module API is early access. If it changes, no stamp is written, so the failure is no grant.
- **T008 (guard).**
  - The grant can only lower `ask` to no prompt, for a commit that `auto` would also allow. It never covers `main`, `master` or the default branch (D26), and never `deny`.
  - It is checked on every commit against the session, the feature in `state.json`, the phase, the lane (D62), the state's session (D77) and an end mark that cannot be cleared.
  - Claude can write `state.json`. If it edits `phase` back to `build` after an end, the end mark still stops the grant. If it edits `feature_directory`, a bound grant no longer matches, so the commit asks.
  - It never applies while the state's lane is `quick` or `design`, or the record's lane differs from it (D45, D62).
- **T006 refused gate (D43).** A refused gate ends both grants, so a stopped run leaves no commit grant behind. The end rests on the gate mark the model writes, or on the build gate offer. A model that leaves the mark out of a floor stop keeps the grant until the run ends: the same prompt-only limit as the offers. The end needs a typed answer (a valid stamp), as D43 says, so a wakeup or a hand-back at an open gate ends nothing.
- **T012 (lock).** It closes the D32 hole: today `lock2` locks `.stratum/git-guard.json` only in worker sessions.
  - Edit-type tools are matched by path. Bash is matched by text: the D36 limit, as for `lock2`.
  - Read stays open, so the orchestrator can read the grant.
- **T010 (skill rules).** Auto gates is prompt-only, and the floor stops are fixed text. SC-004 proves them in one live trace.
- No personal data, secret or external service is touched. `.stratum/typed/<session id>.json` holds only a SHA-256 of the user's last prompt, never its text, for at most one prompt, in a git-ignored file.

## Shortcuts

- The stamp window is 30 s. A `UserPromptSubmit` that runs later than that after its `prompt.submit` gets no grant. Raise it if a real typed grant is lost. The `ponytail:` marker goes on the window constant in `hooks/st-phase.py`.
- No `.catch` on the gating hook. A failed handler lets the prompt through, and so it writes no stamp (d.ts line 4415). That is the wanted failure.

## Project Structure

### Documentation (this feature)

```text
specs/037-goal-loop-batch3/
├── spec.md, decisions.md, checklists/
├── plan.md
├── research.md
├── data-model.md
├── contracts/interfaces.md
├── quickstart.md
└── tasks.md
```

### Source Code (repository root)

```text
hooks/
├── st-typed.mjs          new: prompt.submit stamp (C8)
├── hooks.json            + ./st-typed.mjs (C7)
├── commands.json         + SessionEnd and SessionStart resume|clear for st-phase.py (C7)
├── st-phase.py           stamp check, grant writer, ends, notes (C1, C3, E2)
├── st-git-guard.py       granted(), D10 line (C4, E2)
└── st-approve.py         grant lock in every session (C5)
skills/st/SKILL.md, skills/st-fast/SKILL.md, skills/st-plan/SKILL.md,
skills/st-inspect/SKILL.md, skills/st-define/SKILL.md     (C9)
tests/
├── test_typed_module.mjs new
├── test_phase_hook.py, test_git_guard.py, test_approve_hook.py
├── test_lane_steps.sh    (C10)
└── test_st_update.sh     (U31 rows)
.gitignore, scripts/st-update.sh, DESIGN.md, README.md, docs/harness/
```

**Structure Decision**: the hooks keep their structure. The module sits beside `token-weather.mjs`, and its test beside `tests/test_token_weather.mjs`.

## Complexity Tracking

None. No constitution violation.

## Validate

Date: 2026-12-16. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none: Node v24.14.1, Python 3.14.10, Claude Code 2.1.337, likec4 1.60.0 in the npx cache, no new package. `python3 -I /tmp/st037-probe/bin/check.py` exits 0 with `wakeup`, `loop`, `cron` and `peer` each `ran` (T001 passes). All 27 existing test files that tasks.md names are green on the base (`tests/test_typed_module.mjs` is new, from T003). Second pass, after D43 to D45. |
| 2. Test coverage per requirement | CONCERN | F21. Earlier F1, F2, F3, F5 closed. F4 accepted by D45 (FR-010, FR-012, FR-015 keep text pins only). |
| 3. Breaking changes | PASS | F6 (low, accepted by V5, carried) |
| 4. Security and privacy | CONCERN | F18, F19, F20. Earlier F7 to F11 closed. |

F6. contracts/interfaces.md, C5 Bash rule: after Lane D merges, any non-read Bash command that names the three base names is denied in every session and every project that uses the plugin. -> Accepted by V5 and written in tasks.md:20 (low, no change).

F18. contracts/interfaces.md, C1 Refused gate and C10 row 46: the hook ends the grants only when the previous reply holds the full C2 gate mark line. C10 row 46 pins only `ends the run grants.` in `skills/st/SKILL.md`. A skill line that drifts in any other word passes every test, and then no refused end fires: the F10 hole opens again with no red test. -> Add one check that the mark string of `hooks/st-phase.py` is in `skills/st/SKILL.md` word for word (a T004 row that T015 runs after the merge), or let the hook match only a short pinned part of the mark (st-plan).

F19. contracts/interfaces.md, C9 S1 Refused gate: a gate question asked in a dialog (AskUserQuestion) fires no `UserPromptSubmit`. A "no" there ends nothing, so the F10 hole stays open for that gate. The lane skills do not use the dialog today, but S1 does not forbid it. -> Add to S1 "Ask a gate question under a grant as plain text, never in a dialog", with a C10 pin (st-plan).

F20. spec.md, Assumptions (abandoned build): the limit is called accepted "(V15)", but V15 is the advisor's item (advisor.md, item V15). No D line records that the user accepted it, and D45 lists only six findings and V14. The limit lets owned commits pass with no prompt after the user leaves a build with no gate open. -> Record the user's acceptance as a D line, or choose an end for it (user decision).

F21. tasks.md, T004 G7 controls: the refused-gate controls have no row for the build gate offer while `state.json` is not at a build gate (for example `phase: build`, a reply with the offer, prompt `no`, record unchanged). If the state part of the open-gate check is removed, every test stays green. -> Add that control row (st-plan).
