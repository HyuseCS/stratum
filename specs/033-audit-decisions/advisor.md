## plan | 2026-12-10T22:29:55Z | sha256 d86ff5557bbbcee29c5417d79ffe21eb8e355b5b0c4af7bfb492d932759c278c | REVISE
summary: Keep the full-suite gate, cut repeated test runs, and give the Flutter cleanup one edit recipe.
- [MEDIUM] specs/033-audit-decisions/tasks.md:99: Trim T011 to the full suite and the post-commit tracked-file check. Evidence: T011 runs the full suite and then repeats quickstart sections 1–4. T003–T010 already exercise the hook, advisor, PR rules, Flutter search, and removals. The check at quickstart.md:50 adds distinct evidence after staging and commit: git ls-files should list only flutter.csv among the audited paths.
- [LOW] specs/033-audit-decisions/tasks.md:79: Have T009 reference the Flutter edit recipe in research.md R4 and the skill wording in plan.md E5. Keep its owned paths and test command in the task. Evidence: research.md:25 already names the tables, branches, helper, and replacement call. plan.md:94 and T009 repeat those instructions. T007 already demonstrates the shorter pattern by referring to E1 and E2 for its edits.

## plan | 2026-12-10T22:56:52Z | sha256 27313482ed298ca8ccdb76d3e7f22ef3bfd882fed7a618183253d8be34f0fcfd | WAIVED
reason: Only fixes of findings: Codex MEDIUM/LOW (shorter T009, T011) and Inspect F1 (core.py range) and F2 (old st-pr step 4 gone check). No story, task or file list change.

## decisions | 2026-12-11T01:44:48Z | /advisor
summary: B1-B15 no blocker; keep relative sf (B8/B15); name B9/B10 on Built line; run end diff pass from 613324b

## diff | 2026-12-11T01:45:50Z | /advisor
summary: 613324b..HEAD: no HIGH; st-pr headRefOid stop and close-and-new sound; pins within 5 words
