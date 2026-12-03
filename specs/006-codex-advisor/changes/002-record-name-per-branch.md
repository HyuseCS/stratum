# 002 record-name-per-branch

What: Fix issue #137. The `review` point names its record file from the branch with `/` changed to `-`, so `feature/ui` and `feature-ui` share `.stratum/advisor/feature-ui.md`. Give each branch a reversible file name: percent-encode `%` and `/`.
FRs: specs/017-st-advisor FR-007 (the review record path). This change replaces its "each `/` becomes `-`" rule (see F1). No FR in specs/006-codex-advisor/spec.md names the review record file.
Impact area: core runtime

## Design

- D1 encoding: `%` to `%25` first, then `/` to `%2F`. In bash: `slug=${slug//[%]/%25}` then `rec=$main/.stratum/advisor/branch/${slug//\//%2F}.md`. Order matters: `/` first is not reversible. Checked with `bash -c` (bash 5.3): `a%2Fb/c` gives `a%252Fb%2Fc`.
- D2 old records: do not rename, move or delete old files. New records go to the new folder `.stratum/advisor/branch/` (round 3), so no new name can match an old file in `.stratum/advisor/`, and every old file stays unchanged. Every branch starts a new file. An old `feat-x.md` from branch `feat/x` stays readable as it is. A move is not possible: `feat-x.md` cannot tell `feat/x` from `feat-x`. Nothing in code reads the record by name: skills/st-advisor/SKILL.md reads the path from the printed `record:` line.
- `$rec` is used as a test operand (scripts/st-advisor.sh:135, :207), a redirect target (:207), a printf argument (:208) and python argv (:281). None of these expands `%`, so `%` in the path is safe. The symlink guard at line 135 also checks `.stratum/advisor/branch`. The path cannot leave `.stratum/advisor/branch/`: no `/` survives, and git ref rules forbid `..`.

- D3 branch name: read the full ref with `git symbolic-ref -q HEAD` and remove the `refs/heads/` prefix. `--short` prints `heads/topic` when a tag is also named `topic` (checked by the orchestrator), so the file name changed when a tag was added.

## Files
- scripts/st-advisor.sh:132-134 - the `slug=` line reads `git symbolic-ref -q HEAD` and removes `refs/heads/` (detached HEAD fallback unchanged). Add the `%` line after it, and change `${slug//\//-}` to `${slug//\//%2F}` in the `rec=` line. Detached HEAD (short id) is not changed by the encoding.
- tests/test_advisor.sh - new checks and one changed check (below).
- specs/006-codex-advisor/spec.md, specs/006-codex-advisor/plan.md - no edit. They cover `specs/<feature>/advisor.md` only and do not state the review record name rule.

## Tests (written first, must fail before the build)

All in the `rv` review block of tests/test_advisor.sh, after the `feat/x` check (line 555) and before the detached-HEAD check (line 588 as built). `rm -rf "$rdir"` before each case. Go back to `feat/x` (or `main`) after the cases so the detached-HEAD check keeps its `sid`. The four new cases check rc 0 and the exact `record:` line. The changed feat/x case checks the file, one review header, APPROVED, and no `feat-x.md`.
- Change line 555: "FR-007 branch feat/x writes feat%2Fx.md" - `[ -f "$rdir/feat%2Fx.md" ]`, one APPROVED record, and `[ ! -e "$rdir/feat-x.md" ]`. Red now: old code writes `feat-x.md`.
- Issue #137 repro: `checkout -b feature/ui`, `rrun "$c1"`, keep `out1`; `checkout -b feature-ui`, `rrun "$c1"`, keep `out2`. Check: `record: $rdir/feature%2Fui.md` in `out1`, `record: $rdir/feature-ui.md` in `out2`, the two `record:` lines differ, and each file has exactly 1 `^## review | ` header. Red now: both runs write `feature-ui.md` (2 headers, no `feature%2Fui.md`).
- `a/b` and `a%2Fb` get different files: run on branch `a/b`, then on `a%2Fb`. Check: `record: $rdir/a%2Fb.md` in the first output, `record: $rdir/a%252Fb.md` in the second, `a%252Fb.md` exists, each file has exactly 1 review header, and no `a-b.md`. Red now: old code writes `a-b.md` and `a%2Fb.md`, so `a%252Fb.md` is missing.
- Legacy file kept: `rm -rf "$rdir"`, `mkdir -p "$rdir"`, write `legacy\n` to `$rdir/feature-ui.md`, copy it to `$tmp/legacy.ref`, run on `feature/ui`. Check: `cmp -s "$rdir/feature-ui.md" "$tmp/legacy.ref"` and `feature%2Fui.md` has 1 review header. Red now: old code appends to `feature-ui.md`.
- Tag with the branch name: on branch `topic`, add tag `topic`, run. Check: `record: $rdir/topic.md`, and no `heads%2Ftopic.md`. Red now: `--short` gives `heads/topic`, so old code writes `heads-topic.md`.
- Unchanged and still green: "FR-007 linked worktree writes into the main checkout" (`wtb.md`, no `/`), the detached-HEAD check, the `main.md` checks, and both symlink checks.

