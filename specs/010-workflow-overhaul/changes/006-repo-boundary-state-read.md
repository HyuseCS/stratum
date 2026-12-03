# 006 repo-boundary-state-read

What: Fix issue #135. (1) `project_root` in `scripts/common.sh` stops at the first folder that has `.stratum` or `.git` (a folder or a worktree file), the same rule as `hooks/st-phase.py:89-91` and `hooks/st-models.py:52-54`. (2) `scripts/check-prerequisites.sh` reads `feature_directory` from `.stratum/state.json` with python3 `json`, so valid JSON over several lines works.
FRs: none in spec.md covers it (harness bug from issue #135, hosted by this feature like changes 004 and 005). FR-031 sets the test-first rule.
Impact area: core runtime

## Files
- scripts/common.sh - line 10: the loop test becomes `[[ -d "$dir/.stratum" || -e "$dir/.git" ]]`. Use `-e`, not `-d`, so a worktree `.git` file also stops the walk, as `os.path.exists` does in the hooks. The fallback at line 13 stays as it is.
- scripts/check-prerequisites.sh - line 25: replace the `sed | head` with `python3 -I -c` that does `json.load` on `$STATE` and prints `feature_directory` only when it is a string, else an empty string (a missing field or JSON `null` must not print `None`). End the command with `2>/dev/null || true`. The script has `set -e`, so a parse error must not stop it before the "No feature_directory" message at line 26. `-I` stops a `json.py` in the project folder from loading. Lines 26-28 do not change.
- No change to `hooks/st-phase.py` or `hooks/st-models.py`. They already stop at `.git`.
- Other callers of `project_root`: `scripts/resolve-template.sh:8`. It gets the same boundary and needs no edit.

## Tests (written first, must fail before the build)
- tests/test_prereq.sh, P10 - nested repo boundary. `$tmp/outer` has `git init`, `.stratum/state.json` with `{"feature_directory": "specs/001-x"}` and `specs/001-x/spec.md`. `outer/inner` has `git init` and no `.stratum`. Run from `outer/inner/sub` with `--require-spec`. Expect exit 1 and the text "Run st-define first". Before the fix it exits 0 with `REPO_ROOT` = outer. Also check `outer/wt`, which has only a `.git` file (`gitdir: x`): from `outer/wt/sub`, expect exit 1 and the text `outer/wt/.stratum/state.json`. From `outer/inner/sub`, `resolve-template.sh plan` returns the plugin template although `outer/.stratum/templates/plan.md` exists. The control check runs from `outer/plain/sub` (no `.git`) and expects exit 0 and `REPO_ROOT` = `$tmp/outer`. - `bash tests/test_prereq.sh`
- tests/test_prereq.sh, P11 - state.json in the issue's split form (`{\n  "feature_directory":\n    "specs/001-x",\n  "phase": null\n}`) in `$proj`. Expect `--require-spec` exit 0 and `FEATURE_DIR` = `$feat`. Before the fix: exit 1, "No feature_directory". - `bash tests/test_prereq.sh`
- tests/test_prereq.sh, P12 (guard, passes before and after) - state.json is `{bad`. Expect exit 1 and the text "No feature_directory". This proves that `set -e` does not exit without a message when the python parse fails. Also `{"feature_directory": null}` with `--paths-only`: exit 1 and "No feature_directory" (fails before the fix only in the python form, guard against printing `None`). - `bash tests/test_prereq.sh`
- Full command: `bash tests/test_prereq.sh && python3 tests/test_phase_hook.py && python3 tests/test_model_hook.py`

## Risks
- If python3 is not installed, the read gives an empty value and the error is "No feature_directory". This message is not correct, but the hooks need python3 anyway.
- A folder with a `.git` and no `.stratum` under a stratum project now resolves to that inner folder. This is the intended change and matches the hooks.
