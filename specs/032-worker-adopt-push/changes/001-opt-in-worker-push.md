# 001 opt-in-worker-push

What: `st-worker.sh start` gets a `--push` flag, valid only with `--autonomous`. Only `start --autonomous --push` writes `push: auto`, `pane` and `url` (when the origin lookup works) in the worker's `.stratum/git-guard.json`. With no `--push` the file has none of the three keys, so the worker's ordinary own-branch push asks the user (D173, D174 of `specs/030-three-issue-run/decisions.md`). The `git remote` write ask of the git guard then applies in each worker session (the `worker_session` check of `hooks/st-approve.py`), not only while `push: auto` is set. So a no-push worker cannot change the shared `origin` that a later `--push` worker pins. The own-branch push rule (`own_push`) and the force, delete, mirror and prune push rules do not change. `adopt` still writes no push mode (D183).
FRs: FR-007 and FR-010 (both changed by this plan), FR-008, FR-013
Impact area: core runtime. This change edits the git guard and narrows two access rules: fewer pushes pass with no question, and more sessions get the `git remote` ask. The user put the opt-in in the Fast lane in D174. The guard change comes from the Codex review of this plan, not from a user decision.

## Files
- scripts/st-worker.sh:3 - usage: `[--autonomous [--push]]` in place of `[--autonomous]` in the `start` part.
- scripts/st-worker.sh:29 - add `apush=` to the init line. Do not name it `push`, because `push()` is a function at :288.
- scripts/st-worker.sh:33 - add the case `"start --push") apush=1; shift; continue ;;`. `adopt --push` still falls to `usage`.
- scripts/st-worker.sh:85 - after the required-options `case`, before the autonomous check at :93, add `[ -z "$apush" ] || [ -n "$auto" ] || fail "--push needs --autonomous."`. Nothing is made before this line: no hook call, no roster read, no herdr call, no ssh.
- scripts/st-worker.sh:418 - `guardjson "$B" "$apush"`. `guardjson` (:177-181) does not change. It always drops a copied `push`, `pane` and `url`, and it sets `push` only when its second argument is not empty.
- scripts/st-worker.sh:456 - `if [ -n "$apush" ]; then` for the `pane` and `url` block. Every other `$auto` use (`chkowns`, `autoentry`, `.stratum/approve`) stays on `$auto`.
- hooks/st-git-guard.py:53-55 - also take `worker_session` from the loaded `st-approve.py`. On a load error, set it to `None` with the others. The `git remote` rule counts `None` as a worker session and does not call it, so a load error makes every git command ask (:573-576) and keeps a deny.
- hooks/st-git-guard.py:394-400 - the `git remote` rule asks in either case:
  - the `push: auto` case of today, which stays: the hook folder's guard file, or the `CLAUDE_PROJECT_DIR` guard file, has `push: auto`.
  - `worker_session(gitdir)` is true, or `worker_session` of the hook's working folder is true, so `git -C <main checkout>` or `cd <main checkout> &&` from a worker still asks. That function is `hooks/st-approve.py:100`. It looks for an approve folder, a `.stratum/worker` marker or a `worker-` branch, in the folders above the git folder and above `CLAUDE_PROJECT_DIR`.

  It does not read `commit` or `branch` from the guard file. The new reason is `A git remote change asks in a worker session.` The `-v`/`--verbose` drop and the `show`/`get-url` pass do not change. Nothing else in the guard changes.
- skills/st-worker/SKILL.md:75 - after "Pass `--autonomous` to `start` only while autonomous build mode is on.", add: "Pass `--push` with `--autonomous` only when the user asks for the no-key push for this run: then the worker's own-branch push to origin has no Stratum git guard question, but Claude Code's own permission check still judges it. With no `--push`, the worker's own-branch push asks the user." Leave the syntax line :18 as it is, because it does not list `--autonomous` either.
- README.md:239 - "A push asks, except the own-branch push of a worker started with `--autonomous --push` (see **Worker guard**)."
- README.md:255 - make these changes:
  - "`start --autonomous` also writes `push: auto`." becomes "`start --autonomous --push` also writes `push: auto`. With no `--push`, a worker's own-branch push asks, and `--push` without `--autonomous` is refused."
  - "`start --autonomous` writes its pane id as `pane`" becomes "`start --autonomous --push` writes its pane id as `pane`".
  - "While `push: auto` is set, a `git remote` change asks." becomes "In a worker session, a `git remote` change asks."
  - Add at the end: "A worker started before `--push` existed keeps its push keys. `st-worker.sh autonomous-off` for its session (with `--roster <file>` for saved machines) stops its no-key push until autonomous build mode is on again for that session, and also stops the mode for the other workers of that session. `close` of that worker ends it."
  - The sentence "every other push asks or is blocked as before" stays, so force, delete, mirror and prune pushes keep their own rules (`hooks/st-git-guard.py:363-373`, the `force_push` setting).
