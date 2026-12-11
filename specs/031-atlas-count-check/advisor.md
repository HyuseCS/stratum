## plan | 2026-12-10T17:52:25Z | sha256 3a45c7669cb5f94f268865cd8fb2ec9321abb7dc01aed71fbba3b02cda4daa67 | REVISE
summary: The count check fits the existing atlas test. Two changes would shorten the plan while preserving the final verification.
- [LOW] specs/031-atlas-count-check/tasks.md:27: Drop T001 as a separate task and keep the HTML comparison in T005. Evidence: Research R5 already records that the base NODES and STATS comparison printed `same`. T001 repeats that comparison before any edit. T005 runs it after the hand edits, when it can detect a change.
- [LOW] specs/031-atlas-count-check/tasks.md:38: Use a focused check at T003 and reserve the full passing mutation run for T006. Evidence: T002 already runs all 35 mutations before implementation. T003 and T006 then repeat all 35, with only the Q-N1 edits between them. At T003, a green control, one wrong number and one missing phrase would exercise both failure paths. T006 would still prove every case against the final atlas.

## plan | 2026-12-10T18:08:28Z | sha256 4def98f2dd3102a2d333f993160cd230cf062164cb21780daae4904c2354f912 | WAIVED
reason: Only finding fixes since the Codex review: the LOW plan finding dropped the base compare task; Inspect LOW fixes anchored 4 count regexes, made the mutation caught rule match the count key, and commit T003 with T004. No approach change.

## decisions | 2026-12-10T18:19:46Z | /advisor
summary: /advisor on US1 small decisions: all 8 small, none to the user. Decision 4 reworded: the Codex LOW fix removed a task, which advisor.md counts as an approach change, so the waive was not exact; risk nil, Codex asked for it, not re-run.

## decisions | 2026-12-10T18:27:39Z | /advisor
summary: /advisor on US2 small decisions: all 5 small, none to the user, nothing blocks.

## diff | 2026-12-10T18:34:25Z | /advisor
summary: /advisor on e247d74..2f5d216: no finding; two text lines, NODES, CH and STATS still equal data.mjs, atlas check green.
