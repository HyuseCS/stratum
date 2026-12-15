# Research: 036 goal loop batch 2

## Sources

- `spec.md` and `decisions.md` (G1 to G22) of this feature.
- Code read now: `scripts/st-worker.sh` (`owns()`, `wait`, `beat()`, `rx()`, `paneread()`, `screen()`, `st()`), `scripts/st-goal-check.sh` (`review`, `review_goal`), `scripts/st-advisor.sh` (record path, hash and record writer), `hooks/st-git-guard.py` (`parse_git`, `judge`, `main`), `hooks/st-approve.py` (`monitor_folder_of`, `MONITOR_SUBS`, `MONITOR_CHARS`).
- Tests read now: `tests/test_st_worker.sh` (herdr, ssh and git stubs, B4 to B6, QB1, QB2, QM4), `tests/test_worker_rules.sh` (M, K, W rows and the M6 report lines), `tests/test_pin_unique.sh`, `tests/test_goal_check.sh` (`gc`, `gc6`, `refused1`), `tests/test_git_guard.py` (`run_guard`).
- Checked live: `claude --version` is 2.1.337, `git --version` is 2.56.1, and the G12 formula gives `227096066002` for session `1d683a19-7e48-4e95-9275-8618e1bdaf4b`. That folder exists as `/tmp/claude-1000/s/227096066002/scratchpad`, mode 700, owned by the user.

## Decisions

### R1 Stall count: a start digest makes G4 and spec scenario 1 agree

