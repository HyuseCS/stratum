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

1. **The list**, `templates/git-rules.json`: 38 patterns, all tested live (`research/rule-patterns.md`).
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
| Skills and agents | `skills/st/SKILL.md`, `skills/st-init/SKILL.md`, `skills/st-status/SKILL.md`, `skills/st-update/SKILL.md`, `skills/st-pr/SKILL.md`, `skills/st-pr/loop.md`, `skills/st-worker/SKILL.md`, nine files in `agents/` (GT8) |
| Docs | `README.md`, `DESIGN.md`, `docs/harness/model/*.c4`, `docs/harness/atlas/data.mjs`, and the generated `docs/harness/README.md`, `atlas.html`, `SYSTEM.md` |
| Tests | `tests/test_approve_hook.py`, `test_phase_hook.py`, `test_st_worker.sh`, `test_st_update.sh`, `test_session_hooks.sh`, `test_pr_loop_rules.sh`, `test_worker_rules.sh`, `test_update_rules.sh`, `test_on_demand.sh`, `test_inspect.sh`, `test_harness_model.sh` |

No change: `hooks/st-approve.py` (the guard file stays protected), `statusline/st-statusline.sh` (it reads only `commit`, from the project), `agents/st-git.md`, `agents/st-monitor.md`, `skills/st-autonomous/SKILL.md`.

## Old guard tests that go

`tests/test_git_guard.py` has 252 tests. Small versions of the commit setting, form, message, grant, agent and worker branch tests stay.

| Group | What it checked | Why it goes |
|---|---|---|
| Modes for reset, clean, discard, branch and worktree | the hook asked or refused by setting | settings are gone (S5); auto mode judges, or kept rules (D34) |
| Force push, remote delete, `git add -A`, `--no-verify` | the hook read the command | built-in rules; `live.py` checks them in Claude Code itself |
| `git config` | the hook refused each write | no rule by D31 |
| `git remote`, ref moves, rebase, merge family | the hook asked | no rule by D31 and S25 |
| Quotes, heredocs, redirects, aliases, `CommentBorderTest` | the parser read shell text right | no parser (D29) |
| Scratch folder lift | no question in the scratchpad | nothing asks there now |
| `WorkerPushTest`, `UserPushTest` | own-branch push with `push`, `pane`, `url` | a push that names a feature branch runs for all (D32, S12) |
| Commit in another folder, `cd`, `-C`, amend | an extra question | D35 and S3 |

Four old expectations change: with a grant, an amend, a commit in another checkout, one with `--trailer` and one on another branch no longer ask only for that. A heredoc that writes a file with a commit line in it is silent, because no commit runs.

## Security note

This feature changes what stops an agent. "Judge" is the auto mode classifier: it can miss (17% of bad actions in its makers' test). In Manual mode the normal permission question of Claude Code comes in its place. In bypass mode, a row with "judge" or "nothing" has no stop at all.

| Action | Today | After |
|---|---|---|
| `git add -A`, `git add .`, `--no-verify`, `commit -n`, `-c core.hooksPath`, delete of a remote branch | hook refuses | rule refuses |
| Force push, push to `main`, `master` or the default branch, push with no branch or with the name in a variable | hook asks | rule asks, also in auto mode |
| Push that names a feature branch or a tag (S24) | hook asks | nothing asks. Instructions hold the three cases of D33 |
| Commit setting, message, commit by a Stratum subagent, worker on another branch | hook | hook |
| `reset --hard`, `checkout -- .`, `clean -f`, `worktree remove --force` | hook, by setting | judge, which names them. Rules in a project that keeps its old values |
| `branch -D`, `worktree prune` | hook, by setting | judge, but its rules do not name them. Rules in a project that keeps its old values |
| `git config` writes, also of `core.hooksPath` | hook refuses | judge, but its rules do not name them |
| Changes with `git remote` | hook asks | judge, which names them |
| `rebase`, `update-ref`, `branch -f`, `fetch a:b`, `-c alias.x=...`, and merge, pull, cherry-pick, revert and am in another folder or on another branch (S25) | hook asks | judge, but its rules do not name them |
| `commit --amend` | hook asks | judge, for pushed commits and commits of other sessions |
| `git add` by a Stratum subagent (S16) | hook refuses | its instructions only. Its commit is refused |

**Known gaps**, in README in the same groups:

- **Other spellings (S23)**: a rule compares text. A path to git, `bash -c`, a script file, shortened or grouped short options (`--no-verif`, `-qnm`), rare push options alone, `git add ./` and `git am -n` get past it.
- **Where a push goes**: a tag name looks like a branch name. A git config that maps a branch to `main`, and a default branch with another name while `origin/HEAD` is not set, are not seen.
- **Stopped by mistake**: a branch whose name ends in `main` or `master`, such as `add-domain`, asks (S9). A message with ` --no-verify`, or with ` -n` at its end, is refused (S14). With `git -C` or `git -c` in front, words such as "push to main" in a commit or stash message can trigger a rule: run git from the folder.
- **Commits that the hook misses**: in `bash -c`, in a script, after `sudo` or `xargs`, a `git switch` in the same call, and an AI line that `git -c trailer.*` adds. No `python3`, a crash or a timeout (10 seconds) of the hook: the commit runs with no check.
- **Whose setting counts**: the folder where the session starts, also for a commit in another project or in the main checkout of a worker, and after `/cd`.
- **Rules that do not load or do not stay**: an agent can edit the settings file that holds them (auto mode judges that, bypass mode allows it). The local file reaches no worktree when the repo is the home folder, when another user owns it, or on Windows. Managed settings can turn project rules off, and cloud sessions with several repos do not read them.

**The update is the weakest moment** (US4). Until the user's yes in `/stratum:st-update`, only the judge and the session start line are there, and a session that already runs does not even show the line.

**The text of the PR must say**: run `/stratum:st-update` in each project. Close or restart each running session, because it loses the old guard and shows no line. The plugin options other than `commit` have no effect now (S26): reset, clean, discard, branch delete and worktree delete ask no more, also with a value in `/plugin config` or in the guard file of a linked worktree.

**Settings writes**: the script writes only in the project or its main checkout, never the user settings file, and never a file that it cannot read as JSON. It writes a temp file and renames it. It does not write the guard file: `/stratum:st-update` edits that, behind the ask of `hooks/st-approve.py` (S19). No secret, sign-in, personal data or outside service is touched.

## Checks before the first release

1. **Live run** (SC-001, SC-002, US5): `live.py`, gate for the first release (the merge of the PR). It needs a Claude login and costs about 25 short Sonnet sessions. CI does not run it.
2. **Replay** (SC-003): the finder of the built hook over the saved commands, same gate. The saved commands are private and stay outside the repo.
3. **The user's click pass** of `quickstart.md`, same gate.
