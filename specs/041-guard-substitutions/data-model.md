# Data model: 041-guard-substitutions

Nothing is stored. These values live for one hook call.

## Part

A tuple that `scan()` returns for one script.

| Place | Name | What it is |
|-------|------|------------|
| 0 | text | The script as it stands in the command. For a backtick pair: with its backslashes taken away, as the shell does it. |
| 1 | commands | A list of commands, each a list of words, from `segments()`. A mark stands where a substitution was. |
| 2 | substitutions | A list of parts. Mark number `n` is `substitutions[n]`. Each number is in exactly one command. |
| 3 | heredoc texts | A list of strings, in order. |

A script that `scan()` cannot read has no part: it raises (FR-010).

## Mark

`$`, `\x9a`, the number in digits, `\x9b`. A command with a character from `\x80` to `\x9f` in it is a give-up, so a mark is never a character of the user.

## State of one answer

| Name | Values | Rule |
|------|--------|------|
| `decision` | none, `ask`, `deny` | Only goes up, by `note()`. A `read()` that falls back to lines goes back to the value from before that `read()`. |
| `reasons` | a list of texts | The same. The output has each text one time. |
| `here` | a folder, or none for "not known" | A body gets the value of the command around it. The value from before comes back behind the body. |
| `left` | bit 1: another repo. Bit 2: another branch | Behind a body, bit 1 is as before it, and bit 2 stays. |
| `commit` | yes or no | Yes as soon as any part has a `git commit`. Then `unjudgeable(command)` makes the denial (D10). |

## What goes down from a part to its substitutions

| Name | Rule |
|------|------|
| `sure` | A part with a proof gives it to each part in it. |
| `shell` | Yes when this part, or a part around it, has a command with a shell word. Then a part in it gets no proof of its own, and its heredoc texts are judged. |

## The two flags of `proven()`

| Flag | Yes when |
|------|----------|
| `text` | a git word stands in a heredoc text, or in a command that is not git |
| `runs` | a command is a git command that is not read-only, or a command that is not on the no-run list, or has a form that runs a value |

For `text`, each mark in a command counts as a blank.

Proof needs: each command is read exactly (plan.md section 4), a substitution or a heredoc is there, and not both flags.

## The lists

| Name | Holds |
|------|-------|
| read-only git | FR-008, word for word: `diff`, `show`, `status`, `log`, `rev-parse`, `worktree list`, `merge-base`, `grep`, `ls-files`, `ls-tree`, `cat-file`, `rev-list` |
| no-run | today's `INERT`, and `test`, `[`, `[[`, `done`, `fi`, `esac`, `}`, `for`, `grep`, `rg`, `head`, `tail`, `sort`, `uniq`, `cut`, `tr`, `jq`, `sleep`, `date`, `basename`, `dirname`, `stat`, `diff` |
| names that are no plain assignment | `PATH`, `path`, `ENV`, `IFS`, `VISUAL`, a name that ends in `PAGER` or `EDITOR`, a name that starts with `LD_`, `GIT_` or `BASH_` |
| forms that run a value | [research.md](research.md) R2 and R3 |

`INERT` itself does not change: today's reader uses it.
