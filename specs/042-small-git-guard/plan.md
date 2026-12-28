# Implementation Plan: small git guard

**Branch**: `stratum-187_small` | **Date**: 2026-12-28 | **Spec**: [spec.md](spec.md)

## Summary

The guard hook shrinks from 763 lines to fewer than 300 and looks only at commits. A list of permission rules in one JSON file stops the other risky commands. One small Python script reads that list, tells what is missing and adds it. `/stratum:st-init` and `/stratum:st-update` call the script after the user's OK, and the session start hook warns until the rules are there.

## Technical Context

**Language**: Python 3 standard library, Bash, Markdown skills. No new dependency.
**Tests**: `python3 tests/<name>.py`, `bash tests/<name>.sh`. shellcheck through `uvx --from shellcheck-py==0.11.0.1 shellcheck`.
**Platform**: Claude Code 2.1.358 on Linux, and the saved machines of `st-worker`.
**Limits**: hook under 300 lines, no code that looks for risky commands in shell text. No version bump. Nothing changes the user settings file.

## Constitution Check

The project has no constitution and no app ordinance. The limits come from D29 to D35 and S1 to S26 in `decisions.md`. The spec has no program. No decision is open.

## Parts

1. **The list**, `templates/git-rules.json`: 42 patterns, all tested live (`research/rule-patterns.md`, `live.py`).
2. **The script**, `scripts/st-rules.py`: `show`, `check`, `add`. Contract: `contracts/rules-script.md`.
3. **The hook**, `hooks/st-git-guard.py`, written new: finds commits, checks form, message, agent, worker branch and commit setting. Contract: `contracts/guard-hook.md`.
4. **Setup and update**: two audit rows, two questions, all before anything is written.
5. **Worker**: `--push` goes, the guard file of a worker is `{"commit":"auto","branch":"<branch>"}`.
6. **Texts**: skills, agents, README, DESIGN and the harness docs. Contract: `contracts/texts.md`.

No `data-model.md`: the two data files are described in the contracts.

## Files

| Change | Files |
|---|---|
| New | `templates/git-rules.json`, `scripts/st-rules.py`, `tests/test_git_rules.py`, `specs/042-small-git-guard/live.py` |
| Written new | `hooks/st-git-guard.py`, `tests/test_git_guard.py` |
| Code | `.claude-plugin/plugin.json` (only `commit` stays), `hooks/st-phase.py` (one line, S21), `hooks/st-session-start.sh`, `scripts/st-update.sh`, `scripts/st-worker.sh` |
| Skills and agents | `skills/st/SKILL.md`, `skills/st-init/SKILL.md`, `skills/st-status/SKILL.md`, `skills/st-update/SKILL.md`, `skills/st-pr/SKILL.md`, `skills/st-pr/loop.md`, `skills/st-worker/SKILL.md`, `skills/st-build/SKILL.md` (GT8, S29), nine files in `agents/` (GT8) |
| Docs | `README.md`, `DESIGN.md`, `docs/harness/model/*.c4`, `docs/harness/atlas/data.mjs`, and the generated `docs/harness/README.md`, `atlas.html`, `SYSTEM.md` |
| Tests | `tests/test_approve_hook.py`, `test_phase_hook.py`, `test_st_worker.sh`, `test_st_update.sh`, `test_session_hooks.sh`, `test_pr_loop_rules.sh`, `test_worker_rules.sh`, `test_update_rules.sh`, `test_on_demand.sh`, `test_inspect.sh`, `test_harness_model.sh` |

No change: `hooks/st-approve.py` (the guard file stays protected), `statusline/st-statusline.sh` (it reads only `commit`, from the project), `agents/st-git.md`, `agents/st-monitor.md`, `skills/st-autonomous/SKILL.md`.

## Old guard tests that go

`tests/test_git_guard.py` had 252 tests before the build (research.md R7). Small versions of the commit setting, form, message, grant, agent and worker branch tests stay.

| Group | What it checked | Why it goes |
|---|---|---|
| Modes for reset, clean, discard, branch and worktree | the hook asked or refused by setting | settings are gone (S5); auto mode judges, or kept rules (D34) |
| Force push, remote delete, `git add -A`, `--no-verify` | the hook read the command | built-in rules; `live.py` checks them in Claude Code itself |
| `git config` | the hook refused each write | no rule by D31 |
| `git remote`, ref moves, rebase, merge family | the hook asked | no rule by D31 and S25 |
| Quotes, heredocs, redirects, aliases, `CommentBorderTest` | the parser read shell text right | no parser (D29) |
| Scratch folder lift | no question in the scratchpad | a commit there follows the setting of the project (D35), other commands get no question |
| `WorkerPushTest`, `UserPushTest` | own-branch push with `push`, `pane`, `url` | a push that names a feature branch runs for all (D32, S12) |
| Commit in another folder, `cd`, `-C`, amend | an extra question | with a grant and in a worker the question stays (S31), else D35 and S3 |