Gate command: `bash tests/test_advisor.sh && bash tests/test_advisor_waive.sh && bash tests/test_advisor_config.sh`
Regression run, same result as before the fix: `bash tests/test_advisor_matrix.sh`

## Stale docs (not owned, sent to the orchestrator)
- specs/017-st-advisor/spec.md:106 and :121 (FR-007 "Each `/` in the branch name MUST become `-`")
- specs/017-st-advisor/data-model.md:8 (slug rule) and :11 ("`feat/x` and `feat-x` share one record file")
- specs/017-st-advisor/plan.md:47 and :77 (T004 says "`/` becomes `-`")
- specs/017-st-advisor/research.md:9 (slug decision)
- specs/017-st-advisor/decisions.md:5 (D13)
- specs/017-st-advisor/tasks.md:17 (T001 `feat/x` writes `feat-x.md`) and :20 (T004 `/` to `-`)
- tests/test_advisor_matrix.sh:577 builds the record path with the old rule `${br//\//-}`. Its branch is the `git init` default (matrix:43, not pinned, `main` here), so R5 (line 598, reads `$rrecf`) stays green while that default has no `/` or `%`. The formula is stale but not wrong for that branch.
- specs/022-worker-monitors/research/codex-before-decision.md:81 states the old rule (`<branch with / as ->.md`).
- specs/006-codex-advisor/spec.md:120 (FR-007) and :134, plan.md:34, contracts/advisor.md:228 name only `<feature>/advisor.md`. The `review` point (017) writes to `.stratum/advisor/`. Pre-existing, not from this change.

## Findings
- F1: specs/017-st-advisor/spec.md:121 (FR-007, a MUST) and specs/017-st-advisor/decisions.md:5 (D13) state the opposite rule. Spec 017 needs an edit with this merge, or the code and the spec disagree.

## Codex (REVISE, sha256 ec05fd69)
- HIGH old-record collision: an old branch named literally `a%2Fb` wrote `a%2Fb.md`; branch `a/b` now appends to it. First accepted at the gate. Round 3 (user rule: a HIGH is fixed, never accepted): fixed with the `branch/` folder. Test row "FR-007 legacy a%2Fb.md keeps its bytes after a review on a/b"; R5 in tests/test_advisor_matrix.sh reads the new folder.
- MEDIUM 255-byte name limit after encoding: dropped. Long names already fail today; it needs about 85 `%` or `/`.
- MEDIUM tag with the same name: fixed as D3.
- MEDIUM matrix R5 uses the old rule: stays green (its branch has no `/`). Not owned; in the stale list.
- LOW 017 tasks.md: added to the stale list.

## Risks
- R1: Old records from branches with `/` stay under the old name. A user who looks for them by branch name finds the new, shorter file. Accepted by D2.
- R2: A file name with `%` can look odd in a file list. No code reads it by name.
