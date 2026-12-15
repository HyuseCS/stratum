## plan | 2026-12-14T14:36:59Z | sha256 3c557c1f4ad4c40d31cf5d05a80a3c7d2d15cb2448171e0fef83f41c32cc7058 | REVISE
summary: The four stories can keep their test-first workflow with fewer task handoffs. Two smaller changes would also keep unrelated tests green and avoid repeating Owns validation.
- [MEDIUM] specs/035-goal-loop-batch1/tasks.md:146: Merge each story’s test and build tasks into one task. Record the expected red result before implementation, then commit the story when its green command passes. Evidence: Each build task immediately consumes its paired test task. Separate red commits add four handoffs without enabling parallel work. SC-002 requires evidence that each part’s test failed before its fix. The final suite and three release checks can keep their existing boundaries.
- [LOW] specs/035-goal-loop-batch1/tasks.md:38: Make the headless test stub extract the brief path from both prompt forms, and let H1 enforce the exact new wording. Evidence: T001 predicts that M5 and M6 will fail solely because the new stub stops finding the brief in the old prompt. Those cases check model selection. Matching the shared `read <path> first and follow it` suffix with an optional final period keeps those checks green while H1 still fails on the old prompt.
- [LOW] specs/035-goal-loop-batch1/tasks.md:72: Split the worktree symlink check from the base-commit checks so `adopt` can run each once. Evidence: The first `chkowns` call already parses the Owns list and validates it against the base commit. T004 calls the whole function again after the worktree is known, repeating the parse and Git lookups for every nested path. At that point only the worktree check needs to run, using the paths already in `O`. `followup` can use the same check.

## plan | 2026-12-14T14:42:19Z | /advisor
summary: /advisor REVISE no HIGH: keep test/build pairs (st-plan step 3), take both Codex LOWs; A1 MEDIUM overlap lookup misses adopted worktrees, A2 MEDIUM PASS guidance for callers, A3 MEDIUM st-model/st-status lose the whole-file check, A4 LOW spec assumptions

## plan round 1 | 2026-12-14T14:47:47Z | sha256 151f18eb9669ed72b81d25d83706275078f466289721164568f5c853d5f0cd1d | APPROVED
summary: AGREE. I withdraw the MEDIUM finding. Keep all four pairs because skills/st-plan/SKILL.md:29 requires a test task before its build task. Leave commit handling to st-build. Its current rule at skills/st-build/SKILL.md:34 calls for a commit per task, including the red test task.

## plan talk | 2026-12-14T14:47:55Z | 1 rounds
rounds: 1
agreed: keep the four test/build task pairs (st-plan step 3; Codex withdrew its MEDIUM); stub matches both prompt forms so M5 and M6 stay green (Codex LOW); a separate worktree symlink check on O for adopt and followup (Codex LOW); /advisor A1 overlap lookup by branch from git worktree list, A2 PASS guidance and a quickstart probe of the && echo PASS form, A3 st-model and st-status read a warning too, A4 spec Assumptions corrected
compromises: none needed
to user: none
calls: 1

## plan | 2026-12-14T15:32:55Z | sha256 7747a9db27a7e678ba1657591063ab77fe7577bcd70b22df3cdcae081d7d4d7a | REVISE
summary: Keep the test/build pairs. One small change to T006 would simplify the models hook’s combined denial and warning response.
- [LOW] specs/035-goal-loop-batch1/tasks.md:108: In T006, extract the capped problem-text formatter from `deny()` and use it for both the denial reason and `systemMessage`. Assemble both fields before printing the JSON response once. Evidence: `hooks/st-models.py:33` currently truncates the problem list, joins its lines and immediately prints the denial. Contract C4 now requires a response that can contain two independently capped lists with different closing sentences. A shared formatter lets each field keep its own wording while implementing the ten-line rule once.

## plan | 2026-12-14T15:35:23Z | /advisor
summary: /advisor pass, no HIGH or MEDIUM: take the Codex LOW shared formatter in T006 builder prompt only; recheck second Inspect findings before the gate; full suite at base before T001

## decisions | 2026-12-14T16:12:25Z | /advisor
summary: /advisor pass on US3 US4 decisions: all 7 hold; Open line adds G14 deny+systemMessage display unchecked live and st-worker bad model only warns

## decisions | 2026-12-14T23:44:07Z | /advisor
summary: US1+US2 decisions pass; MEDIUM: C6 lacks the one-at-a-time sentence (fix at Close); check trailing-slash Owns refusal against folder Owns use

## diff | 2026-12-14T23:58:20Z | /advisor
summary: 79b30d0..df39a9f pass; LOW: overlap check is exact text, folder vs file not matched (known limit); empty Owns path accepted as at base
