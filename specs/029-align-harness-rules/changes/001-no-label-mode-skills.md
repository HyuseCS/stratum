# 001 no-label-mode-skills

What: A typed mode or settings skill (`/stratum:st-ponytail`, `st-ponytail-help`, `st-shape`, `st-theme`, `st-model`) no longer gets a `[st-<name>]` reply label from the phase hook (issue #166). The label then comes from the next rule: the lane label, the running `st-build`/`st-worker` label, or no label.
FRs: none (issue #166). FR-008 and contract C1 cover the Design label, which this change keeps.
Impact area: core runtime

## Files
- hooks/st-phase.py - add `NO_LABEL = ("ponytail", "ponytail-help", "shape", "theme", "model")` after `HELD` (:21). At :365 change `elif name and name not in PHASES:` to `elif name and name not in PHASES and name not in NO_LABEL:`. No other line changes: the name match at :176-179, state writes, per-checkout risk, design phase handling, HELD and the 037 grant/auto-gates logic stay as they are. No code comments.
- tests/test_phase_hook.py - add `test_mode_skill_has_no_label` next to `test_typed_skill_labels_its_reply` (:276).
- README.md:317 - change "`[st-<name>]` on the reply to a typed Stratum skill" to name the exception: no label for the mode and settings skills `st-ponytail`, `st-ponytail-help`, `st-shape`, `st-theme` and `st-model`.
- DESIGN.md:326 - add the same exception to "Any other Stratum skill typed as a prompt labels that one reply `[st-<name>]`."

## Tests (written first, must fail before the build)
- tests/test_phase_hook.py `test_mode_skill_has_no_label`:
  - Red: for each name in `ponytail full`, `ponytail-help`, `shape`, `theme`, `model`: `self.write_state(feature_directory="specs/001-x", phase="done", lane="none")`, `before = self.raw()`, then `self.prompt("/stratum:st-<name>").strip()` equals `""`, and `self.raw()` equals `before`. At base 2840c19 each prompt gave `Start your reply with [st-<name>].`
  - Guard: with `phase="build", lane="full"`, `/stratum:st-ponytail full` gives `Start your reply with [Full lane | Build].` (via `self.context(..., "UserPromptSubmit")`).
  - Guard: with `phase="done", lane="none", skill="st-worker", skill_session="s1"`, `/stratum:st-ponytail full` gives `Start your reply with [st-worker].` and the state does not change.
  - Guard: with `phase="done", lane="none"`, `/stratum:st-ponytail-review` still gives `Start your reply with [st-ponytail-review].` (an exact-name list, not a prefix match).
  - Command: `python3 tests/test_phase_hook.py PhaseHookTest.test_mode_skill_has_no_label PhaseHookTest.test_typed_skill_labels_its_reply`
- Full suite after the build: `python3 tests/test_phase_hook.py`

## Risks
- `st-ponytail-audit`, `st-ponytail-debt`, `st-ponytail-review` and `st-autonomous` keep their label (not asked; st-autonomous is frozen under #161 L5 / #174).
