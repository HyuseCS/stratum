# Decisions: 041-guard-substitutions

Decided by the user. On 2026-12-26 the user read the plan P1 to P4 in the brief of worker 187 and said to build it:

- D1 (P1): Today's reader stays as it is, and its answer stands. Rejected: replace the reader with a new parser. Two earlier designs did that, and Codex found 6 and then 7 HIGH faults in them where a guarded command got no question.
- D2 (P2): A small scanner stands in front of the reader, with no new package. The whole guard judges each substitution body, and each heredoc body that goes to a shell, as a command of its own.
- D3 (P3): The scanner takes a question away only on proof. In each other case today's answer stays.
- D4 (P4): When the scanner gives up and the command has a git word and a substitution, the guard asks.
- D5: A `cd` inside a substitution changes neither the folder nor the "left the repo" flag of the outer command. A branch change inside it does count.
- D6: `command -- git ...` and `command -p git ...` are judged like `git ...`. The read-only list can also hold `merge-base`, `grep`, `ls-files`, `ls-tree`, `cat-file` and `rev-list`.
- D7: Row H2 of the 019 contract (`git commit -m x` as text in a `cat` heredoc) turns from deny to no question. The approve channel still refuses it, and `unjudgeable()` does not change.

Decided by the session, for the user to check at the spec gate:

- D8: The scanner runs only when the command has a git word. A command with no git word gets no question, as today. Rejected: scan each command (more time, and a scanner fault could then stop a command that has nothing to do with git).
- D9: The scanner can take a question away only from a command that has a substitution or a heredoc. Each other command keeps today's answer in full. Rejected: use the proof for each command (outside the issue).
- D10: A `git commit` inside a substitution, or in a heredoc that goes to a shell, gets the answer "Commit form denied", also when the same commit alone gets no question. The approve channel cannot judge that form (019, FR-004 to FR-007), and it is so today for the unquoted form. "The same answer as alone" holds for each other guarded command.
- D11: A mode that holds only when git is the whole command does not hold inside a substitution. So a push with `push: auto`, and a scratchpad repo command, ask inside `$(...)`. README already says that the push must be the whole command.
- D12: A form that runs the text of a value is no proof, even in a command of the no-run list: zsh `${(e)x}`, bash `${x@P}`, a number test in `[[ ]]`, `test` or `[ ]`, `-v` of `test` and `printf`, `rg --pre`, `sort --compress-program`, and `git grep -O`. Today's answer stays there. Rejected: name them as known limits (the check is one short pattern, and a reviewer finds these forms at once).
- D13: An assignment that can change which program runs (`PATH`, also `path` in zsh, `LD_*`, `GIT_*`, `BASH_*`, `ENV`, `IFS`, a pager or an editor name) is no plain assignment, so it is no proof.
- D14: The generator test compares the answer of the guard with the answer of the same guard with the proof switched off. That second answer is today's reader plus the added judging, so it is never weaker than today's reader. Rejected: a frozen copy of the old guard in `tests/` (760 lines to keep), and `git show` of an old commit (CI has a shallow clone).
- D15: Known limits stay for programs that the guard does not know: `bash -c`, `xargs`, `timeout`, `sudo` (040, D66 item 3), and a script file that one command writes and a later command runs.
- D16: The answer change on the real commands is measured on this machine, with the private file of real commands. Only the counts go into the repo.
- D17 (plan and Inspect phase, for the "OK to build?" gate): Two forms stay weaker than today, as known limits K9 and K10 of `research.md`. K9: in `zsh`, a quoted `{` in front of a closing brace (`if { echo '{'} git push`) beside a substitution with quotes. K10: a program name that is set with no assignment (`read PATH`, `printf -v PATH`, `${PATH::=.}`). Today asks there only because it cannot read the words around it. Rejected: a rule for K9 (5 more real commands ask, and nobody writes the form by accident).
- D18 (plan phase): `test`, `[`, `[[`, `sort` and `rg` are not on the no-run list. Each has a form that runs a value or a program, and a pattern for each form was the longest part of the proof. Off the list they still count as read exactly when no git text stands in the command. Measured: no answer changes on the 29,136 real commands. `printf` stays on the list with its pattern (without it, 5 more denials).