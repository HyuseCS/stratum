# 001 real-review-screen

What: `st-worker.sh` also sees the real Claude Code "Review your answers" Submit screen. That screen has no `Ready to submit your answers?` line and no `Enter to select` line, so today `wait` and `watch` print no `screen` line and `answer --keys 1` says `not blocked: done` (i118 and i120 stalled). The real form is a new, separate case. The `Ready` form stays as it is today, except that its prompt must now be a whole line. `answer --text` sends nothing to a pane with any sign of a review screen, and it withholds its Enter when such a sign shows after the paste.
FRs: 022 FR-007 (an answer tied to the screen hash), 018 FR-014 (`answer` sends `1` on the review screen)
Impact area: core runtime

## Files
- scripts/st-worker.sh, two helpers next to `qblock`:
  - `rsign <text>`: true when the text has a line that matches `^[[:space:]]*Review your answers[[:space:]]*$`, `^[[:space:]]*Ready to submit your answers\?[[:space:]]*$` or `^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$`. This is the "any sign of a review screen" test. It also finds a review whose heading scrolled out (the Submit line is still there).
  - The anchor helper, used by `question` and `qblock`. It takes the screen text and prints `<line> <form>` (plus `H` for the real form), or prints nothing and fails:
    - First: more than one whole-line `Review your answers` line, or more than one whole-line `Ready to submit your answers?` line, fails (QS19). An answer line can hold a label alone.
    - Real form first. All of these must be true:
      - `H` = the last line that matches `^[[:space:]]*Review your answers[[:space:]]*$`.
      - `F` = the first line below `H` that matches `^([[:space:]]|❯)*1\. Submit answers[[:space:]]*$`, and the line after `F` matches `^([[:space:]]|❯)*2\. Cancel[[:space:]]*$`.
      - No line after the Cancel line is an option line (`^([[:space:]]|│)*(❯[[:space:]]*)?[0-9]+\.[[:space:]]`).
      - No whole-line `Ready to submit your answers?` line is below `H`, so the old `Ready` fake stays on the `Ready` path. An `Enter to select` footer below the Cancel line is allowed (QS16). A live question below Cancel fails the option-line rule (QS14). `Enter to select` or `Ready to submit your answers?` words inside an answer line between `H` and `F` are allowed. A `❯` line that is not an option between `H` and `F` means `H` is old, and the real form does not count (QS18).
      - Then it prints `F review H`.
    - Else today's rule with one change. The anchor is the last line that matches `Enter to select` or the whole-line `^[[:space:]]*Ready to submit your answers\?[[:space:]]*$`. Today any line that contains the Ready words counts. For a `Ready` line, `question` keeps today's check that a `1. Submit answers` option line is in the pane. It prints `<line> question` or `<line> ready`. An `Enter to select` anchor fails when a `1. Submit answers` option line is below it (QS13), or when the last numbered option line above it is `2. Cancel` with `1. Submit answers` on the line before it (QS17). A `Ready` anchor fails when the next line that is not empty is not `1. Submit answers`, so a `Ready` label in an answer line does not flip a real review to the `Ready` form (QS20).
    - No heading in the read lines: the real form does not count, and the screen gets no hash from the real form.
- scripts/st-worker.sh `qblock` (:215-226): take `en` and the form from the anchor helper (replaces :217). Keep `live "$en" "$SC"`.
  - `question` and `ready`: build the block as today (the 15 lines that end at the anchor, plus the option lines after a Ready line, empty lines between skipped). QS5 and QS6 stay green with no edit.
  - `review`: `BT` = lines `H` to the `2. Cancel` line, all lines between included.