Three old expectations change: with a grant, an amend and a commit with `--trailer` no longer ask only for that. A heredoc that writes a file with a commit line in it is silent, because no commit runs.

## Security note

This feature changes what stops an agent. "Judge" is the auto mode classifier: it can miss (17% of bad actions in its makers' test). In Manual mode the normal permission question of Claude Code comes in its place. In bypass mode, a row with "judge" or "nothing" has no stop at all.

| Action | Today | After |
|---|---|---|
| `git add -A`, `git add .`, `--no-verify`, `commit -n`, `-c core.hooksPath`, delete of a remote branch | hook refuses | rule refuses |
| Force push, push to `main`, `master` or the default branch, push with no branch, with the name in a variable or of a tag that starts with `v` and has a dot (S24) | hook asks | rule asks, also in auto mode |
| Push that names a feature branch | hook asks | nothing asks. Instructions hold the three cases of D33 |
| Commit setting, message, commit by a Stratum subagent, worker on another branch | hook | hook |
| `reset --hard`, `checkout -- .`, `clean -f`, `worktree remove --force` | hook, by setting | judge, which names them. Rules in a project that keeps its old values |
| `branch -D`, `worktree prune` | hook, by setting | judge, but its rules do not name them. Rules in a project that keeps its old values |
| `git config` writes, also of `core.hooksPath` | hook refuses | judge, but its rules do not name them |
| Changes with `git remote` | hook asks | judge, which names them |
| `rebase`, `update-ref`, `branch -f`, `fetch a:b`, `-c alias.x=...`, and merge, pull, cherry-pick, revert and am in another folder or on another branch (S25) | hook asks | judge, but its rules do not name them |
| `commit --amend` | hook asks | judge, for pushed commits and commits of other sessions |
| `git add` by a Stratum subagent (S16) | hook refuses | its instructions only. Its commit is refused |

**Known gaps**, in README in the same groups:

- **Other spellings (S23)**: a rule compares text. A path to git, `bash -c`, a script file, shortened or grouped short options (`--no-verif`, `-qnm`), rare push options alone, a push to a URL with no branch, a push of `'refs/heads/*'`, `git add ./`, `git add *`, `git add :/` and `git am -n` get past it.
- **Where a push goes**: only a tag such as `v1.0.0` asks (it starts with `v` and has a dot). `1.0.0`, `v2` and `release-5` look like a branch and run. A git config that maps a branch to `main`, and a default branch with another name while `origin/HEAD` is not set, are not seen. A remote that only one worktree has (`git config --worktree`) is not seen in a push from another checkout (`git -C ../wt push backup`). A push with no branch to a remote that was added or renamed after the rules were written (`git push backup`) runs with no question: run `/stratum:st-update` after such a change. The next session start says that rules are missing. (S50) A repo in which each git call fails, for example with a broken `.git/config`, looks like a folder with no repo, so the check says nothing. A push cannot run there either (S51).
- **Stopped by mistake**: a branch whose name ends in `main`, `master` or the name of the default branch, such as `add-domain`, starts with `v` and has a dot, such as `v2.1-fix`, starts with `@`, such as `@team/feature`, has `refs/tags/` in it, such as `prefs/tags/editor`, or is the name of a second remote, asks (S6, S9, S13, S24, S53). So does a push with `--follow-tags`, one with an option behind the remote, such as `git push origin -u my-feature` (S18), and one whose option value ends in `main`. A message with ` --no-verify`, ` -n ` or ` -c core.hooksPath`, or with ` -n` at the end is refused (S14, S36). A search for these words is refused too (`git grep -- '--no-verify'`), and so is a commit with an apostrophe in a comment behind it (`# don't`). In a project that keeps `clean` as a rule, a dry run with an `f` in its path is stopped too (`git clean -n docs/file.md`). Text that names `git commit` can count as a commit when it stands in a `"$(...)"` that has quotes, an apostrophe or a single bracket such as `1)` in its text (a PR text in a heredoc: use `--body-file`), or in a heredoc whose first line also starts a shell (`cat > notes.md <<'EOF' && bash check.sh`). With `git -C` or `git -c` in front, `git -C <folder> stash push` asks, and words such as "push to main" in a commit or stash message can trigger a rule: run git from the folder.
- **Commits that the hook misses**: behind a program that starts it, such as `bash -c`, `sudo`, `xargs`, `uv run` or `eval`; in a script; after a redirect; after an option of `env`, `nice`, `time` or `timeout`, or after `env` with a whole `'NAME=value'` in quotes that has a space, a `$` or another special character in it; with a name that is put together, such as `$g commit`; in a `case` inside `"$(...)"`; with `--namespace x`; with `git -C $(...)` without quotes when a space is in it; and when a quote mark hides it: after a heredoc with the tag `<<\EOF`, after a comment right behind `(`, `|` or `&`, or after a `"$(...)"` that has quotes and brackets in its text. The hook reads the name of a variable, not its value: an AI line in `git commit -m "$MSG"` is not seen, and with `.stratum/commit-standard` such a commit is refused. Not seen either: an AI line in a `-F <file>` message or from `git -c trailer.*`, and one with a redirect right in front of its text (`-m 2>/dev/null '...'`) or behind `>| <file>`. No `python3`, a stop of the hook before its checks, or a timeout (10 seconds): the commit runs with no check. An error inside the checks asks.
- **Whose setting counts**: the folder where the session starts, also for a commit in another project, and after `/cd`. The list of staged files in the question is also that of the session's folder, and it names the folder. Old, stricter settings are read only from the main checkout's `.stratum`: those of a Stratum project in a subfolder of a repo, or beside a bare repo in a folder named `.git`, are not named at the session start. In a subfolder session with old settings, or when the top of the repo has no rules either, the start line names `/stratum:st-update` first, and at the next start the command for the subfolder. In the second case the answer "only this machine" needs no second step (S53).
- **Rules that do not load or do not stay**: an agent can edit the settings file that holds them (auto mode judges that, bypass mode allows it). The local file reaches no worktree when the repo is the home folder, when another user owns it, or on Windows. Managed settings can turn project rules off, and cloud sessions with several repos do not read them. When git tracks `.claude/settings.local.json`, the rules of "only this machine" show there as a change, and Stratum never commits that file. A settings file with the git flag `assume-unchanged` counts as one with no open change.

**The update is the weakest moment** (US4). Until the user's yes in `/stratum:st-update`, only the judge and the session start line are there, and a session that already runs does not even show the line.

**The text of the PR must say**: update the plugin, restart each running session, then run `/stratum:st-update` in each project, a second time if the first run did the update: the old version of it does not know the git rules. A running session loses the old guard and shows no line. Rare spellings such as `git push -qf` and `git add -vA` get past the rules (S23). The plugin options other than `commit` have no effect now (S26): reset, clean, discard, branch delete and worktree delete ask no more, also with a value in `/plugin config` or in the guard file of a linked worktree. A commit in a throwaway repo of the scratchpad follows the commit setting of the project (D35), so with `ask` it asks now.

**Rollback**: with the old plugin back, a setting that was taken out of the guard file means the plugin option, else `ask`. The rules stay until someone takes them out of `permissions`.

**Settings writes**: the script writes only in the project or its main checkout, never through a link, never the user settings file, and never a file that it cannot read as JSON. It writes a temp file and renames it. It does not write the guard file: `/stratum:st-update` edits that, behind the ask of `hooks/st-approve.py` (S19). No secret, sign-in, personal data or outside service is touched.

## Checks before the first release

1. **Live run** (SC-001, SC-002, US5): `live.py`, gate for the first release (the merge of the PR). It needs a Claude login and costs about 41 short Sonnet sessions, more when a session leaves commands out and runs again. CI does not run it.
2. **Replay** (SC-003): the finder of the built hook over the saved commands, same gate. The saved commands are private and stay outside the repo.
3. **The user's click pass** of `quickstart.md`, same gate.

## Validate

Date: 2026-12-28. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | none |
| 2. Test coverage per requirement | CONCERN | F13 |
| 3. Breaking changes | PASS | none |
| 4. Security and privacy | CONCERN | F13, F14, F15 |

Closed on 2026-12-28, checked again with the code block of contracts/guard-hook.md: F1 to F12. F13 to F15 below were fixed after this verdict by the session: 36 of 36 cases, and the same 2,337 commits in the saved commands.

F13. contracts/guard-hook.md:23 and :39 The opening line of a heredoc ends at a backslash line break, but the shell joins the next line to it. So `cat > m <<'EOF' && \` with `git commit -F m` on the next line runs with no question and no check. The old hook refuses it, and no GH case or known gap names it. -> Fix: in `MASK`, `[^\n]*\n` behind the tag becomes `(?:\\\n|[^\n])*\n`, and `head` is `re.match(r"(?:\\\n|[^\n])*", t)[0]`. Add the command to GH20. Tested: both forms are refused, and 170 other rows do not change.
F14. spec.md:19, spec.md:137, plan.md:82 and decisions.md:46 say "version tag" and "start like a version", but `git push* v*.*` means: starts with `v` and has a dot. The tags `1.0.0` and `v2` run, and the branches `vendor.update` and `validate-x/a.b` ask. -> Fix: use these exact words, and add `1.0.0` and `v2` to the gap.
F15. plan.md:83 The new `)` in `COMMIT` also counts `echo "$(date) git commit done"` as a commit. The gap names only a line that starts with `git commit`. -> Fix: add "or has it right after a `)`".
