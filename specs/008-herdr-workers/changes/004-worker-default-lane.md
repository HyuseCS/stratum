# 004 worker-default-lane

What: In `/stratum:st-worker` step 2, a worker task that changes code gets `/stratum:st-fast, feature specs/<NNN-name>` as its default lane, and a whole GitHub issue with no feature folder gets `/stratum:st #<n>`. A numbered task from `<feature>/tasks.md` and a task with no code change keep `plain edit, no lane`. A lane the user names always wins. The `blocked` rule in step 6 adds that a gate of the worker's lane always goes to the user (issue #128, D40 replaces D29).
FRs: 008 FR-002 (the brief names the lane the worker runs), FR-006 (a `blocked` worker: small decision answered, big decision to the user).
Impact area: core runtime

## Exact text (the tests pin these substrings)
- skills/st-worker/SKILL.md:15. Replace only the clause `and the lane: the default lane is `plain edit, no lane`, and pass a Stratum lane only when the user names one in the request.` with:
  "and the lane: a lane the user names in the request always wins. Else a numbered task from `<feature>/tasks.md` gets `plain edit, no lane`, a whole GitHub issue with no feature folder gets `/stratum:st #<n>`, another task that changes code gets `/stratum:st-fast, feature specs/<NNN-name>` (no feature folder: ask the user), and a task with no code change (text, docs) gets `plain edit, no lane` (D40). A headless worker takes no lane. A request that names headless and a lane: ask the user."
  The rest of line 15 does not change.
- skills/st-worker/SKILL.md:38. Insert one sentence right after "The st-pr gate question and the push before it reach an audience: they always go to the user." (that sentence stays word for word, test_on_demand.sh:327 pins it):
  "A gate of the worker's lane (the st-fast change plan, or a gate of the lane `/stratum:st` picks) is never a small decision: it always goes to the user."

## Files
- skills/st-worker/SKILL.md - step 2 (:15) lane clause and step 6 `blocked` (:38) gate sentence, as above.
- specs/008-herdr-workers/contracts/skill.md - step 2 (:24-26): the same lane text as SKILL.md:15. Step 6 `blocked` (:38-44): after "put the question to the user with the worker's name and the pane text first.", the same gate sentence. Table rows :121-122: replace with the two new `#17 D40` rows below.
- specs/008-herdr-workers/decisions.md - :21 D29: add "Replaced by D40." at the end. New D40 at the end of the file: "D40 (change 004, issue #128, user Q11a, Q11b and Q12, 2026-12-02): a worker task that changes code gets `/stratum:st-fast, feature specs/<NNN-name>` (a path from the repo root, never an absolute path, so st-fast writes inside the worker's worktree) as its default lane, so the build goes through `stratum:st-build` with a test first, `stratum:st-review` and one gate; with no feature folder the orchestrator asks the user. A worker whose task is a whole GitHub issue with no feature folder gets `/stratum:st #<n>`: the router triages and picks the lane. A numbered task from `<feature>/tasks.md` keeps `plain edit, no lane` for now (Q12): with st-fast, st-build could tick tasks.md, which the brief forbids; parallel workers in one feature pick the same next `changes/NNN` number; and in autonomous mode the change plan is not on the task's `Owns:` list. A task with no code change (text, docs) keeps `plain edit, no lane`. A headless worker takes no lane, and a request that names headless and a lane goes to the user. A lane the user names always wins. A gate of the worker's lane always goes to the user. Replaces D29. Open points (Codex round 2, user OK at the Fast gate): if `/stratum:st #<n>` picks the Full lane in a whole-issue worker, Full's task loop and tasks.md ticks conflict with the brief's "Run only task <id>" and "Do not edit tasks.md" lines; two free-form st-fast workers in one feature can pick the same `changes/NNN` number; in autonomous mode the change plan is not on the task's `Owns:` list, so its commit goes to the user; no live run has used st-fast in a worker yet. Rejected: keep `plain edit, no lane` as the default for every task (seen in practice: code-fix workers skipped the build path); st-fast for numbered tasks too, with the three problems as known limits (Q12)."
- tests/test_on_demand.sh:252-253 - replace the two `#17 D29` rows (TAB separated, file `skills/st-worker/SKILL.md`).
- tests/test_worker_rules.sh - new rows W45 to W48 in the first table, new rows G46 and G47 in the "gone" table.