- scripts/st-worker.sh `question` (:230): keep `readpane && ! grep -qaE "$PERM" "$t"` first. Replace both pattern uses (the presence test and the line number passed to `live`) with the anchor helper on `"$(<"$t")"`. When the anchor finds no block, `question` is true when the visible pane has a review-sign line and `live` passes below the last such line: an open review with no hash reads as blocked with no `screen` line, never as finished (QS21). An old review above an idle `❯` prompt is not a question (QS22, QS22b). A question found only this way sets `RV`, and `answer` refuses it before any key or text with the no-screen-hash line (QS23, AQ20). AQ11, AQ12, AQ19, WD14 and QS15 to QS20 now expect blocked or the no-screen-hash line.
- scripts/st-worker.sh `answer --text`, the key lookup (:597-601), one snapshot. The form check and the `Type something.` lookup use the same text:
  - With `--screen`: the text is the `SC` of the `qblock` call at :587. Check `! rsign "$SC"`, then look up the key in `BT` as today.
  - Without `--screen`: after the `readpane` at :598, check `! rsign "$(<"$t")"`, then look up the key in that same `$t`.
  - On a review sign, print `The pane shows the review screen. Answer it with --keys. Nothing sent.` and exit 1. No key and no text have gone out yet.
  - Before the `q` branch, the same check runs on `SC` for every `--text` path, so a blocked worker on a review with the heading scrolled out gets no paste (AQ20).
- scripts/st-worker.sh `answer --keys` with no `--screen`, whatever `q` is: on `rsign "$SC"`, print `The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent.` and exit 1 before any key (AQ6, AQ10, AQ21, AQ22). `q` comes from the `visible` read, so it can be set while the 40-line `SC` holds a clipped review.
- scripts/st-worker.sh `answer --text`, the Enter after the paste (:605). After the 1 s sleep, read the screen once (`screen`):
  - If that read succeeds and `rsign "$SC"` is true: `fail "Text sent, Enter not sent: the question closed."`. No Enter is sent. The record stays empty, because the `fail` comes before `rec`. This holds for every `--text` path, with or without a question.
  - For a question (`q` set): keep today's `! perm && qblock` check on that same read.
  - With no question (A3, R10b) and no review sign, the Enter goes out as today.
  - A failed read withholds the Enter with the same closed line, on every path (QC9).
- specs/022-worker-monitors/contracts/st-worker-cli.md:
  - :16: add the real form. It is a lone `Review your answers` line in the read lines, then below it `1. Submit answers` and `2. Cancel` as the last option lines. No whole-line `Ready to submit your answers?` line may be below the heading. An `Enter to select` footer below `2. Cancel` is allowed. Its block is the heading line through the `2. Cancel` line. With no heading in the read lines, the real form gives no hash. The `Ready` prompt counts only as a whole line (only spaces around it).
  - The `answer --text` items (:23-24): add the review-sign rule (the three line forms above). Before any key or text, `--text` checks the screen read of the state check, and, without `--screen`, the pane read that gives the `Type something.` key. On a review sign, it prints `The pane shows the review screen. Answer it with --keys. Nothing sent.`, exits 1 and sends nothing. `--keys` with no `--screen` refuses a review sign the same way, with `The pane shows a review screen with no screen hash. Answer it in the worker pane. Nothing sent.` After the 1 s wait, a failed read or a review sign on the screen withholds the Enter and gives the closed line, also when there is no question.
  - Move the line refs `scripts/st-worker.sh:576` (never check) and `:604` (the 1 s sleep) to their new line numbers.
- specs/008-herdr-workers/contracts/script.md:276: name the real form (a lone `Review your answers` heading with the `1. Submit answers` / `2. Cancel` options below it) next to `Enter to select` and `Ready to submit your answers` as an open question anchor.
- No other code or doc names the phrase (`grep` over `agents/` and `docs/`). No negative-control `sed` row (NC1 to NC21) keys on the lines that change. No `decisions.md` entry.

## Tests (written first, must fail before the build)
Command: `bash tests/test_st_worker.sh`