- tests/test_worker_rules.sh:107-114 - move the pins with the text:
  - PU1, PU2 and PU3 get the new README phrases. PU6 gets the `--autonomous --push` phrase. C4B gets the new `hooks.c4` phrase.
  - Add `PU9|README.md|With no `--push`, a worker's own-branch push asks` and `PU10|README.md|A worker started before `--push` existed keeps its push keys.`.
- tests/test_worker_rules.sh (the item table near :318, next to AU11) - add `PU8|skills/st-worker/SKILL.md|Pass `--push` with `--autonomous`|the user asks for|for this run`. This pins the consent rule in the same sentence as `--push`. The lead has 4 words, each item has 4 words or fewer, and the lead is on exactly one line of the skill, as `tests/test_pin_unique.sh` needs.
- docs/harness/model/hooks.c4:52 - the second sentence of the summary becomes "It asks no question for the own-branch push of a --push worker." The summary is then 189 characters, under the 200 limit of `c_summaries` (tests/test_harness_model.sh:259). "...of a worker started with --push." is 202 characters and fails that check.
- docs/harness/README.md - after the hooks.c4 change, export it again with `npx -y likec4@1.60.0 export markdown docs/harness`. Include it in the change only if it differs, because tests/test_harness_model.sh:44 compares it.
- docs/harness/atlas/data.mjs:170 - "One push passes with no question: an autonomous worker that sends..." becomes "One push can pass with no question, only when you ask for it at the worker's start (<code>--push</code>): an autonomous worker that sends its own branch to origin, as the whole command, from its own pane."
- docs/harness/atlas/atlas.html, docs/harness/atlas/SYSTEM.md:296 - rebuild both from `data.mjs` with the README.md:175 command: `t=$(mktemp -d) && cp ~/.claude/skills/system-atlas/assets/build.mjs ~/.claude/skills/system-atlas/assets/template.html docs/harness/atlas/data.mjs "$t" && node "$t/build.mjs" && cp "$t/atlas.html" "$t/SYSTEM.md" docs/harness/atlas/ && rm -rf "$t"`. If the rebuild asks for a key or cannot run, edit the same sentence by hand in `atlas.html` (in the `NODES` JSON) and in `SYSTEM.md:296` so that both match `data.mjs` word for word. The quickstart Q1 compare of spec 031 checks that `atlas.html` matches `data.mjs`.
- specs/032-worker-adopt-push/spec.md:46 - "`start --autonomous --push` writes a push mode...". Add one acceptance scenario: "**Given** a worker started with `--autonomous` and no `--push`, **When** it runs `git push origin <own branch>`, **Then** the guard asks."
- specs/032-worker-adopt-push/spec.md:78 - FR-007 becomes:
  "`start --autonomous --push` MUST write `"push": "auto"` and the worker's pane id as `"pane"` in the worker's guard file. When the origin lookup works, it MUST also write the push destination digest as `"url"`. With no `url` key, the guard asks. `start` without `--push` MUST NOT leave a `push`, `pane` or `url` key. `start --push` without `--autonomous` MUST be refused before anything is made (D188, D213, D223, D233)."
- specs/032-worker-adopt-push/spec.md:81 - FR-010 becomes:
  "A `git remote` write MUST ask in a worker session (`worker_session` of `hooks/st-approve.py`), and while the push mode is set in the guard file of the hook's folder or of `CLAUDE_PROJECT_DIR` (D190, D211, D233)."
- specs/032-worker-adopt-push/decisions.md - append D233. It reads:
  "(2026-12-11, after the run) CHANGES D188, D190, D213, D223. The no-key push is opt-in, per D173 and D174 of `specs/030-three-issue-run/decisions.md`. Only `start --autonomous --push` writes `push`, `pane` and `url`. `start --push` without `--autonomous` is refused before anything is made.
  The `git remote` write ask now applies in each worker session, using the `worker_session` check of `hooks/st-approve.py`, and still while `push: auto` is set. Without that, a no-push worker could change the shared `origin` URL with no question, and a worker started later with `--push` would pin the changed URL (Codex review of this change plan, HIGH). The rule does not read the guard file's `commit` or `branch`, so a worker whose commit mode is `ask` still gets the ask (Codex round 2). The own-branch push rule does not change.
  The atlas line is changed here, although D180 kept the atlas out of spec 032, because D165 and W2 of spec 030 put the push text of the atlas in the run's last update.
  Rejected: O100 (the push mode for each autonomous worker) and O103 (a project setting)."
  Do not rewrite D188, D190, D213 or D223. D233 is free: the highest D number in all spec folders is D232.
