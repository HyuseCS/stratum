# Contract: the guard hook

`hooks/st-git-guard.py`, new file text. It has 215 lines: the aim of fewer than 200 is missed, the limit of fewer than 300 holds (SC-004). It imports nothing from `hooks/st-approve.py`. The tests are in `tests/test_git_guard.py`, new file text too.

## Order

1. Read the hook input. A command without the word `commit`, read with its backslash line breaks taken out, ends the hook at once. No `COMMIT` match in the hidden text: print nothing (FR-006), also when the command cannot be read.
2. Project = `CLAUDE_PROJECT_DIR`, else `cwd` (D35). `stratum_dir(project)` walks up as it does now. The guard file, `commit-standard`, `st-grant.json` and `state.json` are read there. The staged files and the checked-out branch for the worker check are read at `cwd` (S31).
3. The call has a form that cannot be checked (`UNCHECKED`): `deny` with `FORM_DENY`.
4. For each commit in the call: words that `shlex.split` cannot read: `deny` with `FORM_DENY`. A bad message: `deny` with the text of `message_deny()`.
5. For the call: Stratum subagent other than `stratum:st-git`: `deny` with `AGENT_DENY`. Guard file has `branch`, and it is not the checked-out branch or the call can go away: `ask`. Then the commit setting. A call can go away (`away`, S31) when its hidden text has `cd`, `pushd`, `switch`, `checkout`, `symbolic-ref`, `-C`, `--git-dir`, `--work-tree`, `GIT_DIR=` or `GIT_WORK_TREE=`. The first five count only as a word of their own, not in a path such as `src/checkout/page.ts`. `cd` or `-C` to the folder of the call, written as `cwd` and without quotes, does not count.
6. The strongest decision wins (`deny`, then `ask`), and each reason of that strength shows once.

The commit setting is `commit` of the guard file, else `CLAUDE_PLUGIN_OPTION_COMMIT`, else `ask`. A value that is not `auto`, `ask` or `deny` counts as missing. `ask` with a commit grant (`granted(cwd, session)`, code as it is) runs, but not when the call can go away: then it asks. `ask` and `deny` show `git commit (commit: <mode>)`, a line break, and `staged_summary(cwd)`.

`--amend` and `git -c` get no code. `cd` and `git -C` count only for a grant and in a worker (S31): the hook does not work out where the commit goes (D35), and with `auto` and no worker file nothing asks. The old settings get no code: nothing reads them.

## Finding a commit

This code was compared with the old parser on 29,136 saved commands (research.md R1). Copy it as it is.

```python
MASK = re.compile(r"""<<-?[ \t]*(['"]?)([\w.-]+)\1(?:\\\n|[^\n])*\n(?:.*?\n)??\t*\2(?=\n|$)|\\.|(?:^|(?<=[\s;]))#[^\n]*"""
                  r"""|\$'(?:\\.|[^'\\])*'|'[^']*'|"(?:\\.|[^"\\])*\"""", re.S)
SHELL = re.compile(r"(?:^|[\s/;&|])(?:ba|z|da)?sh\b[^\n;&|]*$")
COMMIT = re.compile(r"(?:^|[;&|(){`\n]|(?<![\w-])(?:then|do|else|elif|if|while|until|!)\s)[ \t]*"
                    r"(?:(?:env|command|builtin|exec|time|nohup|nice|timeout\s+\S+|\w+=\S*)[ \t]+)*"
                    r"(?:[\w./~-]*/)?git(?:\s+(?:(?:-[Cc]|--git-dir|--work-tree)\s+\S+|-(?!(?:[Cc]|-git-dir|-work-tree)\s)\S+))*"
                    r"\s+commit(?![\w-])")
END = re.compile(r"[;|()\n]|(?<![<>])&(?!>)")
UNCHECKED = re.compile(r"\\\n|<<|`|\$\(|\$\{[\s|]|[<>]\(")
RUNS = re.compile(r"(?<!\\)\$\(")