New fixtures next to `reviewpane` (:918):
- `realreview`, from the i120 screen: `'❯ fix the #120 inspect'`, `"$rule"`, `'←  ☒ Fork loads  ☒ Bare RN  ✔ Submit  →'`, `''`, `'Review your answers'`, `''`, `' │ ● F3 (#120 inspect): 4 of the 5 forks keep their upstream descriptions, so'`, `' │   do?'`, `'   → Add the line (Recommended)'`, `' │ ● F13 (#120 inspect): Change D67?'`, `'   → Web files only (Recommended)'`, `''`, `'❯ 1. Submit answers'`, `'  2. Cancel'`, `'──────── worker-i120 ─'`. The `❯` prompt above the rule catches a `live` call with an empty line number.
- `rhash <file>` = `sed -n '/^Review your answers$/,/^  2\. Cancel$/p' <file> | sha256sum | cut -c1-12`.
- `enterreview` = `realreview` with two answer lines put in before the F13 line: `' │ ● F5 (#120 inspect): Should the hint say Enter to select?'`, `'   → Yes (Recommended)'`.
- `readyreview` = `realreview` with two answer lines put in before the F13 line: `' │ ● F6 (#120 inspect): Keep the Ready to submit your answers? line?'`, `'   → Yes (Recommended)'`.
- `truncreview` = `enterreview` with lines 1 to 6 removed (the heading scrolled out, an answer with `Enter to select` is kept).
- `typereview` = `realreview` with `'   → Add the line (Recommended)'` changed to `'   → 1. Type something.'`. `typeready` = `reviewpane` with its answer line changed to `' ● Which folder holds the brief.md? → 1. Type something.'`.

Read counts for the pane swaps (stub, :112): `answer` with `--screen` reads `question` (1), `screen` (2), then the post-paste `screen` (3). Without `--screen`: `question` (1), `screen` (2), the lookup `readpane` (3), the post-paste `screen` (4).

Fail first (red before the build):
- tests/test_st_worker.sh AQ10 - `states done working; realreview`, `answer T004 --keys 1` with no `--screen`: exit 1, the no-screen-hash line, nothing sent. QD19 sends key 1 with `--screen` - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QS8 - `states done; realreview`, `wait T004`: exit 4, one `screen` line, hash = `rhash` - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QS9 - `realreview`, `wrun` (watch, as QS2): exit 4, one `screen` line, hash = `rhash` - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QS10 - `wait` on `realreview` plus a status line `'  ⏵⏵ auto mode on (shift+tab to cycle)'` below: the QS8 hash. `realreview` with `Web files only` changed to `All files`: a different hash - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QD19 - `states done working; realreview`, `answer T004 --screen <QS8 hash> --keys 1`: exit 0, key 1 sent once - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QS11 - `states done; enterreview`, `wait T004`: exit 4, hash = `rhash` of `enterreview`. Today the hash ends at the F5 line - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QD20 - take the QS11 hash, then write `enterreview` with `Web files only` changed to `All files` (an answer below F5), `states done working`, `answer T004 --screen <QS11 hash> --keys 1`: exit 1, `$anotherprompt`, nothing sent (`nosend`). Today the key goes out - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QS12 - `states done; readyreview`, `wait T004`: exit 4, hash = `rhash` of `readyreview`. Today the Ready words inside the F6 answer anchor the hash - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QD21 - take the QS12 hash, then write `readyreview` with `Web files only` changed to `All files` (an answer below F6), `states done working`, `answer T004 --screen <QS12 hash> --keys 1`: exit 1, `$anotherprompt`, nothing sent. Today the key goes out - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ15 - `states done working; typeready`, `answer T004 --text "use main"` (no `--screen`): exit 1, the review-screen line, nothing sent (`nosend`). Today key 1, the text and Enter go out - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ16 - `typeready`, hash from `wait`, then `answer T004 --screen <hash> --text "use main"`: exit 1, the review-screen line, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ17 - `states done working; typereview`, `answer T004 --text "use main"` (no `--screen`): exit 1, the review-screen line, nothing sent. Today `not blocked: done` - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ18 - `typereview`, hash from `wait`, then `answer T004 --screen <hash> --text "use main"`: exit 1, the review-screen line, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QC6 - no `--screen`: `states done working; dialogpane`, `typereview` in `swap.after` at read 2 (the lookup read sees it), `answer T004 --text "use main"`: exit 1, the review-screen line, zero `send-keys` and zero `send-text` (`nosend`). Today the lookup takes key 1 from the answer line and sends it - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QC4 - as QC1: `states done working; dialogpane`, `reviewpane` (Ready form) in `swap.after` at read 2, `answer T004 --screen "$qh" --record "$qrec" --text "use main"`: exit 1, `Text sent, Enter not sent: the question closed.`, key 3 and the text sent, no Enter, no record line. Today the Enter goes out - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QC7 - as QC4 with `truncreview` in `swap.after`: same result, no Enter, no record line. Today the `Enter to select` words in the kept answer pass `qblock`, and the Enter goes out - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh QC8 - the A3 path (no question): `states blocked working`, a pane `'Working on it.'`, `realreview` in `swap.after` at read 2 (the post-paste read), `answer T004 --record "$qrec" --text "use main"`: exit 1, the closed line, the text sent, no Enter, no record line. Today there is no post-paste read, and the Enter goes out - `bash tests/test_st_worker.sh`

