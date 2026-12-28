# Research: small git guard

2026-12-28, Claude Code 2.1.358, Python 3.14.10.

## Sources

- `research/guard-need.md`: why the parser can go, and what auto mode judges.
- `research/rule-patterns.md`: the tested patterns, which settings file reaches which session, the first finder.

This file holds only what the plan added.

## R1. The commit finder

- **Decision**: the finder of `rule-patterns.md` with these changes. The line that opens a heredoc stays visible, so `cat > m <<'EOF' && git commit -F m` is found. A run of blank lines costs no time (60,000 lines: 0.01 seconds). It finds a commit in `case`. It hides heredocs with an unquoted tag too, unless their text runs something. A heredoc tag can have a dash or a dot: without that, 96 KB of text took 19 seconds, more than the 10 seconds that a hook has. An escaped `\$(` or backtick does not count as a substitution. It knows `--git-dir <x>` and `--work-tree <x>`. A backslash line break is taken out, as Bash does. A quoted word with no special character counts as the bare word, so `"/usr/bin/git" commit` and `"cd" ../main` are read (S42).
- **Facts**: replayed on the 29,136 saved commands, of which 4,281 have the word commit. Both versions find 2,337 commits. The changed one drops 2, both Python text in `python3 -c "..."` with no commit in it. No command that the old parser can read has a commit for the new finder and none for the old one. No command took longer than 0.01 seconds.
- **Not covered**: 261 saved commands that the old parser cannot read have no judge, so SC-003 was read by hand only for the differences.
- **Changed by the second review of PR #195** (S35): the finder searches only the text that the shell runs. Compared with a real Bash parser (`live.py replay`, tree-sitter-bash, 2026-12-28): 29,136 commands, 2,338 with a commit, 0 different. The finder before it missed one of them: a commit behind a `"$(...)"` with a quote mark in it. This also covers the 261 commands that had no judge. Bad input of 12 KB takes at most 0.8 seconds. Only a contrived text reaches the limit of 10 seconds: 47 KB of nothing but `<<a`.
- **Rejected**: `shlex` with punctuation characters to find the end of the commit. It reads a quoted `;` in a message as the end, so an AI line behind it would pass. The end is searched in the hidden text instead.

## R2. Messages that name `--no-verify`

- **Fact, live**: `git commit -m "docs: explain --no-verify here"`, `git commit -m 'use sort -n'` and `git log --grep=' --no-verify'` are refused. So is each message with ` --no-verify` or ` -n `, or with ` -n` at the end (S36).
- **Fact**: 0 of the 29,136 saved commands have such a message.
- **Decision**: accepted, and README says so (S14).

## R3. Forms that the tested list lets through

| Command | Result | Decision |
|---|---|---|
| `git -c core.hookspath=/dev/null commit` | ran | one more pattern, `git* -c core.hookspath*`, tested live. S7 means it, and git reads the key in any letter case. Other letter cases stay a gap |
| `git push origin @` | ran | one more pattern, `git push* @`, tested live. `@` is `HEAD` (S8) |
| `git push backup`, another remote and no branch | ran | one rule for each such remote (S13). The pattern `git push* backup` works live, and `git push backup feature` still runs |
| `git commit --no-verif`, `git push origin --delet feature` | ran | known gap. Git takes shortened options; each length would need a pattern. Since S18 the second one asks: `git push* origin -*` matches it (live run of 2026-12-28) |
| `git push origin "$(git branch --show-current)"`, and a variable that such a call fills | ran, and pushed `main` | one more pattern, `git push*$*` (S18). Only an unquoted `$(...)` and `B=main; git push origin "$B"` asked before |
| `git push --follow-tags`, `--quiet`, `-v`, `-u`, and an option behind `origin` or `HEAD` | ran | six more patterns (S18). Other options alone stay a gap (S23) |
| `git commit -m 'x' -n --quiet` | ran | `git commit* -n -m*` becomes `git commit* -n -*` (S18) |
| `git push origin v1.0.0` | ran | three more patterns for version tags (S24). Another tag name, such as `release-5`, stays a gap |

The list was run live again: 134 commands with S18, then 14 for S24, all as expected. These run with no question, as wanted: `git config user.nickname x`, `git push -u origin feature:feature -o ci.skip`, `git push origin feature && echo to main`, `git push origin feature@1`, and `git commit` with no `-C` or `-c` whose message names `git push origin main`.

## R4. Where the rules are read and written

- **Decision**: one Python script, `scripts/st-rules.py` (the name: S22). Bash cannot read JSON without `jq`, and `scripts/st-update.sh` already calls Python for the same work.
- **Consequence**: `tests/test_harness_model.sh` counts only `.sh` files in `scripts/`. Its filter gets `.py` too, else the new script could miss from the docs with no red test.
- **Rejected**: the code inside `scripts/st-update.sh`. The session start hook and two skills need it too.

## R5. When `/stratum:st-update` asks

- **Decision**: both new questions come before the OK question of step 3. FR-010 and US4 scenario 4 say that nothing changes before the answers, and step 6 already writes other files.
- **Rejected**: asking in step 6, next to the write.

## R6. A session that starts in a subfolder

- **Fact**: a project file does not reach it, the local file of the main checkout does (F5 of `rule-patterns.md`).
- **Decision**: the session start line names the `add ... local` command there, because `/stratum:st-update` would find a complete project file.

## R7. Tests today

Green on 2026-12-28 before any change: `test_git_guard.py` (252 tests, 196 seconds), `test_approve_hook.py`, `test_session_hooks.sh`, `test_st_update.sh`, `test_update_items.sh`, `test_update_rules.sh`, `test_pr_loop_rules.sh`, `test_worker_rules.sh`, `test_inspect.sh`, `test_research.sh`, `test_local_files.sh`, `test_harness_model.sh`, `test_pin_unique.sh`, `test_lane_steps.sh`, `test_on_demand.sh`, `test_upstream_text_yaml.py`, `test_st_worker.sh` (more than 10 minutes), and the other files that the `Test:` lines of tasks.md name.
