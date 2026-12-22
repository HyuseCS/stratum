# 002 multitab-dialog-answer

What: `st-worker.sh answer` and `wait` refuse "not blocked: done" on multi-tab AskUserQuestion dialogs. Their footer is lowercase, so `anchor()` misses it. Their free-text option reads "Type something else", so `--text` also fails. Accept the one witnessed lowercase footer line, and the three free-text labels.
FRs: FR-014 (AskUserQuestion screens count as a question, also when herdr says done)
Impact area: core runtime

## Files
- scripts/st-worker.sh:259 (`/Enter to select/` stays at :258) - in `anchor()`, keep `/Enter to select/` unchanged. Add a second match for the exact witnessed footer line only: `/^[[:space:]]*↑\/↓ to navigate · ←\/→ to switch · enter to select · esc to cancel[[:space:]]*$/ { a = NR }`. No optional prefix.
- scripts/st-worker.sh:834 - in the `--text` matcher, change `Type something\.` to `Type something(\.| else\.?)`. It accepts "Type something.", "Type something else." and "Type something else". Bare "Type something" does not match. Line 834 error text stays.
- specs/018-autonomous-sessions/spec.md FR-014 - amend (in the Build, not by this plan): intermediate question tabs of a multi-tab dialog (lowercase footer `↑/↓ to navigate · ←/→ to switch · enter to select · esc to cancel`) count as a question; the `wait` screen hash is the block ending at that footer; the free-text option labels are "Type something.", "Type something else." and "Type something else" (no period).
- tests/test_st_worker.sh - add the lowercase-footer hash helper `mqhash` next to `qhash` (line 339). Add fixture `mtpane` (verbatim worker-p2 capture, unchanged). Add the tests MT1-MT6 in the AQ group (AQ1 at line 932, AQ2 at line 936). Reuse mk, states, run, check, cnt, hascall.

## Tests (written first, must fail before the build)
All run with `bash tests/test_st_worker.sh`. MT2, MT4 and MT6 use the same result-file setup (as near line 647). No 540 s wait on either revision.
- MT1 - `answer --keys 1` on the fixture with `states done`: exit 0, sends key 1.
- MT2 - `wait` on the fixture with the result file: base says finished at once, the fix says blocked, exit 4, exactly one `screen` line, hash = `mqhash`.
- MT3 - `answer --text "x"` on its own fixture variant. The lookalike option "Type something" is placed AFTER the real "Type something else" option, so an overbroad matcher picks the wrong number and fails. Assert the chosen number is the "Type something else" option, the pasted text, Enter, and exit 0, as AQ1 does. The original capture stays verbatim.
- MT4 - two tabs. After the tab-1 key, switch the pane fixture to a distinct tab-2 question, keep `states done`, with the result-file setup. Assert `wait` is blocked on the fixed revision, returns tab 2's hash, and `answer --screen <tab-2 hash> --keys <n>` sends that key.
- MT5 - `--text` on a variant with "3. Type something else." (period) picks option 3.
- MT6 (negative) - done worker with the result file. The pane has a "Keyboard help · enter to select · esc to cancel" line and a mid-sentence "enter to select" line, and no dialog. Assert `wait` says finished, exit 0, no `screen` line. Also assert `answer` says "not blocked: done" and sends nothing.
- Negative control: MT1-MT5 go red on base fc83a98. MT6 stays green on base and after the fix. Also run MT6 against a substring match `/[Ee]nter to select/` and see it go red.
- All existing AQ/QS/QD/QC/QA tests stay green. AQ4, AQ7-AQ9, AQ13, AQ14, QS11, QS13, QD20 and QC7 pin the not-a-live-dialog cases.

## Risks
- If Claude Code changes the footer wording, the exact match stops working and the refusal returns. The fix is one line.
- Out of scope: the "Interrupted · What should Claude do instead?" `--text` case. AQ7 pins that refusal on purpose.
- Merge order: issue #161 P3 (worktree /home/hyuse/Desktop/stratum-161_p3) also edits scripts/st-worker.sh and tests/test_st_worker.sh. The second to merge rebases.
