# 006 blocked-pane-read

What: herdr 0.9.5 refuses `agent read --source recent-unwrapped --lines 40` on a blocked alternate-screen pane (`agent_not_idle`). Then `screen()` fails, so `wait` prints `state blocked` with no `screen` line and an empty `pane text:`, and `answer` stops with the permission line. The fix is one shared pane read in `scripts/st-worker.sh`: try `recent-unwrapped --lines 40` and, if herdr fails, read `--source visible` (herdr's own advice). `screen()` and `panetext()` both use it.
FRs: 008 FR-004 (wait reports the blocked state), FR-006 (read the question from the pane, answer it), FR-015 (stub-checkable).
Impact area: core runtime

## Root cause of item 3 (from the code, the build proves it with QV2)
- `answer` (scripts/st-worker.sh:590): `question()` reads with `readpane` (`--source visible`, :253). That read works, so `question()` matches the dialog and sets `q=1`.
- The next read is `[ -n "$dlg" ] || screen || fail "$p"` (:595). `screen()` (:196) reads `recent-unwrapped`, herdr refuses it, and `fail "$p"` prints the permission line for any dialog. So `question()` did not fail to match. The failed `screen()` gave the permission line.
- `wait` (:560-565) has the same cause: `st blocked` (:187) runs `! screen || ...`, so it prints no `screen` line and no `SC` lines.
- `panetext()` (:177) has the same read. It prints the pane text for `approval` (:352, state blocked), `noresult`, and `stopped`/`unsent`.

## Decision: fallback, not always visible
- When herdr accepts `recent-unwrapped` (working and idle panes, older herdr, every existing test), the output stays the same.
- An always-visible read would change every read. Soft-wrapped lines would split, so the option-line checks in the permission path could fail on a long `Yes, and don't ask again for ...` line.
- Hash stability: `wait` and `answer` on a herdr-blocked pane both fall back to visible, so the `screen` hash is the same in both. See R1 for the case where the herdr state changes between the two calls.

## Files
- scripts/st-worker.sh :177 `panetext()` and :196 `screen()`: add one helper next to `screen()`:
  `paneread() { PT=$("${H[@]}" agent read "$N" --source recent-unwrapped --lines 40 2>/dev/null) && VIS= || { PT=$("${H[@]}" agent read "$N" --source visible 2>/dev/null | tail -n 40) && VIS=1; }; }`
  It keeps only the read that worked, so stdout of a failed first read never mixes in. The `tail -n 40` keeps the 40-line bound of the pane text (contracts/script.md:341, research.md:294) on a tall pane. With `pipefail` the read still fails when herdr fails. `VIS=1` says the text came from the visible fallback.
  `screen()` becomes `SC=; paneread || return; SC=$(sed ... <<<"$PT")`. `panetext()` prints `pane text:`, then `$PT` when the read worked and is not empty. `readpane` (:253, visible into `$t`) does not change.
- scripts/st-worker.sh `answer`, the last branch (no permission dialog, no `--screen`, :622): when `VIS=1` and no question was recognized (`q` empty), stop with the permission line `$p` and send nothing. This keeps the behavior from before this change for a fallback screen that `answer` cannot recognize (a wrapped heading on a narrow pane, or a dialog the checks miss). A recognized question and every `recent-unwrapped` read go on as today (A1 stays).
- tests/test_st_worker.sh, herdr stub `"agent read"` (:112): add `STUB_NOT_IDLE`. When it is set and `$5` is `recent-unwrapped`, print `{"error":{"code":"agent_not_idle","message":"cannot read 40 lines while <pane> is blocked: ... use --source visible"}}` to stderr and exit 1. Visible reads and the `STUB_READ_OK` counter do not change. Add the QV tests below.
- specs/008-herdr-workers/contracts/script.md:243: the pane text line says `recent-unwrapped --lines 40`, then `--source visible` when herdr refuses it.
- specs/008-herdr-workers/research.md R7 (:218): the same fallback rule, plus the live finding (2026-12-07, herdr 0.9.5, worker-141 on `wA4:p1` blocked on AskUserQuestion: `agent_not_idle` for `recent-unwrapped`, visible read fine).
- scripts/st-advisor.sh and tests/test_advisor.sh: no change. herdr refuses the read only for "alternate-screen history" (the 0.9.5 error text), and scripts/st-codex-agent.sh:86 starts the Codex tab with `--no-alt-screen`. Live on 2026-12-07 no Codex tab was blocked, so this is from the code and the error text, not a live read.

## Advisor findings on this plan (round 1)
- HIGH (a fallback read lets `answer` send keys with no recognized dialog): the race (the user answers in the pane between `look` and the read) is the same with either source, and `answer --keys` on a `blocked` pane with no recognized dialog is the designed path (contract A1). A clip or wrap cannot hide a permission dialog: Claude draws it at the bottom, and `perm()` checks the last 15 lines with both sources. The danger that the fallback adds is a blind yes on a permission dialog read through visible, so QV5 also checks that `answer --keys 1` with no `--screen` is refused there.
- MEDIUM: QV7 covers `--machine` with the fallback. A hash mismatch after a source change is covered by the existing "another prompt" tests.
- MEDIUM: QV6 uses the default pane, so `paneshown` can match.
- LOW: the visible read is cut to 40 lines (see Files).
- LOW: the Codex reason is now in Files.

## Advisor findings on this plan (round 2)
- HIGH (a heading wrapped on a narrow pane hides a permission dialog, then a hashless key goes out): fixed with the `VIS` guard in `answer` (see Files) and tested by QV8. Same area as the round 1 HIGH, so the fix makes the fallback strict instead of adding more dialog checks.
- MEDIUM (stdout of a failed first read mixes with the fallback): fixed, `paneread` keeps only the read that worked. QV9 tests it.

## Tests (written first, must fail before the build)
All tests are in tests/test_st_worker.sh, with `STUB_NOT_IDLE=1` and the pane `dialogpane` (:320, the same shape as the live worker-141 dialog). Command: `bash tests/test_st_worker.sh && bash tests/test_advisor.sh`
- QV1 `wait`, states blocked: exit 4, a `screen\t<qhash>` line with `qhash "$tmp/pane.txt"`, and `pane text:` followed by the dialog lines. Fails today because there is no screen line and the pane text is empty.
- QV2 `answer --keys 1`, states blocked working: exit 0, `agent send-keys worker-t004 1` sent, and no permission line. Fails today with the permission line (this is the item 3 repro).
- QV3 `answer --text "use main"`, states blocked working: exit 0. The send log is key 3 (Type something.), then `pane send-text`, then `pane send-keys enter`. Fails today with the permission line.
- QV4 `wait`, then `answer --screen <hash from wait> --keys 1`: exit 0, key 1 sent. This proves that the hash from `wait` matches the hash from `answer`. Fails today because `wait` prints no hash.
- QV5 a permission dialog (the shape of an existing `wait` and `answer --screen` permission test, with a rule line, `Do you want to proceed?`, `1. Yes` and `2. No`) under `STUB_NOT_IDLE=1`: `wait` prints a screen line, and `answer --screen <it> --keys 1` exits 0 with key 1 sent. Also `answer --keys 1` with no `--screen` gives the `needs --screen` line and sends nothing. Fails today because `wait` prints no screen line.
- QV6 `result` with no result.md under `STUB_NOT_IDLE=1`, with the default pane (no `pane.txt`, so the stub prints its `STUB PANE` marker): exit 1, the `no result file` line, and `paneshown`. Fails today because the pane text is empty.
- QV7 `wait --machine laptop` with `dialogpane` under `STUB_NOT_IDLE=1`: a `screen` line, and both `agent read` calls go to `herdr --machine laptop` (the remote test pattern of R10). Fails today because there is no screen line.
- QV8 a permission dialog with its heading wrapped (`Do you want to` / `proceed?` / `❯ 1. Yes` / `  2. No`) under `STUB_NOT_IDLE=1`, state blocked: `answer --keys 1` and `answer --text yes` each give the permission line and send nothing. Fails today only if the build forgets the guard (today every read fails, so it passes for the old reason: check it with the guard removed as a negative control).
- QV9 `result` with no result.md, a 50-line pane, and a stub switch `STUB_NOT_IDLE_OUT=1` that also prints a marker line on stdout before the `recent-unwrapped` failure: the pane text is exactly the last 40 pane lines and has no marker.
- These existing tests must stay green with no edit: AN2 (:1788, every read fails, so the fallback fails too and the permission line stays), QC9 (:2651, `STUB_READ_OK=2`, the counter only grows, so the fallback read fails too), and G2.

## PR #152 review round 1 (Codex and CodeRabbit)
- H1 A permission dialog with an `Enter to select` footer (AQ4 shape) and a wrapped heading passes `question()`, so the guard lets a hashless key out.
- H2 (also CodeRabbit major) `q` comes from the `question()` read, not from the screen the key goes to. If the question closes or turns into another dialog between the reads, the guard still passes.
- H3 :641 After the paste, with `q` empty and the first `screen()` read on `recent-unwrapped`, a fallback read of a new permission dialog still gets Enter.
- Fix: one helper next to `qblock()`: `vq() { [ -z "$VIS" ] || { qblock && grep -qaE '^[^0-9]*[0-9]+\. Type something\.[[:space:]]*$' <<<"$SC"; }; }`. On a visible read, the screen the input goes to must be a live question with a `Type something.` option (a permission dialog has none). The guard at :624 becomes `{ [ -z "$VIS" ] || [ -n "$q" ]; } && vq || fail "$p"`. The post-paste check at :641 adds `vq` before Enter.
- Tests:
  - QV10: a question on the `question()` read that turns into the wrapped permission prompt (QV8 shape) from the next read on, `--keys 1`. It gives the permission line and sends nothing.
  - QV11: the AQ4 shape with the heading wrapped, state blocked, `--keys 1`. It gives the permission line and sends nothing.
  - QV12: `--text` on a blocked pane with no question, where `recent-unwrapped` works until the paste. After the paste the pane is a permission dialog and `recent-unwrapped` is refused. The text is sent, the Enter is not, and the `question closed` line is printed. QV2 and QV3 stay green.
- The MEDIUM findings are not fixed. They are on the Open line of result.md.

## PR #152 review round 2 (Codex)
- H4 :620 The QV11 shape (a wrapped heading and an `Enter to select` footer) gets a question hash from `wait`, and `answer --screen` then sends the key with no permission checks.
- H5 :253 `vq` looks for `Type something.` in all 40 rows. When an old question's footer sits above a new permission dialog, `anchor` takes the old footer, and `live()` lets the `❯ 1. Yes` rows below it pass.
- H6 :635 The hashless `--text` path reads the pane again for the option number, so the digit can come from a screen that was not checked.
- SUPERSEDED by the orchestrator (same area twice, so simplify), see "Round 2 fix: visible read is read-only" below. The plan that follows was not built: `vq` is replaced by `tq() { qblock && { [ -z "$VIS" ] || { grep -v '^[[:space:]]*$' <<<"$SC" | tail -n 1 | grep -qa 'Enter to select' && grep -qaE '^[^0-9]*[0-9]+\. Type something\.[[:space:]]*$' <<<"$BT"; }; }; }`. On a visible read, a screen is a question only when its last non-empty line is the `Enter to select` footer and its question block has a `Type something.` row.
  - `st blocked` (the `wait` screen line) and `answer --screen` use `tq` in place of `qblock`.
  - The hashless guard becomes `[ -z "$VIS" ] || { [ -n "$q" ] && tq; } || fail "$p"`.
  - On a visible read, `--text` takes the option number from `$BT` (the checked block), not from a new read.
  - After the paste, the check is `{ [ -z "$q" ] && [ -z "$VIS" ] || { [ -n "$q" ] && ! perm && qblock; }; }`. The `Type something.` row may show the typed text by then, so it is not required there.
- Tests:
  - QV13: the QV11 pane gives no `screen` line from `wait`, and `answer --screen <qhash> --keys 1` gives the "another prompt" line and sends nothing.
  - QV14: `dialogpane` followed by the wrapped permission rows with no footer, `--keys 1`. It gives the permission line and sends nothing.
  - QV15: `--text` where the pane turns into another question with `Type something.` at option 2 after the checked read. The key sent is 3, from the checked block.
## Round 2 fix: visible read is read-only (orchestrator decision)
- Rule: when the screen came from `--source visible` (`VIS=1`, herdr refused `recent-unwrapped`), the script only shows. `wait` and `panetext` print `state blocked` and the pane text. `wait` prints no `screen` line, because no hash can be used. `answer` sends nothing, with or without `--screen`, and prints `The pane is blocked and herdr shows only its visible screen. Answer it by hand in the worker pane. Nothing sent.`, exit 1. The check runs right after the `answer` screen read, so it covers `--keys`, `--text` and `--screen`. The post-paste read gets `[ -z "$VIS" ]` too, so a paste whose next read falls back sends no Enter (QV12).
- Dropped: `vq()`, the `VIS` guard in the last branch of `answer`, and `vq` in the post-paste check. Those two lines go back to their text before change 006.
- Narrowed scope against the spec:
  - FR-004 (wait reports the blocked state): met. On a visible read `wait` still reports `blocked` with the pane text. Only the `screen` line is missing.
  - FR-006 (read the question from the pane and answer it): narrowed. On herdr 0.9.5 an alternate-screen pane that is blocked cannot be answered by the script. The orchestrator reads the question from the pane text, puts it to the user, and the user answers in the worker pane by hand. A pane that herdr reads with `recent-unwrapped` keeps the full FR-006 path, unchanged.
  - The brief's item 3 (answer treats a question dialog as a question) is therefore not met on such panes. It goes on the Open line of result.md.
- Tests: QV1 to QV5, QV7, QV8, QV10 and QV11 change to the new rule. QV6, QV9 and QV12 stay. QV13 to QV15 of the plan above are not written.
- Codex MEDIUMs of round 2 are not fixed. One is the hash on wrapped options. The other is that QV3 keeps the `Type something.` label after the paste.

## Risks
- R1 If herdr reports a dialog as `working` during `wait` (read with recent-unwrapped) and as `blocked` during `answer` (read with visible), the two hashes can differ when a line soft-wraps. `answer` then stops safely with "The pane shows another prompt. Nothing sent." Run `wait` again to get a new hash.
- R2 Any herdr read error now causes a second read, which can cost up to one more failed herdr call per read. The output on a total failure stays the same.