- specs/032-worker-adopt-push/data-model.md:13-15 - "Written by" for `push`, `pane` and `url` becomes `start --autonomous --push` only (D233). The `url` row keeps "no key when the lookup fails".
- specs/032-worker-adopt-push/contracts/interfaces.md:
  - :123-128 (2.2): the condition becomes "`worker_session(gitdir)` of `hooks/st-approve.py` is true, or the guard file (or the `CLAUDE_PROJECT_DIR` guard file) has `push: auto`". The reason text becomes `A git remote change asks in a worker session.`
  - :165: step 3 names `start --autonomous --push`.
  - :168: "`start` passes `$apush` as `<auto>`".
  - :172: the table row is for `start --autonomous --push`. Add a row for `start --autonomous`: main file + `commit: auto` + `branch: <B>`, a copied `push`, `pane` or `url` key removed.
  - Add the refusal `--push needs --autonomous.` (exit 1) to the `start` refusals.
- specs/032-worker-adopt-push/contracts/interfaces.md:225, :231, :250, :280-287 - these are the copies of the README text, the c4 summary and the pin rows. Make them match the new text above, PU8 to PU10 included.
- specs/032-worker-adopt-push/contracts/interfaces.md:338-340 and :386 - rows PK1 to PK4, PU1 to PU4 and PN1 use `--push`. Add rows NP1 to NP3, PF1, PF2 and ADP98. The remote rule at :386 names the `worker_session` condition and the new test cases.
- specs/032-worker-adopt-push/quickstart.md:43 - "a `git remote` write asks in a worker session". Replace "`start --autonomous` writes `push: auto`" with "`start --autonomous --push` writes `push: auto`, and `start --autonomous` alone, `start` and `adopt` do not".
- specs/032-worker-adopt-push/quickstart.md:65 - W4 becomes:
  "With the user present, turn on `/stratum:st-autonomous on` first. Then start one worker with `--autonomous --push` and one with `--autonomous` and no `--push`, each on a scratch branch. While the mode is on, let each run `git push -u origin <its branch>`. Judge only the Stratum guard dialog (the `[plugin:stratum]` line), not a Claude Code permission prompt (D171). Expect no guard dialog for the first and the guard dialog for the second. Then in the first worker run `git push origin main`: expect the guard dialog. Then turn the mode off and push the first worker's branch again: expect the guard dialog."

## Tests (written first, must fail before the build)
### tests/test_st_worker.sh
All rows except ADP98 go in the PK block at :1515-1547.
- `oargs` (:1469) does not change, because B4 (:1496), :1560, :1634 and :1645 use it with no push.
- `axrun` (:1483) gets `"$@"` after `--autonomous`, so the AM rows at :2069-2103 keep their behaviour.
- No AM row counts all ssh calls. R13 (:1192) and MD5 (:2324) count ssh calls, but they run with no `--autonomous` and keep their counts.

The run command for each row is `bash tests/test_st_worker.sh`.
- :1524, :1530, :1533, :1538 - PK1, PN1, PU1, PK2, PU2 and PK3 run `CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}" --push`. The expected files stay the same, and PU2 still expects no `url` key with `STUB_NO_ORIGIN=1`. Today these runs exit 2 with the usage line.
- :1542, :1546 - PK4, PU3 and PU4 run `axrun --push` with the ssh fake. The expected files on the machine stay the same, and PU4 still expects no `url` key. Today they exit 2.
- New NP1:
  - Setup: a main guard file of `{"push":"auto","force_push":"deny","pane":"wX:p9","url":"<urlh /copied>"}`, then `fresh; autoset "$sid"`.
  - Run: `CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"`, with no `--push` and with the live session, as B4 runs.
  - Expect: exit 0. The worker guard file is exactly `{force_push:"deny",commit:"auto",branch:"repo-t004"}`, and `$lw/.stratum/approve/session` holds `$sid`.
  - Today the file also has `push`, `pane` and `url`.
- New NP2:
  - Setup: no main guard file, then `fresh; autoset "$sid"`.
  - Run: `CLAUDE_CODE_SESSION_ID="$sid" run bash "$script" start "${oargs[@]}"`.
  - Expect: exit 0, and the worker guard file is exactly `{commit:"auto",branch:"repo-t004"}`.
  - Today it fails.
- New NP3:
  - Setup and run: `ax; autoset "$sid"; axrun`, with no `--push` and with the ssh fake.
  - Expect: exit 0, and `$rw/.stratum/git-guard.json` is exactly `{commit:"auto",branch:"rrepo-t004"}`.
  - Today it fails.
- New PF1:
  - Setup: `fresh; autoset "$sid"`.
  - Run: `start "${sargs[@]}" --push`, with no `--autonomous`.
  - Expect: exit 1, `$out` is exactly `--push needs --autonomous.`, `[ ! -s "$tmp/calls" ]`, and no `$tmp/repo-t004` folder.
  - Today it exits 2 with the usage line.
