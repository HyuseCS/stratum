# Data model: 041-guard-substitutions

Nothing is stored. These values live for one hook call.

## Part

A tuple that `scan()` returns for one script.

| Place | Name | What it is |
|-------|------|------------|
| 0 | text | The script as it stands in the command. For a backtick pair: with its backslashes taken away, as the shell does it. |
| 1 | commands | A list of commands, each a list of words, from `segments()`. A mark stands where a substitution was. The last one is `:` with each redirect target, in its quotes, and an empty word (W62). |
| 2 | substitutions | A list of parts. Mark number `n` is `substitutions[n]`. Each number is in exactly one command. |
| 3 | heredoc texts | A list of strings, in order. With an unquoted end word: with the backslash in front of `$`, a backtick and a backslash taken away, as the outer shell does it. The substitutions are read from the text as it is written. |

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
| `tries` | a number | How often `attempt()` ran for this command. Behind 64 it raises, and that is a give-up. |

`away()` and `off_branch()` keep their answer for each folder until the hook ends: the guard runs none of the commands, so the repo and the branch of a folder do not change (T8).

## What goes down from a part to its substitutions

| Name | Rule |
|------|------|
| `sure` | The proof of the whole command (`proven()`, D22) is given to each part in it. No part gets a proof of its own. |
| `shell` | Yes when this part, a part around it, or a substitution in it at any depth, such as `>(bash)`, has a command or a word with a shell word (`SHELL_WORD`, plan.md section 3). Then the heredoc texts of the part are judged, when there is no proof (FR-004). `shell` does not change a proof. |

## The two flags of `proven()`

| Flag | Yes when |
|------|----------|
| `text` (`git_text` in the code) | a git word stands in a heredoc text, in a command that is not git, or in the words behind `git` and `-C <dir>` |
| `runs` (`can_run` in the code) | a command is a git command that is not read-only, or a command that is not on the no-run list and not only plain assignments, or has a form that runs a value |

For `text`, each mark in a command counts as a blank.

Proof needs: each command is read exactly (plan.md section 4), a substitution or a heredoc is there, not both flags, and, with a git command that is judged by its folder, no `cd` or `pushd` behind a loop word or a function (D22), no `..` behind a `cd` or `pushd`, and no `switch`, `checkout` or `symbolic-ref` anywhere in the text (plan.md section 4). A git command with a brace expansion in one of its words (`BRACES`) is not read exactly, and neither is one that is not read-only and has a glob in a word that starts with `-`. A command of a Stratum agent with the word `add` gets no proof at all: `attempt()` looks at that.

## The lists

| Name | Holds |
|------|-------|
| read-only git | FR-008, word for word: `diff`, `show`, `status`, `log`, `rev-parse`, `worktree list`, `merge-base`, `grep`, `ls-files`, `ls-tree`, `cat-file`, `rev-list` |
| no-run | today's `INERT`, and `done`, `fi`, `}`, `for`, `grep`, `head`, `tail`, `uniq`, `cut`, `tr`, `jq`, `sleep`, `date`, `basename`, `dirname`, `stat`, `diff`. Not `test`, `[`, `[[`, `sort` and `rg` (D18). `esac` is not on it: it ends a command (`ZSH_COMMAND_ENDS`, plan.md section 4) |
| names that are no plain assignment | `PATH`, `path`, `ENV`, `IFS`, `VISUAL`, a name that ends in `PAGER` or `EDITOR`, a name that starts with `LD_`, `GIT_` or `BASH_`; `functions`, `NULLCMD`, `READNULLCMD`; `OPTIND`, `RANDOM`, `SRANDOM`, `HISTCMD` (a value for these four is worked out as a number). The same list holds for each name of a `for`, for each word of a command that is `<name>=` (D22), and for a name behind a `{` or a `,` in a word. A name with braces in front of a `=` counts too, whatever it holds |
| forms that run a value | [research.md](research.md) R2, R3 and R8. Of the commands, only `printf` and `git grep` have a pattern. Each assignment or `for` over a name of three or more capital letters or `_`, or over `status`, counts as one |

`INERT` itself does not change: today's reader uses it.
