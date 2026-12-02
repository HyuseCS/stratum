# 001 codex-tab-workspace-check

What: GitHub issue #130. When `st-codex-agent.sh` makes a Codex tab, it logs the workspace
values and the `tab create` reply. If the new tab is not in `$ws`, it closes that tab and stops,
so the advisor goes headless. This change does not find the root cause.
FRs: FR-005 (the Codex tab is in the worker's own workspace), FR-006 (`close` removes only the
worker's own workspace, so a tab in the wrong workspace stays), SC-001
Impact area: core runtime

## Files
- `scripts/st-codex-agent.sh:73-84` - Put the steps after `hd tab create` in this order:
  1. `made=$(jget result tab tab_id <<<"$out")`. Move the line-84 check
     `[[ $made =~ ^[A-Za-z0-9][A-Za-z0-9:_-]*$ ]] || die "ERROR: bad tab id from herdr: $made"` up to come
     right after it, and remove it from line 84. Then no tab id reaches `tab close` before it is
     checked.
  2. `pane=$(jget result root_pane pane_id <<<"$out")` and
     `got=$(jget result tab workspace_id <<<"$out")`.
  3. Append one line to `$tabs/$name.log` with `umask 077` and `mkdir -p "$tabs"`, as line 85
     does. The line holds the UTC time, `ws=$ws`, `landed=$got`, `tab=$made`,
     `pane=${HERDR_PANE_ID:-}` and `reply=<first line of $out>`. A failed write does not stop
     the review.
     Add `# ponytail: the log grows by one line per new Codex tab, cap it if it ever gets large`.
  4. Placement check. When `$got` is not `$ws`, run `herdr tab close "$made"` directly, not
     through `hd`, and stop with exit 1 and this one ERROR line:
     `ERROR: Codex tab made in workspace ${got:-unknown}, not $ws (tab $made closed)` when the
     close works.
     `ERROR: Codex tab made in workspace ${got:-unknown}, not $ws (close of tab $made failed, close it by hand)`
     when the close fails.
     Keep it on one line, because `st-advisor.sh:263` prints only the last ERROR line.
  5. The existing pane check `[ -n "$pane" ] || die ...` comes after the placement check. Then
     a tab in the wrong workspace with no pane is still logged and closed.
  Exit 1 goes to the existing `*)` branch at `st-advisor.sh:263`, which prints the ERROR line
  and gives "codex: headless (Codex tab failed)". `st-advisor.sh` does not change.
- `tests/test_advisor_matrix.sh:305` - The fake `tab create` reply gets
  `"workspace_id":"$tws"`, in the same escaped-quote style as line 288. `tws` is
  `$HERDR_WORKSPACE_ID`, or `wOther` when `$d/htabws` exists. The fake has no `tab close` case.
  It falls through to `exit 0`, so the close works.
- `tests/test_advisor_matrix.sh:354` - `hreset` also removes `$tmp/htabws`.
- `tests/test_advisor_matrix.sh` - Add case M32 after M17 (line 540).
- `tests/test_codex_agent.sh:32-38` - Fake `tab create`: when `$S/tab_ws` exists, use its
  content as `ws`. When `$S/tab_id` exists, its content is the tab id. When `$S/nopane` exists,
  `pane_id` is empty. Fake `tab close` (line 37): when `$S/close_fail` exists, call
  `err tab_not_found "no such tab"`.
- `tests/test_codex_agent.sh` - Add the C1-log check after line 151 (C1 settings record).
- `tests/test_codex_agent.sh` - Add cases C27 to C30 after line 182 (the second C9 check).
- `tests/test_codex_agent.sh:353` - Change C8 from "no tab close in any case" to "exactly 3
  `tab close` lines in `$ALLLOG`, from C27, C28 and C29".

## Tests (written first, must fail before the build)
- `tests/test_codex_agent.sh` C1-log - On a normal tab create, `$tabs/st-codex-t1.log` has
  exactly 1 line, mode 600. The line holds `ws=$HERDR_WORKSPACE_ID landed=$HERDR_WORKSPACE_ID
  tab=<made tab id>` and a `reply=` part, and no `tab close` runs - `bash tests/test_codex_agent.sh`
- `tests/test_codex_agent.sh` C27 - With `echo wsOTHER > "$S/tab_ws"`, expect all of these:
  - exit 1
  - the output line `ERROR: Codex tab made in workspace wsOTHER, not $HERDR_WORKSPACE_ID (tab <made> closed)`
  - exactly one `tab close <made tab id>`
  - no `agent start` and no `agent prompt`
  - no `$tabs/st-codex-t1` record and no `.review` marker
  - a log line with `landed=wsOTHER`

  Command: `bash tests/test_codex_agent.sh`
- `tests/test_codex_agent.sh` C28 - `tab_ws` and `close_fail`: exit 1, the output line ends
  `(close of tab <made> failed, close it by hand)`, no `agent start` - `bash tests/test_codex_agent.sh`
- `tests/test_codex_agent.sh` C29 - `tab_ws` and `nopane`: exit 1, the workspace ERROR line
  with `(tab <made> closed)`, one `tab close`, a log line with `landed=wsOTHER` -
  `bash tests/test_codex_agent.sh`
- `tests/test_codex_agent.sh` C30 - `echo 'bad;id' > "$S/tab_id"` with a pane: exit 1,
  `ERROR: bad tab id from herdr: bad;id`, no `tab close`, no `agent start` -
  `bash tests/test_codex_agent.sh`
- `tests/test_codex_agent.sh` C8 (changed) - exactly 3 `tab close` lines in the whole file run
  - `bash tests/test_codex_agent.sh`
- `tests/test_advisor_matrix.sh` M32 - `hreset; touch "$tmp/htabws"; hrun nofolder`. Expect
  all of these:
  - rc 0
  - the output holds `ERROR: Codex tab made in workspace wOther, not wQ9 (tab w1:t2 closed)`
  - `$tmp/argv` exists, so headless Codex ran once
  - no `agent start` and no `agent prompt` in `$tmp/herdr.log`
  - the last line is `codex: headless (Codex tab failed)`

  Command: `bash tests/test_advisor_matrix.sh`
- Regression: `bash tests/test_advisor_matrix.sh`, where (k) and the other create-path cases
  stay green with the fixed fixture. Also run `bash tests/test_advisor.sh`,
  `bash tests/test_advisor_waive.sh` and `bash tests/test_advisor_config.sh`.

## Risks
- `plan.md:39` says "do not touch `scripts/st-codex-agent.sh`". That rule was for the 020 build.
  This change goes against it on purpose.
- The log is a file and is not printed. To read it, open
  `${XDG_STATE_HOME:-~/.local/state}/stratum/codex-tabs/<name>.log` on the machine that ran the
  advisor.
- The `tab create` reply does have `.result.tab.workspace_id`. A live probe in this session ran
  `herdr tab create --workspace w8Y --cwd <root> --label probe130 --no-focus`, and the reply had
  `"workspace_id":"w8Y"` (tab_id `w8Y:t6`). That tab was then closed. With a stale id,
  `--workspace w95` (the value in this session's env) gives rc 1 `workspace_not_found`. herdr
  does not put the tab in another workspace, and `hd` already stops on that error.