- Decision: with `--beat`, when no valid count file exists, `wait` reads the digest once before its first herdr wait and writes `<digest> 0`. At each bound, the same digest adds 1 and a changed digest writes 0. At 3, `wait` stops with `state stalled`. So, from a fresh start, the third call stalls (scenario 1). Each of the 3 counted bounds is compared with the state before it, which gives about 27 minutes of still pane and tree (G4). A changed digest sets the count to 0 (G4 word for word).
- Rationale: if the count only compares bound ends, the first bound has nothing to compare with. Then either G4's "sets it to 0" and "27 minutes" hold and the fourth call stalls, or scenario 1 holds and only 18 minutes of stillness are proved. The start digest satisfies both texts. It costs one more pane read and worktree read per `wait` with no count.
- Alternatives: count 1 on the first bound, so the third call stalls after 18 minutes (breaks G4's "0" and "27 minutes"). Count 0 on the first bound, so the fourth call stalls (breaks scenario 1).

### R2 `progress` line form

- Decision: `progress<TAB><16 hex>`, printed right before the `state` line when `wait` stops at a bound that the deadline did not cut.
- Rationale: every other key line of `wait` uses a TAB (`state`, `screen`, `dropped`). The spec's `progress <digest>` is the same shorthand it uses for `state stalled`.

### R3 How a deadline cuts a bound

- Decision: `wait` ends a bound on `SECONDS` or on a slice cap (54 today). It also needs a cap from the bound: `cap = (bound * 1000 + slice - 1) / slice`, which is 54 for 540 s. A deadline nearer than the bound sets `bound` to the seconds left and marks the bound as cut. A cut bound ends with `state budget`, exit 9. The cut flag decides this, not a second clock read.
- Rationale: the herdr stub returns each `agent wait` at once, so tests reach the bound only through the slice cap. A `date` stub that does not move cannot reach the deadline a second time. Scenario 5 then shows up as 6 `agent wait` calls for a deadline 60 s away.
- Alternatives: read the clock again at the bound (always false under the fake clock, and racy in real use).

### R4 `--deadline` value

- Decision: 1 to 18 digits (`^[0-9]{1,18}$`), else a usage error (exit 2). Compare as `10#$dl`, so a leading zero is not read as octal. The clock is `date +%s`.
- Rationale: 18 digits cannot overflow bash arithmetic. The spec asks only for "not digits is a usage error".

### R5 Worktree read for the digest

- Decision: one `rx` call: `git --no-optional-locks -C <Q> rev-parse HEAD; git --no-optional-locks -C <Q> status --porcelain --untracked-files=all; git --no-optional-locks -C <Q> diff HEAD | git hash-object --stdin`, with `|| :` after it. The untracked-file hashes (`git --no-optional-locks ls-files -o --exclude-standard -z | xargs -0 -r sha256sum --`, run in `<Q>` after the three reads) are part of the same `rx` call. The final 16-hex digest is computed locally (Inspect F11). The untracked hashes run on the worktree's machine, so a saved machine needs `sha256sum`, and without it an untracked file adds nothing to the digest. A failed read gives the text it printed (often empty) and never stops `wait`. The one exception is the ssh exit 255 that `rsh` already stops on.
- Rationale: `git status` refreshes the index and can take `index.lock` while the worker commits. `--no-optional-locks` stops that. Known limit: every untracked file is read at each bound, so a very large untracked tree makes a bound slow and can lengthen a `wait` past its bound. The untracked read is needed because a new file that the worker writes must change the digest (fix 665669a). The test worktree is a plain folder, because the git stub only runs `mkdir` for `worktree add`. So a failed read must still give a digest.

### R6 Review record (G8, G9)

- Decision: the record path is `<main>/.stratum/advisor/branch/<slug>.md`. `<main>` is the parent of `git -C <root> rev-parse --path-format=absolute --git-common-dir`. `<slug>` is the branch with `%` as `%25`, then `/` as `%2F`, as in `st-advisor.sh` lines 132 to 134. No record is found when `.stratum`, `.stratum/advisor`, `.stratum/advisor/branch` or the file is a symlink, or the file is not a regular file. The newest record is the last line that matches `^## review \| [^|]* \| sha256 [0-9a-f]{64} \| ` and runs to the next line that starts with `## `. In a `REVISE` record, any line that starts with `- ` and is not `- [MEDIUM] ` or `- [LOW] ` counts as open. This is the same fail-closed rule as the `waive` check in `st-advisor.sh` line 125. `<plan>` is a repo-relative path, read at `<root>/<plan>`. The goal line runs the review point from `<root>` with the same relative path, so `st-advisor.sh`'s `cat "$3"` reads the same bytes.
- Rationale: these are the bytes and paths that `st-advisor.sh` uses today. RW5 and RW5b make the record with the real `st-advisor.sh review` (headless, a stub `codex`), so drift in that script turns a row red.

### R7 `review-goal` base

- Decision: `<base>` may be any commit name that does not start with `-`. `review-goal` resolves it to the 40-character SHA and refuses when it is not an ancestor of HEAD. It also refuses a base with no diff to HEAD, the advisor's own `git diff --quiet` test (`base is HEAD: nothing to review`); `st-advisor.sh` skips that base with no record. The goal line uses that SHA in both the review point and the `review` command.
- Rationale: if `main` moves during the run, the record hash and the checker's hash stay on the same base.

### R8 Guard: one git command in one strict pattern (G21, G22)

- Decision: follow G21 and G22 (contract C8). An `ask` is lifted only for a command that parses, and only when the whole raw text is one command `git -C <p> <subcommand>` followed by plain or single-quoted words (C8 `FORM`). The subcommand is in the G22 `LOCAL` list, and a single-quoted word holds no punctuation beyond `._/=:@,+%-`. `<p>` must be its own realpath and its repo's top folder, and the git folder must be a real `<p>/.git` folder with no symlink under it. `hooks/st-approve.py` must have loaded, and no environment variable whose name starts with `GIT_` may be set in the hook environment. The hook input must have a `cwd`, and each target must resolve and be covered. A line that the guard cannot parse is never lifted (G18). A deny is never touched. The hook process's own `os.getcwd()` is never used, because Claude Code may run hooks from another folder than the Bash tool's `cwd`.
- Rationale: three Inspect passes showed that every list of barred words left a gap. Pass 1: a `cd` in `( )`, after `false &&` or in a pipe, an exported `GIT_WORK_TREE`, and `-C "$R"`. Pass 2: substitutions and `-c` keys. Pass 3: brace expansion in the global-option place, such as `-{-git-dir=...,-work-tree=...}` and `--namespace {x,-C,...}`. An allowed form with no expansion characters closes the whole class: the shell words are then the words the guard parsed. The `-C` value is the only place a target can come from. Pass 4 (G20): the rule checks each target before the command runs, so an earlier segment could turn a later target into a symlink (a `checkout` of a branch with a tracked symlink). The same absolute `-C` in every segment, equal to its own top folder after realpath, closes this. `segments()` turns a newline into ` ; ` also inside quotes, so a newline is barred. The Bash tool runs zsh, which keeps a glob group `(...)` as one word where shlex splits it, so a parenthesis outside quotes is barred. Pass 5 (G21) found holes in the same area for the third time: `-C <r>/d/..` passes `normpath` while `chdir` follows a tracked symlink `d`; symlinks inside `.git` (such as `refs/heads` or `objects`) make a scratch command write an outside repo; and the paren-token check could not fail, because `segments()` drops tokens made only of punctuation. So the rule is made simpler, not patched: one command, one fullmatch pattern on the raw text, no `.` or `..` part in `<p>`, and a `.git` folder with no symlink under it. Pass 6 (G22): a single-quoted word of only `|;&()`, or an empty `''`, matched `FORM` while `segments()` split there, which could hide `--no-verify` or an attribution line from the guard. And `rebase -x`, `--exec` and `-s <strategy>` run programs. So the rule is narrowed, with no new parsing: quoted words hold no punctuation, and only the 12 subcommands that take no program from the command text are lifted. `commit -S` runs gpg and a commit with no `-m` runs the editor, but both come from config, not from the text, so `-S` stays lifted (pass 7 F5).
- Known limits (G17 C, G20 item 4, G21 item 4): a crafted repo, meaning the repo's own config and hooks (`core.hooksPath`, the hooks folder, repo-config aliases or filters), a partial-clone fetch, and a parallel Bash call that swaps a folder between the hook and git (pass 5 F6). Each needs a deliberate act. The `GIT_` check reads the hook's environment, so a `GIT_DIR` or `GIT_WORK_TREE` set only in the Bash shell (a profile export or a SessionStart env file) is not seen (pass 7 F2).
- Known issue for later (G22 item 6): today's guard splits a single-quoted word made only of `|;&()` into separate segments in any repo. It is not built here.

### R9 Docs (G16)

- Decision: `README.md` gets one line at the end of the **Git guard** paragraph. `README.md` does not describe `st-worker.sh wait` or `st-goal-check.sh`, so it gets no line for them. `docs/commands.md` describes none of the three commands (its `st-monitor` row names the agent's job only), so it does not change. `docs/harness/model/skills-core.c4:122` names only the goal, ready, pass and needs-user forms of `st-goal-check.sh`. It is outside the owned files, so it stays as it is and goes on the Open line of `result.md` (Inspect F16).

### R10 Test fixtures (US1)

- Decision: add a `date` stub to `$tmp/bin` in `tests/test_st_worker.sh`. It prints `$ST_FAKE_NOW` for exactly `date +%s` when that variable is set, and in every other case runs the real `date` (path saved at setup with `command -v date`). QB1, QB2 and QM4 share `$bt`, and the stub pane text has its digits removed by the normalizer. So these rows now remove `$bt.progress` before their run. Without that, QM4 would be the third unchanged bound and exit 8.
- Scenario 2 needs a real repo: the row runs `git init` in the worker folder `$(wt)` and makes commits there with `-c user.name=t -c user.email=t@t`.

### R11 Setup script points at another feature

- Finding: `scripts/check-prerequisites.sh --require-spec --template plan` returned `specs/009-design-lane` for this checkout. This plan uses `specs/036-goal-loop-batch2/` as the orchestrator passed it.
