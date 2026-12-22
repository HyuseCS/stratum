## plan | 2026-11-08T11:23:18Z | sha256 b3f6fa31b1265550cef845779f255ab5f65ee1f3e46f6d6b37d418e2dffe6d53 | REVISE
summary: The plan can be simplified by grouping changes by file ownership instead of serializing three overlapping stories.
- [MEDIUM] specs/018-autonomous-sessions/tasks.md:109: Merge repeated edits into file-owned workstreams, retaining story IDs as traceability labels. Evidence: T002/T014 and T006/T016 revisit the hook tests and implementation; T004/T010/T015 revisit worker-rule tests; T008/T011 and T013/T017 revisit the same skills. Lines 109–112 then serialize the stories because they share these files. Consolidating each file's changes would reduce handoffs and repeated validation while preserving test-before-build ordering and the final integration check.

## plan round 1 | 2026-11-08T11:26:11Z | sha256 c9156d48a80d7fb425e5aab4916df9cbac8f95b9017c2dae570777334dfe5ac7 | REVISE
summary: Accept compromise 1: keep per-story phases as procedures/tasks.md:65,110 requires; withdraw the merge finding. Accept fix 2 below. Agree with point 3: hooks/st-approve.py:111 normalizes paths, so T016 covers T014’s dotted-path case.
- [MEDIUM] specs/018-autonomous-sessions/contracts/autonomous-mode.md:29: C2 step 3 must explicitly require non-recursive removal of the old flag. Evidence: “Remove it” leaves the removal method unspecified. During ON8, both sessions can observe the old file before one replaces it with a directory and creates its entry. Recursive removal by the other session could delete that entry. Require `rm -f -- "<folder>"` on the exact path, without a trailing slash or recursive option; retain ignoring removal failure before step 4.

## plan talk | 2026-11-08T11:26:35Z | 1 rounds
rounds: 1
agreed: keep one phase per user story (procedures/tasks.md:65,110), Codex withdrew the merge finding; contract C2 step 3 must use a non-recursive rm -f -- on the exact old-flag path; locked_path runs on normpath and realpath (hooks/st-approve.py:111), so T016 covers the dotted path case of T014
compromises: keep per-story phases and accept the extra small tasks, accepted by both
to user: none
calls: 3

## plan | 2026-11-08T11:26:48Z | /advisor
summary: keep per-story phases (procedure requires); C2 step 3 must use non-recursive rm -f; locked_path already normalizes paths

## plan | 2026-11-08T11:26:48Z | sha256 21286a28a1c845c39c793feaf9555238ffccdd0859698c9c4392f5b13cb33921 | WAIVED
reason: C2 step 3 and T007 now say non-recursive rm -f on the old flag path; MEDIUM fix only

## plan | 2026-11-08T11:39:24Z | sha256 a7cae63cf65f3d02fc4a2fcedf308fd9c6e5a8689cc8c05aba97fa86dbcedc0a | REVISE
summary: Simplify task grouping to reduce repeated edits and sequential phases. Review limited to planning improvements.
- [MEDIUM] specs/018-autonomous-sessions/tasks.md:109: Group work by implementation file instead of serializing all three stories. Evidence: The plan explicitly sequences stories because they revisit the same files. Merge T002/T014 and T006/T016 for the hook; consolidate T004/T010/T015 for skill-rule tests, T008/T011 for the orchestrator skill, and T013/T017 for the worker skill. Keep tests before implementation within each group and retain story IDs for traceability. This reduces repeated file handoffs and validation runs while allowing independent file groups to proceed together.

## plan | 2026-11-08T11:39:32Z | /advisor
summary: rerun after F5 added DESIGN.md: same merge MEDIUM as round 1, dropped again because procedures/tasks.md:65,110 requires one phase per story

## decisions | 2026-11-08T11:59:47Z | /advisor
summary: US1 D1-D10 accepted; D1 cannot-write row goes to C2 table at Close; review F1 closed by 60a70af; D10 dropped as in-model

## decisions | 2026-11-08T12:19:04Z | /advisor
summary: US2/US3/D21 D1-D7 accepted; D4 handoff flow wording and D6 pane match go to Close

## diff | 2026-11-08T12:20:11Z | /advisor
summary: end-of-Build diff approved; D21 narrowing to paths only goes to decisions.md at Close; step-6 Else wording noted

## change | 2026-11-19T18:17:54Z | sha256 33643ce58c8844e24a2d42618a6f039b971eff8a21ebc07aa26d34f2fbe4f4fd | REVISE
summary: The command approach is reasonable, but its standalone entry path misses the promised automatic shutdown rule.
- [MEDIUM] specs/018-autonomous-sessions/changes/001-autonomous-command.md:29: Make end-of-run shutdown available when the new command is invoked without /stratum:st, and test that path. Evidence: The new skill only enables or explicitly disables the mode. The plan itself notes at line 147 that st's rules load only through /stratum:st. General end-of-run cleanup remains in skills/st/SKILL.md:93; skills/st-worker/SKILL.md:43 scopes its cleanup to saved-machine workers, and skills/st-build/SKILL.md:71-79 finishes without disabling the mode. Consequently, a fresh session using st-autonomous on followed directly by a local worker run has no loaded instruction to remove its entry when the run ends. Include the lifecycle rule in the new skill or ensure the relevant callers load it, and add a live check for automatic shutdown without first invoking st.

