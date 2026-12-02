## plan | 2026-11-09T14:32:51Z | sha256 550dfbd47405f5bf0ea41fe4112a86730f1033858d62e19798ae890e16c8ff07 | APPROVED
summary: The plan is appropriately scoped: it unifies local and saved-machine startup, reuses the default workspace tab, preserves existing worker lookup, and combines related implementation work. No material simplification or task consolidation is needed. Correctness, coverage, and risks were outside this review.

## plan | 2026-11-09T15:04:35Z | sha256 7754d531eec5651a5d49e2f4cee3d419d29686e5e0fa333dac1dc99debc9f67d | WAIVED
reason: Inspect fixes F2-F10 and the D16 spec exception only; no task added or removed, no approach change

## decisions | 2026-11-09T15:48:34Z | /advisor
summary: advisor approves all 13 small decisions; record at Close: tabname on an orchestrator checkout of a worker branch takes the worker name, and C.UTF-8 may be missing on a host (laptop by-hand step); 6cf29a5 needs a review

## diff | 2026-11-09T15:54:54Z | /advisor
summary: advisor approves 1efed67: close needs the worker tab, list stops on no workspaces array and prints - for an empty label

## plan | 2026-11-10T00:56:21Z | sha256 988715b98b2c9a5061fb4289bacec545a650b142df89dd6dee4c89c31c82f4ba | REVISE
summary: Two opportunities to simplify the build. Review limited to planning; no files changed or tests run.
- [LOW] specs/020-worker-workspaces/tasks.md:138: Reorganize T024–T027 into two test-first implementation units: branch lookup first, then naming and marker lifecycle. Evidence: T024 and T025 deliberately remain red across both implementation tasks, and all four tasks edit the same two files sequentially. Pairing each implementation with its relevant fixture changes and tests would provide smaller, independently reviewable checkpoints without changing scope.
- [LOW] specs/020-worker-workspaces/plan.md:230: Allow one shared worktree-selection expression for find_worker and list instead of prescribing the same selection twice. Evidence: The plan specifies path-first, legacy-branch fallback selection in find_worker and repeats it for list, while its helper limit allows only goalp. Sharing just this selection would reduce duplicated logic while leaving each caller's output and failure handling separate.

## plan | 2026-11-10T01:25:14Z | sha256 76fbcea25fe1b4262ec9becd1a971d4d29459006a4e0a037b3923487ff69053c | WAIVED
reason: Round 3 Inspect fixes F1-F8, F10 and decisions D34-D36 only; no task added or removed

## diff | 2026-11-10T03:43:17Z | /advisor
summary: advisor approves a15bedf..HEAD: unset of name flags, ownbr refusal in result and close, guard removal after the close

## change | 2026-12-01T14:14:50Z | sha256 bbbe40061b88113c8b77362df0f00108fc324f9789f44d56a204ce4f73f9eccc | REVISE
summary: Checking placement before starting Codex is the right approach. The plan needs a reliable way to identify the tab’s workspace, safe cleanup when the create reply is incomplete, and a test that exercises headless fallback through the advisor.
- [HIGH] specs/020-worker-workspaces/changes/001-codex-tab-workspace-check.md:58: A missing workspace field would close a correctly placed tab and send the review headless. Evidence: The plan acknowledges that `.result.tab.workspace_id` is undocumented for `tab create`. `jget` returns an empty string for a missing field, so the proposed comparison treats an unknown location as a mismatch. Updating both fixtures to supply the field would hide that regression. When the field is absent, look up the returned tab ID in `herdr tab list`, whose workspace field Stratum already uses at scripts/st-worker.sh:292. Cover a correctly placed tab whose create reply omits the field.
- [MEDIUM] specs/020-worker-workspaces/changes/001-codex-tab-workspace-check.md:11: The proposed check can close an unvalidated tab ID or skip cleanup of a known misplaced tab. Evidence: scripts/st-codex-agent.sh:76 exits on a missing pane, while line 84 validates `$made` after the proposed close. A reply with a pane and malformed tab ID therefore reaches `tab close`. A reply with a valid misplaced tab ID and no pane exits before logging or cleanup. Validate `$made` before using it as a close target, then check placement before requiring the pane for agent startup. Cover both partial replies.
- [MEDIUM] specs/020-worker-workspaces/changes/001-codex-tab-workspace-check.md:19: A failed close leaves the misplaced tab open without telling the operator. Evidence: The proposed command discards the output and status of `herdr tab close`. If cleanup fails, the advisor prints the same mismatch message as after successful cleanup, and a retry can leave another tab behind. Preserve the mismatch diagnostic and include the tab ID and cleanup failure on the same ERROR line, since scripts/st-advisor.sh:263 prints only the last ERROR line.
- [MEDIUM] specs/020-worker-workspaces/changes/001-codex-tab-workspace-check.md:52: C27 stops before the caller behavior promised by the change. Evidence: C27 invokes the helper directly. It can establish exit 1, but only scripts/st-advisor.sh:263 and :273 print the diagnostic and run headless Codex. Add a mismatch case to tests/test_advisor_matrix.sh that checks the workspace error, one headless invocation, no tab-agent start or prompt, and the final `codex: headless (Codex tab failed)` line.

## diff | 2026-12-02T01:30:41Z | /advisor
summary: /advisor on #130 diff: plan steps followed, no defect; asked for branch+PR, tabs folder reader grep (none found), real herdr tab close syntax (matches)
