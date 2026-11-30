## plan | 2026-11-30T14:34:10Z | sha256 827eb70e1b76ac789e0d2aab4d2bd39c6ad9f65a57f1ed7178c46a5faf8504cf | REVISE
summary: Keep the four stories and their acceptance checks. Simplify the work by running the stories sequentially, batching the phrase-test controls, and removing a duplicate final test run.
- [MEDIUM] specs/026-program-record/tasks.md:102: Run US1 through US4 in order and drop the two-track schedule. Evidence: D74 assigns one worker. Each track deliberately makes a phrase suite red, while every build checkpoint runs both tracks’ suites through <RD>. Finishing one story before starting the next lets the worker verify each checkpoint without coordinating the other track’s test state.
- [LOW] specs/026-program-record/tasks.md:90: Batch negative controls N1 through N7 in one scratch copy and keep N8 as a separate hook check. Evidence: T010 calls for eight fresh repository copies. N1 through N7 each change a distinct contract line, and both shell suites report failures by row and continue checking. Running each shell suite once on the combined edits can produce all seven named failure lines.
- [LOW] specs/026-program-record/tasks.md:91: Remove <TC> from T011 and keep <RD> plus the changed-file check. Evidence: All four commands in <TC> already run inside <RD>. T011 runs them again immediately against the same files.

## plan | 2026-11-30T14:47:12Z | sha256 aeea4d3ee16a434b4c28402df968a9d977ae13553df36f1ee4a5d62feb26c39e | WAIVED
reason: Inspect fixes F1-F8 only: Full-only report flag, release status at Close, redo rule, name form, more manual steps, wording; no story, task or file added

## decisions | 2026-11-30T15:00:59Z | /advisor
summary: US1 small decisions OK; record spec/plan 'no specs/programs/ folder' wording as Close drift, not kept

## decisions | 2026-11-30T15:06:44Z | /advisor
summary: US2 small decisions OK; spec US2 AC5, plan st-plan row and security note go to Close drift

## decisions | 2026-11-30T15:23:45Z | /advisor
summary: US3/US4 decisions OK except own-report wording in Close open-item rule: name the excluded report; check M6, M8, M10

## diff | 2026-11-30T15:28:15Z | /advisor
summary: Close open-item line reads two ways; revert to plain rule plus a separate 'ignore this feature's own old report' sentence