def hide(m):
    t, before = m[0], m.string[:m.start()]
    if t == "\\\n":
        return ""
    head = re.match(r"(?:\\\n|[^\n])*", t)[0] if t[:2] == "<<" else ""
    runs = t[0] == '"' and RUNS.search(t.rpartition("commit")[0])
    if runs or head and (SHELL.search(before) or SHELL.search(before + head)):
        return t.replace("`", "_")
    return head + "_" * (len(t) - len(head))
```

- The hidden text is `MASK.sub(hide, command)`. With no backslash line break it has the length of the command, so a place in it is the same place in the command. A backslash line break is taken out, and a call with one is refused in step 3, before a place is used. Text in double quotes stays visible when it has `$(` in front of the word `commit`. So does the text of a heredoc that a shell reads, and the line that opens any heredoc. Backticks in text that stays visible are blanked, so Markdown backticks in a PR body are no command. A heredoc that no shell reads is always hidden.
- The words of one commit: `shlex.split` of the real command, from the end of the `COMMIT` match to the next `END` match in the hidden text.

## Texts

`FORM_DENY`, one line:

> Commit form denied: a commit with a heredoc, <<, a backtick, $(, a backslash line break or an open quote cannot be checked. Run it again as git commit -m 'subject' -m 'body': single quotes, and no <<, backticks, $( or backslash line breaks anywhere in the command, not even in the message. Write an apostrophe as '\''.

`COMMIT_DENY` in `tests/test_approve_hook.py` and in `tests/test_git_guard.py` is the same text. The start `Commit form denied:` stays, because `agents/st-git.md` and `skills/st/commit.md` look for it.

Worker, `<have>` is `no branch` with a detached HEAD, and the last sentence is there only when the call can go away:

> This worker commits only on its own branch <want>. In <cwd>, <have> is checked out. This command can go to another folder or branch.

`AGENT_DENY` and `NO_AI` keep their text. `message_deny()` keeps its text and returns only that text. `message_problem()` keeps its code, but ` ; ` in a message is no line break any more.

`staged_summary(cwd)` keeps its code and names the folder that it reads, which is that of the session also for `git -C <other> commit`:

> Staged files in <cwd>:

> Nothing is staged in <cwd> yet. Files that this command adds are not listed.

## Cases of `tests/test_git_guard.py`

A test sets each `CLAUDE_PLUGIN_OPTION_` variable and `CLAUDE_PROJECT_DIR` itself, and uses an empty git config (`git_env()` of the old file).

| ID | Case | Result |
|---|---|---|
| GH1 | `commit` is `auto`, good message | silent |
| GH2 | `ask` | ask, with `Staged files in <cwd>:` and the files by folder. Nothing staged, or `git -C <repo with staged files> commit` from another folder: the line `Nothing is staged in <cwd> yet. ...`. A `core.fsmonitor` of the repo config does not run |
| GH3 | `deny` | deny |
| GH4 | no value, or `maybe`, in the guard file and in the option | ask |
| GH5 | guard file beats the option, also from a subfolder. A bad value in the file: the option counts. A check that raises an error (a guard file nested 200,000 deep): `The git guard failed (...)` | as set; ask |
| GH6 | `cwd` is another repo with `commit: deny`, `CLAUDE_PROJECT_DIR` has `auto` (D35), and the other way round. No `CLAUDE_PROJECT_DIR`: `cwd` counts | setting of the project |
| GH7 | guard file and options hold all old settings as `deny`, `commit` is `auto`: `git reset --hard`, `git push`, a commit (FR-019) | silent |
| GH8 | each row of the old list `FORM_DENIED` but the `cat > a.md <<'EOF'` row, in all three modes (FR-015) | deny, `FORM_DENY` |
| GH9 | `git commit -m 'open` and `git commit -m "it's` | deny, `FORM_DENY` |
| GH10 | the old lists `MESSAGE_DENIED` (deny in all three modes) and `MESSAGE_ALLOWED`, with `commit-standard`, and a subject `fix: a ; ` with 90 letters behind it (too long) | as listed |
| GH11 | no `commit-standard`: only the AI lines are refused. `cwd` in another repo: the marker of the project counts | as listed |
| GH12 | two commits in one call, the second message has `Co-Authored-By:`. A message `-m ';'` before it | deny |
| GH13 | `stratum:st-build` and `stratum:st-review` commit, also in another repo and with `git add` in front (FR-016) | deny, `AGENT_DENY` |
| GH14 | `stratum:st-git`, `general-purpose`, no agent | as the setting says |
| GH15 | worker guard file `{"commit":"auto","branch":"x"}`: on `x`; on `y`; detached HEAD; on `y` with an AI line; project on `x` and `cwd` in another worktree on `y`; on `x` with `git -C <other> commit`, `cd <other> && git commit`, `(cd <other>; git commit)` or `git switch y && git commit`; on `x` with `cd <cwd>`, `git -C <cwd>`, a message that names `cd` and `-C`, or `git add src/checkout/page.ts checkout.ts lib/cd/a.py` (S31); no worker file, `auto`, `git -C <other> commit` (D35) | silent; ask; ask; deny; ask; ask; silent; silent |
| GH16 | `git commit --amend --no-edit` in all three modes (FR-018) | same as GH1 to GH3 |
| GH17 | the commit grant: the old rows GG1, GG2, GG4, GG5, GG6, GG7 and GG8, and an amend with a grant (runs). Of the old row GG3: `git -C sub commit`, `cd ../main && git commit`, `git switch main && git commit` and `git symbolic-ref HEAD refs/heads/main && git commit` ask, `cd <cwd> && git commit` and the same `git add` of paths run (S31) | as today |
| GH18 | no commit in it (FR-006): the six repro cases of issue #187 (1, 2, 3, 4a, 4b, 4c), each command of the tables of FR-001 and FR-002 with no commit in it, `git reset --hard`, `git rebase main`, a heredoc that names `git push --force`, `cat > a.md` with `<<'EOF'`, `<<EOF` and `<<'END-MD'` and a line `git commit -m x`, `echo 'git commit -m x'`, `# git commit`, `echo 'open`, `git stash push -m 'git commit'`, `x="$(git log --grep commit)"`, a PR body in `"$(cat <<'EOF' ...)"` with `git commit` in Markdown backticks, also at the start of a line, and `cat > a.md <<EOF` with `$(date)` in front of a line `git commit -m x` | silent |
| GH19 | `git log --grep commit`, `git show commit`, `git commit-tree x`, `git help commit` | silent |
| GH20 | a commit is found: on line 3, after `&&`, in `( )`, `if ! git commit`, in `do`, after `FOO=1` and `timeout 5`, with `git -C 'a b'`, `git -c a=b`, `git --git-dir x` and `/usr/bin/git` in front, after a backslash line break, in `bash <<'E'`, in `"$(...)"`, in `cat > m <<'EOF' && git commit -F m`, also with a backslash line break behind `&&`, `cat <<'EOF' \| git commit -F -`, `cat <<'EOF' \| bash` with a commit in the text, `case x in a) git commit -m x;; esac`, with a quoted `"$(...)"` that has a space in it behind `git -C`, `git -c a=` or `A=` in front, and after a heredoc whose text has its tag behind spaces. In backticks, alone and behind `x=`, and with a backslash line break inside `git` or inside `commit`. `--git-dir` 40 times in a row: an answer in 5 seconds | asks or refuses |
| GH21 | the message names `git push origin main` or `git reset --hard`, mode `auto` | silent |
| GH22 | `UNCHECKED` and `unjudgeable()` of `hooks/st-approve.py` give the same answer for `FORM_DENIED`, `MESSAGE_ALLOWED` and the rows of GH18 | equal |
| GH23 | the hook file has fewer than 300 lines | true |

`tests/test_approve_hook.py` changes in `test_table_commit_forms_through_both_hooks`: the guard is silent for row `H2` (a heredoc writes a file, no commit) and for row `N4` (`git push`). The approve channel keeps its result for both.

## `hooks/st-phase.py` (S21)

The commit setting comes from `root(os.environ.get("CLAUDE_PROJECT_DIR") or d)` in place of `d`. Case PH1 in `tests/test_phase_hook.py`: `CLAUDE_PROJECT_DIR` has `commit: ask`, `cwd` is a linked worktree with no guard file, the option is `auto`: no `commit mode is auto`.
