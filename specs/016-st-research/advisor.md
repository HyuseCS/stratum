## plan | 2026-11-08T11:22:58Z | sha256 799d32cb03062fc6c2d21890d0f9be4cf0658e88942e31ce2da7f94138fac675 | REVISE
summary: One task consolidation would reduce implementation churn while preserving test-first delivery.
- [LOW] specs/016-st-research/tasks.md:127: Merge the web-research test and implementation tasks into the initial agent/procedure tasks. Evidence: T002 creates temporary code-only versions of the agent and procedure; T008 then changes the tools assertion, and T009 revisits both files to add already-specified web behavior. Include the US4 checks in T001 and the final web text in T002, retaining Q7 as a separate manual check. This removes two tasks and the contract's temporary [US4: ...] variants without adding dependencies.

## plan | 2026-11-08T11:35:26Z | sha256 847cce862a74257faee38c6a62295d7a690d9964893c88ddcb6eb13de2660241 | WAIVED
reason: Inspect fixes F1-F10 only: target platform line, quickstart steps, marker line, secret rule, test commands; no task added or removed, no approach change

## decisions | 2026-11-08T11:56:35Z | /advisor
summary: 25 small decisions approved; notes: st-define line is dense (Close decides), two duplicate-name test groups go to the shortcut list

## diff | 2026-11-08T11:57:04Z | /advisor
summary: post-review diff is the US4 F2 secret-in-URL line and the T010 tick; approved, no findings

## change | 2026-12-21T09:15:15Z | sha256 0984d9be7e1eafe411612e76377564fdb8bcee8f2fc75aa5bde44c7dd75a45a3 | REVISE
summary: Step 4 is the right place for the change. The plan needs a clearer rule for who supplied the scope, tests that check the resulting action, and updates to the existing acceptance criteria and quickstart.
- [HIGH] specs/016-st-research/changes/001-user-request-starts-research.md:8: Require the user's own message to supply the research scope before skipping OK. Evidence: The proposed rule checks whether the user asked for research and whether the caller supplied a scope. Those can be different parties. A user can ask Plan to research first while Plan supplies the questions, including from a queue entry at skills/st-plan/SKILL.md:16. D11 says Plan-selected research still waits. Add a mode-off check for this case alongside the existing check for unclear code facts.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:13: Keep the mode-off wait as the default in FR-002. Evidence: The replacement requires a wait only for skill- or orchestrator-initiated research. A user typing `/stratum:st-research` without a scope fits neither stated branch, although line 27 explicitly says it should wait. State the scoped-request exception followed by the default wait, and include the bare command in the acceptance checks.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:9: Test the action associated with each condition and retain coverage of the existing wait instruction. Evidence: The proposed rows match only “user's own message asked” and “starts research by itself”. Both would pass if the actions were reversed. They also replace the assertion for “wait for the user's OK”. The phrase helper at tests/test_research.sh:19 already supports checking an action on the same line as its condition.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:13: Update User Story 1 and its existing manual test to expect an immediate start for a scoped user request. Evidence: The story at specs/016-st-research/spec.md:18 and acceptance scenario at line 33 still require OK with autonomous mode off. The quickstart at specs/016-st-research/quickstart.md:37 exercises the exact scoped slash command this change targets and says nothing starts before OK. Following that test would mark the intended behavior as a failure.

## change | 2026-12-21T09:16:48Z | sha256 75e6fcb40a2af55d3dcc743cfc54de0ebdf519ac39bf3e26f61d91a650a31b23 | REVISE
summary: Step 4 is the right place for the change. The proposed tests still allow incorrect approval behavior to pass, and the revised specification omits the existing Define grill exception.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:9: Keep the existing wait assertion and check the action in the new user-request clause. Evidence: The two proposed rows would both pass if the scope requirement were deleted or the user-request clause said to wait. They also replace the explicit wait check at tests/test_research.sh:63. Check that the user-supplied scope leads to an immediate start within that clause. A line-wide match for the start action can also match the existing Define or worker instructions on skills/st-research/SKILL.md:16.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:13: Include the Define grill exception in the revised mode-off requirement and acceptance scenario. Evidence: The proposed FR-002 makes a scoped user request the only exception to waiting, and the proposed scenario says skill-started research waits. The Define grill itself starts research and already skips OK at skills/st-research/SKILL.md:16. The plan explicitly preserves that behavior, so an implementation following the revised specification would disagree with the skill.
- [MEDIUM] specs/016-st-research/changes/001-user-request-starts-research.md:24: Add mode-off acceptance checks for a research request that leaves the scope unspecified. Evidence: The two checks cover a direct scoped request and Plan discovering a gap. Neither catches a rule that skips OK whenever the user mentions research. Exercise both a bare `/stratum:st-research` and a request for Plan to “research first” where Plan chooses the questions. Lines 8 and 30 require both to wait.

## change | 2026-12-21T09:17:12Z | /advisor
summary: Round 2 REVISE, MEDIUM only: M2 fixed (Define grill exception in FR-002 and US1 text); M1 pin shape and M3 extra traces dropped, brief fixes test shape and trace list

## change | 2026-12-21T09:21:24Z | /advisor
summary: Diff consult: scope the st-plan wait sentence to mode off (fixed); lead-form pin for the wait skipped, brief fixes pin shape
