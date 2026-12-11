# Research: Worker adopt, autonomous text and no-key push

## Sources

- `decisions.md` D180 to D194 (this feature) and D151, D156, D157 of `specs/030-three-issue-run/decisions.md`.
- The code at commit `ef4583b`: `scripts/st-worker.sh`, `hooks/st-approve.py`, `hooks/st-git-guard.py`, the test files and the fakes of `tests/test_st_worker.sh:14-240`.
- Live checks on 2026-12-11 (read-only): `herdr agent rename --help`, `herdr tab rename --help`, `herdr agent list`, `herdr agent get <pane id>`, `bash tests/test_harness_model.sh rebuild validate`, and a baseline run of each test file named in plan.md (all green).

No `research/` folder and no st-research file exist for this feature.

## Decisions

### R1: herdr calls for adopt

- Decision: rename with `herdr agent rename <pane id> worker-<id>` and `herdr tab rename <tab id> worker-<id>`; undo with `herdr agent rename <pane id> --clear` or the old name, and `tab rename` with the old label.
- Rationale: `herdr agent rename <TARGET> <NAME>|--clear` and `herdr tab rename <TAB_ID> <LABEL>...` are the installed forms. `herdr agent get <pane id>` answers for a pane id, so a pane id is a valid agent target. `herdr agent list` gives `agent` (kind), `name` (`null` when not set), `pane_id`, `tab_id`, `workspace_id`.
- Alternatives considered: `agent start -n` (starts an agent, which D181 rejects).

### R2: base of the guard file that adopt writes

- Decision: build it as `start` does (`scripts/st-worker.sh:402-403`): the main checkout's `.stratum/git-guard.json` with `commit: auto` and `branch`, and remove a `push` key. One function, `guardjson` (contracts section 4), builds it for `start` and `adopt` (D195).
- Rationale: D182 lists the file "with `commit: auto` and the branch", the same content `start` writes. One way to build it keeps the user's guard modes the same for every worker. A resumed `start --autonomous` worker has `push: auto` in its old file; D183 needs adopt to drop it.
- Alternatives considered: keep the worktree's old file and only set two keys. Rejected: it keeps an old `push` key and old modes.

### R3: what the adopt undo removes

- Decision: the undo removes `.stratum/worker`, `.stratum/git-guard.json` and `.stratum/approve/` (the files `close` removes), and puts back only the herdr names that adopt changed.
- Rationale: D185 says adopt "undoes its renames and its files". The files are adopt's files once adopt wrote them. A same-id marker or a same-branch guard file that was there before belongs to a worker with no live tab; a new `adopt` writes it again. This keeps the undo to one `rx` line.
- Alternatives considered: save and put back each old file. Rejected: more code for a case that needs a herdr failure between two calls, and no data is lost (the files are made from the roster, the main checkout and the task).

### R4: the adopt check after the writes (D185)

- Decision: run `look` and `find_worker` in a command substitution subshell and compare the printed pane, worktree and branch.
- Rationale: both call `h`, `stop` and `fail`, which exit the script. In a subshell they end only the subshell, so the undo runs.
- Alternatives considered: an `EXIT` trap. Rejected: the script already has an `EXIT` trap for its temp files.

### R5: "bare" push segment (D189)

- Decision: `check()` passes `bare = only and i == 0 and seg[0] == "git" and seg[1:2] == [sub]` to `judge()`. `only` is true when `segments(text)` gives one segment for each text the guard checks (D197): an earlier `export GIT_CONFIG_*=...;` or `git() {...}` segment gets no guard decision and could change where the push goes.
- Rationale: `i` counts the prefixes, assignments, wrappers and `LEAD` words that `check()` skips (`hooks/st-git-guard.py:402-411`). `seg[1] == sub` means no global git option before `push`. `parse_git` accepts `/usr/bin/git`; D189 needs the word `git` itself.
- Alternatives considered: read the raw command text. Rejected: the segment is already split and unquoted.

### R6: read-only test for a Bash command that names the guard file (D191)

- Decision: a separate shlex pass that keeps redirect tokens (contracts section 3).
- Rationale: `split_commands` drops each redirect and its target (`hooks/st-approve.py:179-202`), so it cannot tell `cat x` from `cat x > y`. `unjudgeable()` catches `$(`, backticks and heredocs first, which `shlex` would keep inside one word.
- Alternatives considered: block every Bash mention. Rejected by D191 (it blocks the status read).

### R7: deny reason

- Decision: one `REASON` that also names `.stratum/git-guard.json` (contracts section 3).
- Rationale: D191 says the reason names the file. `main()` sends one reason for every lock 2 deny. `DENY_REASON` (`tests/test_approve_hook.py:18`) changes with it. Only old feature folders quote the old text.
- Alternatives considered: a second reason for the guard file. Rejected: `lock2()` returns a bool; a second reason needs a new return shape.

### R8: harness page

- Decision: change only the text of `hooks.c4:52` and `skills-tools.c4:160`, then run `npx -y likec4@1.60.0 export markdown docs/harness`.
- Rationale: D194. The export runs with no key (checked). The summary rule of `tests/test_harness_model.sh` (1 to 200 characters, at most 2 sentences) holds: the new summary has 186 characters.

### R9: line numbers of the brief

- Decision: plan.md cites the lines of `ef4583b`.
- Rationale: some lines in the brief are older. Today `start)` is at `scripts/st-worker.sh:392`, the guard JSON at :402-403, the roster parse at :112-127, `request()` at `hooks/st-approve.py:292`.