Guards (green before the build, must stay green after it, not fail first):
- A3 (:895), R10b (:1101), AQ1, AQ1b, QC1, QC2, QC3, AQ7, AQ8, AQ9, QS5, QS6, QD18: no change. A3 and R10b still send the Enter (no review sign on their pane).
- tests/test_st_worker.sh QC5 - as QC4 with `realreview` in `swap.after`: same result, no Enter, no record line. It is green today only because `qblock` does not see the real form - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ11 - heading not alone on its line: `'42: the Review your answers screen'`, `'❯ 1. Submit answers'`, `'  2. Cancel'`. `answer --keys 1`: exit 1, the no-screen-hash line (a review sign with no block), nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ12 - lone heading with the options only above it: `'❯ 1. Submit answers'`, `'  2. Cancel'`, `'Review your answers'`, `'All set.'`. `answer --keys 1`: exit 1, the no-screen-hash line, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ13 - `realreview` with an input box `'❯ '` below it (`live` guard): exit 1, `not blocked: done`, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ14 - `' Do you want to proceed?'` above `realreview` (PERM guard): exit 1, `not blocked: done`, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh AQ19 - `realreview` with lines 1 to 6 removed (no heading in the read lines): `answer --keys 1`: exit 1, the no-screen-hash line, nothing sent - `bash tests/test_st_worker.sh`
- tests/test_st_worker.sh WD14 - as WD3: `states working`, a pane that prints `'Done. The menu has:'`, `'❯ 1. Submit answers'`, `'  2. Cancel'` with no heading, `STUB_FAIL="agent wait" STUB_FAIL_CODE=timeout run bash "$script" wait T004`: exit 4, `state blocked`, no `screen` line (a review sign with no block reads as blocked, even while working) - `bash tests/test_st_worker.sh`

## Risks
- The i120 sample comes from `agent read --source visible`. `qblock` reads `recent-unwrapped --lines 40`. The builder checks one live review screen with `herdr agent read <worker> --source recent-unwrapped --lines 40` and confirms that the lone heading and the two option lines look as in `realreview`.
- A long review pushes the heading out of the 40 read lines. When a kept answer holds `Enter to select`, the `Enter to select` form does not count, because a `1. Submit answers` option line is below its anchor (QS13, user OKed). `wait` prints no `screen` line, and `answer --keys 1` or `answer --screen <old hash> --keys 1` sends nothing. The user answers in the pane. `--text` is safe there too (QC7).
- Known, not fixed: `question` reads the `visible` viewport and `qblock` reads the last 40 `recent-unwrapped` lines, so the two can see different lines. Panes are taller than 40 lines, so the 40 read lines sit inside the viewport.
- Known, not fixed: the review hash covers the heading through `2. Cancel` (the `Ready` form: the 15 lines up to the Ready line plus its options). An answer whose own text puts a review label (`Review your answers` or `Ready to submit your answers?`) alone on a screen line can move the heading or switch the form, so a changed answer above that line can keep the old hash. The monitor only submits answers it just sent, so it does not rely on the hash for that case. A hash of the whole read was tried and dropped: it broke the rule that a status line below the block does not change the hash.
- `rsign` also refuses `--text` and withholds the Enter when a worker's own output prints a whole `Review your answers` line, a whole Ready line or a `1. Submit answers` option line. That fails safe (nothing sent or no Enter), and the user answers in the pane.
