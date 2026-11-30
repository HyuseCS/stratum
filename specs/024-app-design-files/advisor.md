## plan | 2026-11-30T13:48:45Z | sha256 d53fab1bc132d603bb04b6b34c9ffd15d1c13c04bad143515a85bab8ae6a21e3 | REVISE
summary: Keep the FigCraft launcher work parallel. The design-lane edits and the final automated checks can each be done in one pass.
- [MEDIUM] specs/024-app-design-files/tasks.md:34: Fold T007 and T009 into the test task T001, then apply the final Saved design and Files wording in T002. Evidence: T002 deliberately omits the two app-selection lines that T008 adds later and installs a Files paragraph that T010 replaces. T001, T007 and T009 also edit the same phrase-test block. Writing all three stories’ failing rows first preserves the test-first sequence and removes two return trips to the same files.
- [LOW] specs/024-app-design-files/tasks.md:60: Merge T006’s compatibility checks into T011’s final automated check. Evidence: T006 changes no files, and T011 already runs the same three test scripts after both implementation tracks finish. Carry T006’s diff check and its named legacy assertions into T011. T012 can then focus on the live two-app run that requires an operator.

## plan | 2026-11-30T13:58:49Z | sha256 e4266eb0dab4ede561022696bf4ab6c0bd1895a39183dd7d7607303ed8c62940 | APPROVED
summary: The revised plan applies the final design-lane wording in one pass and lets the FigCraft launcher work proceed in parallel. T006 consolidates the compatibility checks, and T007 gives the operator a distinct live two-app release check.

## plan | 2026-11-30T15:10:34Z | sha256 ff79f559c0d7538afab69cd6795ba041f863f43c1e2e15db1586885f190f2741 | REVISE
summary: Two changes would simplify the expanded plan: compute the migration preview once and fold the README edit into the task that documents the update workflow.
- [MEDIUM] specs/024-app-design-files/contracts/update-text.md:65: Have the existing update script compute one migration preview that the skill can show for approval and use to prepare each app’s trim instructions. Evidence: The migration recipe calls for a filesystem search per page, then has the skill assemble page IDs per app after approval. A read-only preview command in scripts/st-update.sh could enumerate app paths once and return page IDs grouped by app, with reasons for skipped pages. The skill could use those same groups for the question and the copy step. A fixture could exercise the grouping directly.
- [LOW] specs/024-app-design-files/tasks.md:51: Merge T010’s README sentence into T009. Evidence: T010 owns one sentence describing the migration that T009 documents. T003 already defines the README assertion alongside the workflow assertions, and both implementation tasks run test_update_rules.sh. One task can update the skill and its user-facing note, then check all of those assertions together.

## plan | 2026-11-30T15:14:26Z | sha256 1f94eb3d8dcef34469d85e9f3a84c95bb7b4a34e87b934b73da0eb3e97677b7f | WAIVED
reason: REVISE had only MEDIUM and LOW findings; both applied as fixes (migration preview in st-update.sh, T010 merged into T009)

## decisions | 2026-11-30T15:52:11Z | /advisor
summary: S1-S17 pass; S3 and S14 misses fail safe (restart or page stays in root file)

## diff | 2026-11-30T15:52:11Z | /advisor
summary: 1e60c64..HEAD: empty-screen guard present (pin with one case); run tests naming changed paths (all 18 green); design-tool.md swap list lacks st-update.sh and st-update/st-sync skills, left for Close
