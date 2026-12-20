## plan | 2026-12-08T15:28:44Z | sha256 84086001d6a48a3d5308611c1dc7757dbda7a0c783f0356c5acf4933051d54b5 | REVISE
summary: The plan can save one agent call on every large PR with CI, simplify check polling, and let independent build tasks proceed together.
- [MEDIUM] specs/029-align-harness-rules/plan.md:155: Fill the `facts:tests` result directly when CI handles testing. Evidence: E10 gives an agent the fixed instruction to report `CI`. The workflow already has the `ci` flag before it dispatches fact jobs. Returning `CI` in the existing result slot preserves the input to drafting and verification and saves one agent call. T012 can assert that the draft receives the CI result and that the test agent runs only on the no-CI path.
- [MEDIUM] specs/029-align-harness-rules/tasks.md:144: Schedule independent tasks by the files they edit and read, while keeping US1 as the first milestone. Evidence: The dependency section says no story needs another story’s result, yet shared README and test files put all five stories in sequence. For example, after T008 and T012 go red, T009 can update Quick completion while T016 updates the PR workflow. Ordering the shared-file edits separately removes that wait and preserves one writer per file.
- [LOW] specs/029-align-harness-rules/plan.md:150: Put both PR check waits into one polling loop with explicit time limits. Evidence: E9 asks the agent to adapt the existing loop for six polls, then start the original loop when a check appears. T011 even pins the phrase `in place of`. A single loop can use the two-minute discovery window when there is no configured CI, process the first reported result immediately, and give pending checks the agreed full wait. That removes the runtime rewrite and the test for its wording.

## plan | 2026-12-08T23:09:04Z | sha256 627782ce7aa2a085717052c59c6417b2ec2a6cd293e879c55d9782c2c24f53a9 | BLOCKED
reason: the Codex tab failed during the review: {"error":{"code":"agent_prompt_stalled","message":"agent prompt produced no observed working or blocked state within 5000 ms; current status is done"},"id":"cli:agent:prompt"}

## plan | 2026-12-08T23:09:40Z | sha256 627782ce7aa2a085717052c59c6417b2ec2a6cd293e879c55d9782c2c24f53a9 | BLOCKED
reason: the Codex tab failed during the review: {"error":{"code":"agent_prompt_stalled","message":"agent prompt produced no observed working or blocked state within 5000 ms; current status is done"},"id":"cli:agent:prompt"}

## plan | 2026-12-08T23:10:16Z | sha256 627782ce7aa2a085717052c59c6417b2ec2a6cd293e879c55d9782c2c24f53a9 | BLOCKED, user continued

## diff | 2026-12-09T01:08:05Z | /advisor
summary: diff a0c767f..c955823: no CRITICAL or HIGH; done-feature then Design then st-build now gives Full lane Build, to state in DESIGN D20

## decisions | 2026-12-09T01:08:05Z | /advisor
summary: US1-US5 small decisions read, none needs reversal

## change | 2026-12-20T15:55:19Z | sha256 d5772f9fce0ff5336a37ed07b45f44afcc749d637c79b1eb33aed984e60c0955 | REVISE
summary: The proposed hook change is minimal and preserves label precedence and state handling. The plan misses a documentation update and a regression test for similarly named skills.
- [MEDIUM] README.md:315-317; specs/029-align-harness-rules/changes/001-no-label-mode-skills.md:20: Include the README reply-label rule in the change plan. Evidence: README.md promises a skill-specific label for typed Stratum skills. The plan explicitly acknowledges that this rule becomes inaccurate for the five excluded skills but leaves it unchanged. Document the exceptions and fallback behavior to keep the harness rules aligned.
- [LOW] specs/029-align-harness-rules/changes/001-no-label-mode-skills.md:12-16,21; tests/test_phase_hook.py:276-286: Add a positive regression test for a similarly named skill that must retain its label. Evidence: The proposed tests cover all five exclusions and the existing positive test covers st-status. A prefix-based exclusion of every ponytail skill would pass those tests while incorrectly suppressing st-ponytail-audit, st-ponytail-debt and st-ponytail-review. Assert that at least one of these still receives its own label with no active lane.

## change | 2026-12-20T15:56:30Z | /advisor
summary: /advisor: plan sound, no HIGH; both Codex fixes right; build on a branch in a worktree, not on main of the live checkout

## change | 2026-12-20T22:10:56Z | /advisor
summary: /advisor diff 4d0bf21: correct, no HIGH, no hidden regression; grep stale label text; live check before PR
