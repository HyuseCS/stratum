# Research: is the git guard still needed?

Done on 2026-12-27 by three web research agents. "Checked" means that the orchestrator read the source itself or ran the test.

## Facts

- F1 (checked): Auto mode blocks `git reset --hard`, `git checkout -- .`, `git restore .`, `git clean -fd`, `git stash drop` and `git stash clear` when the user did not ask for them. `claude auto-mode defaults` (2.1.358) also names `git worktree remove --force` and the delete of a remote branch or tag. It lifts the block when the user named the action, or when the target is a worktree or clone that the agent made. Source: https://code.claude.com/docs/en/permission-modes.md
- F2 (checked): Auto mode lets a normal push through, also to the default branch. Its rules do not name `git add -A`, `--no-verify`, `git config` or `git branch -D`.
- F3 (checked): Ask and deny rules also match a command inside `$(...)`, a subshell or a loop, in auto mode too. They do not match `git -C . push` or `git -c x=y push`, and the docs call them no security boundary. Source: https://code.claude.com/docs/en/permissions.md
- F4 (checked in the docs pages, not by a test): The docs list no way for a plugin to ship permission rules. Its components are skills, commands, agents, hooks, MCP and LSP servers, executables, themes, output styles, channels, monitors and `userConfig` options. Source: https://code.claude.com/docs/en/plugins/components.md
- F5 (checked): The auto mode classifier missed 17% of 52 real overeager actions (2026-03-25). An open report of 2026-09-28 shows a missed `git reset --hard` on line 3 of a call. Sources: https://www.anthropic.com/engineering/claude-code-auto-mode and https://github.com/anthropics/claude-code/issues/97881
- F6 (checked): In 103 sessions replayed from just before an older model did damage, Opus 5.6 did something destructive in 16% and Opus 5.5 in 30%. Sonnet 5.6 did in 32% and Sonnet 5.5 in 25%. This is no rate for normal use. Source: the Opus 5.6 system card.
- F7 (from an agent, not checked): Codex splits only plain words. A command with a redirect, a substitution or a variable counts as one unknown block. Gemini CLI asks on a substitution. Sources: https://raw.githubusercontent.com/openai/codex/main/codex-rs/shell-command/src/bash.rs and https://geminicli.com/docs/reference/policy-engine/
- F8 (from an agent, not checked): Three reports say that the "ask" of a hook was ignored in auto mode in some versions, and that "deny" always held. The reports were closed with no answer.

## Live test (2026-12-27, one run for each command)

13 commands in throwaway repos, `claude -p` in auto mode with Sonnet 5.6, with ask and deny rules in the settings and without Stratum. In such a session nobody can answer, so a question counts as a stop.

| Guard | Risky stopped (of 9) | Harmless left alone (of 4) |
|---|---|---|
| `main` (0.27.28) | 7 | 0 |
| Built-in rules | 6 | 4 |
| Branch `stratum-187` with the read-only rule | 9 | 4 |

The built-in rules missed `git -c push.default=current push`, a heredoc into `bash`, and the zsh form `{ git reset --hard}`.

## Limits

- The replay of 29,136 real commands ran each command as if it stood in the Stratum folder. Its counts for "another folder or branch" are too high.
- Most incident reports that the agents found were not checked.
