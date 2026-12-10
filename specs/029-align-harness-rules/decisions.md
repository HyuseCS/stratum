# Decisions: 029-align-harness-rules (#139)

Technical decisions are made by the orchestrator and shown at the spec gate (user: "ok yes do that yourself", on #141).

- D111 (item 1): Test tasks are required. Every task has a `Test:` command, and the Plan check stays. `procedures/tasks.md` and `templates/tasks.md` drop "Tests are OPTIONAL", and the CORRECT examples without `Test:` (T001, T014) get one. Rejected: tests optional, which breaks the test-first build loop.
- D112 (item 1): The overview names the real Full-lane gates the same way in README, atlas and st-status: agree the spec, answer the plan's open decisions, OK the build, push. Rejected: keep three in README and four in the atlas.
- D113 (item 3): The Quick parent sets `phase` to `done` only after `st-verify.sh` and the commit pass. `agents/st-quick.md` step 4 no longer sets it. Rejected: keep `done` in the agent.
- D114 (Q23): O17. In st-init, "no" keeps the defaults in the agent files and writes no `models.json`. Models change later with `/stratum:st-model`. Rejected: O18, ask "Use the preset?" and keep copying `templates/models.json`.
- D115 (Q24): O19. One rule for both PR paths: CI is the check. A path runs the full suite itself only when the project has no CI on pull requests. README says the same. With no CI workflow file, st-pr still looks for checks GitHub reports before it skips the wait. Rejected: O20, both paths always run the full suite.
- D116 (item 5): A standalone `/stratum:st-design` gets its own phase and the label `[Design lane]`. A screen task inside Build keeps the parent phase. st-status names the Design gate: "you OK the reference screen" for the new look and custom modes, none for autonomous. Rejected: keep the old parent label.
  - Amendment (Q32, user, 2026-12-09): the autonomous mode's gate is "you OK the commit". This replaces "none for autonomous". Review fix: the custom mode's gate is "you OK the screen".
- D117 (item 5): The Design preflight still stops on a root `DESIGN.md` with no `.impeccable/design.json`, so it never writes over an architecture doc. Its message says why it stops and that the file stays untouched. Rejected: let the preflight run past it.
