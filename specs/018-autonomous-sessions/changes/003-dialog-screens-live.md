# 003 dialog-screens-live

What: the live test of change 002 (Claude Code 2.1.354, 2026-12-22) showed three dialog screens that `st-worker.sh` still refused. Each refusal sent no wrong key, but the script could not finish a multi-tab dialog.
FRs: FR-014
Impact area: core runtime

## Faults
- F1 - The Submit tab has no "Ready to submit your answers?" line and no "Review your answers" heading. `wait` printed no `screen` line and `answer --keys 1` refused.
- F2 - After the free-text key the footer is `enter to submit · ctrl+g to edit in <editor> · esc to cancel`. `answer --text` typed the text and sent no Enter.
- F3 - The one-question dialog has the lowercase footer without `←/→ to switch · `. `wait` and `answer` saw no question.

## Files
- scripts/st-worker.sh - `anchor()`: the `←/→ to switch · ` part is optional (F3), and the Submit tab is a `review` block from its tab bar line (F1). New `field()`: the selected option is the free-text one, it holds text, and the text-field footer is below it. The check before Enter takes `qblock` or `field` (F2).
- tests/test_st_worker.sh - MT8 to MT11. The fixtures copy the captured screens.
- specs/018-autonomous-sessions/spec.md FR-014, specs/008-herdr-workers/contracts/script.md.

## Tests
- MT8 to MT8f - Submit tab: the hash, the key with `--screen`, a changed answer, no `--screen`, `--text`, and no `screen` line when the tab bar is cut, has no rule line, shows twice, or has a prompt line below it.
- MT9, MT9b - one question: `wait` and `answer --keys`.
- MT10 - the text field with two editor names and with no editor part: text and Enter.
- MT11 to MT11e (negative) - no Enter for an empty field, another option, a permission dialog or an input box below, or prose.
- Negative controls: without the tab bar check MT8f goes red, without the prompt line check MT8f goes red, without the empty field check MT11 goes red, without the option check MT11 and MT11b go red.
- Live, with the script only: a two-question dialog (key, typed text, Submit) and a one-question dialog (typed text).

## Not covered
- Multi-select questions and a pane so narrow that the footer wraps were not tested.