## change | 2026-12-22T02:26:51Z | sha256 45994e7361918804b89dc347c548bc23b088b5888a510e8493f9978651dc90f7 | REVISE
summary: The shared anchor and free-text matcher are the right places to change. The proposed footer match can send a key to a done worker whose output merely mentions the phrase, and the tests do not establish that the second tab can be answered.
- [HIGH] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:25: Match the lowercase multi-tab footer as a footer and add a negative test for ordinary output containing `enter to select`. Evidence: At scripts/st-worker.sh:274, `anchor()` returns a question even when it found no numbered option. `live()` at line 290 only rejects a later unnumbered prompt. With the proposed substring match, ordinary prose can therefore make `wait` report blocked and `answer --keys 1` send a key. AQ7 contains no footer phrase. Preserve the existing uppercase match separately because the proposed fallback also misses the established footer in tests/test_st_worker.sh:338.
- [MEDIUM] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:17: Make MT4 observe and answer a distinct second tab. Evidence: The key-send stub at tests/test_st_worker.sh:122 leaves the pane unchanged. After sending the first key, scripts/st-worker.sh:850 reads the agent status and maps `done` to `working` without rereading the question. Checking only for the absence of `not blocked` can pass with tab 1 still displayed. Switch the fixture to tab 2, keep the status `done`, then assert that `wait` returns tab 2's hash and `answer --screen` sends its selected key.
- [MEDIUM] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:9: Restrict free-text selection to the three documented labels and verify that MT3 submits the text. Evidence: Making both ` else` and the period optional also accepts a numbered choice labeled `Type something`. The matcher at scripts/st-worker.sh:833 takes the last match and sends its number. MT3 also stops its assertions at the paste, although line 839 can still refuse Enter. Include a lookalike choice and assert the selected number, pasted text, Enter and successful exit, as AQ1 does.
- [LOW] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:15: Give MT2 a fast, deterministic failure on the base revision. Evidence: The test stub repeats the final `done` status and returns success from `agent wait`. When the base misses the footer and there is no result file, the wait loop can run to its 540-second bound. The existing result-file setup at tests/test_st_worker.sh:647 makes the distinction immediate: the base reports finished and the fixed parser must report blocked with the expected hash.
- [LOW] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:4: Record the expanded requirement in the feature spec. Evidence: FR-014 at specs/018-autonomous-sessions/spec.md:109 covers submitting the final review screen with `answer --keys 1`. The change plan attributes intermediate question tabs, `wait` hashes and free-text selection to that requirement, but the spec does not describe those behaviors.

## change | 2026-12-22T02:28:04Z | sha256 bb4e5277561252ee8f2ba879a660f7dc1b1ceab247aad4e7d538dffa361f6450 | REVISE
summary: The shared parser is the right place for the change. The lowercase matcher still accepts ordinary output, two wait tests can run for 540 seconds, and the proposed FR-014 wording omits the unpunctuated label that prompted the fix.
- [MEDIUM] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:8: Require the witnessed navigation and tab-switch hints in the lowercase footer. Evidence: The optional prefix accepts `Keyboard help · enter to select · esc to cancel` as a complete line. With no numbered options or later input prompt, scripts/st-worker.sh:274 still classifies that line as a question, so `answer --keys 1` can send a key to a done worker. MT6 would miss this case. Match the full footer from line 10 and include the help line in MT6.
- [MEDIUM] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:20: Give MT4 and MT6 the same result-file setup as MT2. Evidence: The stub repeats `done` at tests/test_st_worker.sh:76 and succeeds on resume waits at line 131. Without a result file, MT6 can loop for 540 seconds on both revisions. MT4 can do the same on base if it reaches the tab-2 wait. With a result file, MT6 can assert `finished`, exit 0 and no `screen` line, while MT4 can assert `blocked` immediately on the fixed revision.
- [LOW] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:17: Make MT3 distinguish the exact label matcher from one that also accepts bare `Type something`. Evidence: The lookup at scripts/st-worker.sh:833 takes the last matching option. If the lookalike appears before the genuine option, an overbroad matcher passes MT3. Put the lookalike after the genuine option in an MT3-specific fixture variant so the original capture stays verbatim.
- [LOW] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:10: Correct the label list intended for FR-014. Evidence: The proposed amendment lists `Type something else.` twice. Line 9 and MT3 require `Type something else` without a period as the third accepted form.
- [LOW] specs/018-autonomous-sessions/changes/002-multitab-dialog-answer.md:11: Correct the test placement reference. Evidence: AQ1 starts at tests/test_st_worker.sh:932 and AQ2 starts at line 936. Line 2811 defines `qhashl` beside the QS tests. Name the intended group so the placement instruction is unambiguous.