Not changed: scripts/st-worker.sh (`--lane` has no default, :113, the brief Lane line already says to start a named skill with the Skill tool, and a remote brief goes through `cat > $Q/brief.md` on stdin (:467), so the `#` in `/stratum:st #<n>` is data, not a shell comment), agents/st-monitor.md (M4 already sends "the Fast-lane change plan" up), agents/st-fast.md, quickstart.md (its `--lane` values are named, not defaults), spec.md. The #129 strings in `goalp()` and the followup round header are not touched.

## Tests (written first, must fail before the build)
Command: `bash tests/test_worker_rules.sh && bash tests/test_st_worker.sh && bash tests/test_on_demand.sh`

Red before the build:
- tests/test_on_demand.sh:252 - `#17 D40 lane named` - `skills/st-worker/SKILL.md` - "a lane the user names in the request always wins"
- tests/test_on_demand.sh:253 - `#17 D40 lane code` - `skills/st-worker/SKILL.md` - "another task that changes code gets `/stratum:st-fast, feature specs/<NNN-name>` (no feature folder: ask the user)"
- tests/test_worker_rules.sh W45 - `skills/st-worker/SKILL.md` - "a whole GitHub issue with no feature folder gets `/stratum:st #<n>`"
- tests/test_worker_rules.sh W46 - `skills/st-worker/SKILL.md` - "Else a numbered task from `<feature>/tasks.md` gets `plain edit, no lane`"
- tests/test_worker_rules.sh W47 - `skills/st-worker/SKILL.md` - "A gate of the worker's lane (the st-fast change plan, or a gate of the lane `/stratum:st` picks) is never a small decision: it always goes to the user."
- tests/test_worker_rules.sh W48 - `skills/st-worker/SKILL.md` - "a task with no code change (text, docs) gets `plain edit, no lane` (D40). A headless worker takes no lane."
- tests/test_worker_rules.sh W49 - `skills/st-worker/SKILL.md` - "A headless worker takes no lane. A request that names headless and a lane: ask the user."
- tests/test_worker_rules.sh G46 (gone) - `skills/st-worker/SKILL.md` - "the default lane is `plain edit, no lane`"
- tests/test_worker_rules.sh G47 (gone) - `skills/st-worker/SKILL.md` - "pass a Stratum lane only when the user names one"

Green before and after (guards):
- tests/test_on_demand.sh:327 `#pr-flow worker st-pr gate to user` - the st-pr sentence stays word for word.
- tests/test_on_demand.sh:55 `lane wording no bare agent name` - the new text has no `` `st-x` (`stratum: `` form.
- tests/test_st_worker.sh - no script change, S1 still checks the brief Lane line.

The contract table rows (contracts/skill.md:121-122) get the same two `#17 D40` phrases as the test_on_demand rows.

## Settled questions
- Q1: st-fast needs the feature dir (skills/st-fast/SKILL.md step 1). The brief names no feature dir, and the tracked `.stratum/state.json` can be stale. Settled (orchestrator, small): the lane value names it, `/stratum:st-fast, feature specs/<NNN-name>`. The brief Lane line already says "Run only task <id>".
- PR #132 review F1 (medium): `<feature dir>` gave no path form, so the orchestrator could pass the main checkout's absolute path and st-fast would write outside the worker's worktree. The lane now names `specs/<NNN-name>`, a path from the repo root.
- PR #132 review F2 (low): a request that names headless and a lane goes to the user (W49).
- Q12 (user): narrow. A numbered tasks.md task keeps `plain edit, no lane` until the three problems in D40 are fixed.

## Risks
- R1: `/stratum:st #<n>` can pick the Full lane, which makes a new feature folder and its own tasks.md in the worker's branch. Full's task loop and ticks conflict with the brief's "Run only task <id>" and "Do not edit tasks.md" lines (open point in D40).
- R5: N code tasks from the user's words bring N change-plan gates to the user.
- R6: No live run has used st-fast inside a worker yet (open point). The st-fast `Phase: done` writes the worktree's tracked `.stratum/state.json`, which stays uncommitted. `close` does not remove the worktree, so it does no harm.