- New PF2:
  - Run: the same as PF1 on a saved machine: `rrun ... start T004 ... --machine laptop --repo "$rrepo" --push`, with no `--autonomous`.
  - Expect: exit 1, the same line, no herdr call, an empty `$tmp/ssh`, and no `$rw`.
  - Today it exits 2.
- New ADP98, after the ADP rows that end at ADP97. ADP66 is taken at :3222.
  - Run: `adoptset; CLAUDE_CODE_SESSION_ID="$sid" arun --autonomous --task "$task" --push`.
  - Expect: `adoptusage "ADP98 usage: adopt --autonomous --push: exit 2, the usage line, no herdr call"`.
  - This is a guard row: it passes today and must stay green after the build, so `adopt` never takes `--push`.

### tests/test_git_guard.py, class WorkerPushTest
The run command is `python3 -m unittest tests.test_git_guard.WorkerPushTest`. `REMOTE_ASK` at :943 becomes `("ask", "A git remote change asks in a worker session.")`. Every row that uses it today keeps asking, with the new text. The test calls the hook with the command text and checks the decision. It does not run git.
- :1202-1204, the "no push key" subtest: a guard file of `{"commit":"auto","branch":"repo-feat"}` in the fixture worker `w` (which has `.stratum/approve`), with `git remote set-url origin https://x`, now expects `REMOTE_ASK`. Today it gives `(None, "")`.
- New `test_no_push_worker_remote_change_asks`:
  - Setup: `fixture()` gives the main checkout `m` and the worker `w`. Add a second worktree `w2` (`git -C m worktree add -q -b repo-two w2`) with a `.stratum/worker` marker file and no approve folder.
  - Each subtest runs `git remote set-url origin https://x` with cwd `w2` and `env={"CLAUDE_PROJECT_DIR": None}`, so `CLAUDE_PROJECT_DIR` is unset.
  - Subtest "no-push worker": guard file `{"commit":"auto","branch":"repo-two"}`. Expect `REMOTE_ASK`. Today it gives `(None, "")`.
  - Subtest "marked worker with commit ask": guard file `{"commit":"ask","branch":"repo-two"}`. Expect `REMOTE_ASK`. Today it gives `(None, "")`.
  - Subtest "read": `git remote -v` gives `(None, "")`.
- New negative controls in the same test. Each expects `(None, "")` for `git remote set-url origin https://x`, with `CLAUDE_PROJECT_DIR` unset:
  - cwd `m`, the main checkout, on branch `main`, with no marker and no approve folder.
  - cwd `m` with the guard file `{"commit":"auto","branch":"repo-feat"}`. This shows that the rule does not read the guard settings.
- `test_subfolder_remote_change_asks` (:1062): add a subtest where `w`'s guard file is `{"commit":"auto","branch":"repo-feat"}` (no `push`). A run from `sub` with its own `.stratum` or `.git` must give `REMOTE_ASK`, because `worker_session` finds `w`'s approve folder above `sub` and through `CLAUDE_PROJECT_DIR`. Today it gives `(None, "")`.

### Other checks
- tests/test_worker_rules.sh - the PU1, PU2, PU3, PU6 and C4B pins and the new PU8, PU9 and PU10 fail until README.md, SKILL.md and hooks.c4 change. Run: `bash tests/test_worker_rules.sh && bash tests/test_pin_unique.sh test_worker_rules.sh`
- Harness page, after the c4 edit, the harness README export, the data.mjs edit and the rebuild. Run: `bash tests/test_harness_model.sh summaries links validate rebuild atlas page readme`
- These must stay green: `python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py && bash tests/test_on_demand.sh`
- Full suite: the loop in specs/032-worker-adopt-push/quickstart.md:56

## Risks
- Workers that run at upgrade time keep their push keys, so the opt-in holds only for workers started after this change. `start` again is refused for an existing worker or worktree, and `close` can refuse (for example, while a PR is open). `st-worker.sh autonomous-off` for the owning session (with `--roster <file>` for saved machines) stops their no-key push, and also stops the mode for the other workers of that session. But `autonomous-on` for the same session brings that push back. `close` of the worker ends it.
- D173 and D174 reach origin/main with the next push of main; the PR merges origin/main before it opens.
- The `git remote` ask is a text rule like the rest of the guard. A worker can still try `git config remote.origin.url ...`, but `git config` writes are always blocked (README.md:239). A raw edit of the shared `.git/config` is outside the worker's worktree and asks.
- `worker_session` runs `git symbolic-ref` in the folders above the git folder for each `git remote` write. This adds a small delay to that command only.
- The git guard gives no output for a `st-worker.sh start ... --autonomous --push` command (checked), and the approve hook already blocks `start` from a worker (RISKY). The flag name `push` adds no new prompt or block.
