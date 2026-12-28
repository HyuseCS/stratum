# Contract: the short list and its script

## `templates/git-rules.json`

An object with `deny`, `ask` and `old`: the 16 deny patterns, the 26 ask patterns and the patterns of the seven old settings. `research/rule-patterns.md` has their first form. Five things changed after it:

- Each push pattern with a long option has a space before the `--` (`git push* --delete*`), so a branch name such as `fix--delete-button` does not match.
- `git push* @` is `git push* @*`.
- `git push* HEAD -*` is `git push* HEAD *`, so `git push origin HEAD feature` asks too: it pushes the branch that is checked out (FR-002).
- `git commit* -n -*` is `git commit* -n *`, so `-n` before a file name is refused too.
- `git push*/tags/*` is two patterns, `git push* tags/*` and `git push*refs/tags/*`, so a branch name such as `page/tags/editor` does not match.

`git push* --follow-tags*` keeps the star at its end, so `git push --follow-tags -q` asks (D32). The cost: `git push --follow-tags origin feature` asks too.

The patterns stand bare: no `Bash(...)` around them, and no `git -* ` twin.

## `scripts/st-rules.py`

Python 3 standard library. The hook and `st-update.sh` run it with `python3 -I`. The only code that reads the rules file or writes these rules.

**The wanted rules** of a folder, each as `Bash(<pattern>)`:

1. Each `deny` and `ask` pattern. A pattern that starts with `git ` comes two times: as it is, and with `git -* ` in place of the first `git `. A pattern that starts with `git* ` comes one time. That is 81 rules: 29 deny and 52 ask.
2. `origin/HEAD` points to a branch that is not `main` or `master`: the two `main` patterns with that name, and their twins, as ask (S6).
3. Two ask patterns, `git push* <remote>` and `git push* <remote> -*`, each with its twin, for each remote that is not `origin` (S13).

A wanted ask rule is there when it stands in `ask` or in `deny`. A wanted deny rule is there only in `deny`.

**Main checkout**: the first line of `git worktree list --porcelain` when that folder holds a `.git`, else (submodule, bare repo) the top of the checkout. No git repo: the folder itself.

**Settings that count for a folder** (research, F5): `<folder>/.claude/settings.json`, `<main checkout>/.claude/settings.local.json` and `<config folder>/settings.json`. The config folder is `$CLAUDE_CONFIG_DIR`, else `~/.claude`. A file that is missing or cannot be read gives no rules.

**Stricter old values**: in `<main checkout>/.stratum/git-guard.json`, `ask` or `deny` for the six keys other than `force_push`, and `deny` for `force_push`. The script only reads this file (S19).

| Command | Prints | Exit |
|---|---|---|
| `show <folder>` | one line for each missing rule, `deny<TAB><rule>` or `ask<TAB><rule>`, then one for each stricter value, `old<TAB><key>=<value>` | 0 |
| `check <folder>` | the session start line, or nothing | 0 |
| `add <folder> project\|local [keep]` | `changed <file>` or `same <file>`, with `.claude/settings.json` or `.claude/settings.local.json` as the file | 0, or 3 with `skip: <reason>` on stderr |
| anything else | the usage line on stderr | 2 |

Each command ends with exit 1 and writes nothing when git is missing or times out, when `git remote`, `git worktree list` or `git symbolic-ref` fails in a git repo, or when `.stratum/git-guard.json` cannot be read or is not a JSON object. An `origin/HEAD` that is not set is no failure.

- `add ... project` writes `<folder>/.claude/settings.json`. `add ... local` writes `.claude/settings.local.json` of the main checkout, with the wanted rules of `<folder>`: a remote or a default branch that only one worktree knows needs an `add` for that worktree.
- `add` puts each wanted rule that is not in that file at the end of its list. Each other key, entry and their order stay. A second run prints `same` and does not write.
- `keep` adds the rules of the stricter old values, with their own `ask` or `deny`.
- `add` refuses with exit 3 and writes nothing: a file that is not a JSON object, `permissions` that is not an object, `deny` or `ask` that is not a list, a settings file or a `.claude` folder that is a link, and the user settings file `<config folder>/settings.json` (FR-012). The reason names the file. For the last two it is `<file> is a link or the user settings file: Stratum writes no rules there, add them by hand`. A link in a linked worktree to the local file of the main checkout does not count: `add ... local` writes the file of the main checkout.
- A write goes to a temp file in the same folder, takes the mode of the old file (new file: 644) and is moved into place, as `fix` of `scripts/st-update.sh` does. JSON has an indent of 2 and ends in a line break.

## The session start line

No git repo, or nothing to say: no output. Else one line, made of these parts:

> Stratum git rules: <n> rules that stop a push to main, a force push or git add -A are missing here. .stratum/git-guard.json has stricter old settings with no effect now: <key>, <key>. Tell the user this in your next reply, and that <command> solves it.

- The first sentence after the colon only when rules are missing, the second only when stricter values stand in the guard file.
- `<command>` is `/stratum:st-update` when the first folder of `git worktree list` has a `.stratum/` folder, else `/stratum:st-init`. In a submodule and in a worktree of a bare repo it is `/stratum:st-init`, because `/stratum:st-update` refuses such a checkout.
- The folder is below the top of its checkout, the project file at the top is complete, and there are no stricter old values, which `add` does not solve: `<command>` is `python3 '<this script>' add '<folder>' local`, because a project file does not reach a session that starts in a subfolder (research, F5) and `/stratum:st-update` finds nothing to do.

`hooks/st-session-start.sh` runs `check` before it prints anything else, with and without `.stratum/`, under `timeout 5` where `timeout` exists. The line of `[$label]` comes next, before the handoff. Claude gets only the first 2,000 characters of an output over 10,000, and a handoff can be that long. When the script fails, the hook prints `Stratum git rules: the check failed. Tell the user this in your next reply.` The hook still exits 0.

## Rows of `st-update.sh audit`

The Python part of `scripts/st-update.sh` calls `show` of the script in its own folder. `items` does not call it, because `tests/test_update_items.sh` runs `st-update.sh` alone.

| Folder | Kind | Name | State | Detail |
|---|---|---|---|---|
| each checkout | `git-rules` | `permissions` | `current` with nothing missing, else `new`; `invalid` when `show` exits with an error | `<n> rules missing`, or `st-rules.py show failed: ` and the last line of its stderr for `invalid`. When the project file cannot take rules, in each state, `invalid` too: `, only local: <reason>` |
| main checkout, only with stricter values | `git-old` | `.stratum/git-guard.json` | `outdated` | the `<key>=<value>` pairs, with `, ` between them |

The reasons for `only local`, the first one that holds: git ignores the project settings file, the file or its `.claude` folder is a link, detached HEAD, the file has uncommitted changes (an untracked file too, also with `status.showUntrackedFiles=no` in the git config), or it is not a JSON object. `mark()` keeps the row and does not turn it into `skip`, because the local file can still take the rules. `items` lists both kinds. `fix` knows neither.

## Cases of `tests/test_git_rules.py`

Each test sets `HOME` and `CLAUDE_CONFIG_DIR` to temp folders and uses real git repos.

| ID | Case |
|---|---|
| RS1 | The rules file: the three keys, the seven keys of `old`, no `Bash(` in a pattern |
| RS2 | `show` in an empty project prints 29 deny and 52 ask rules, `git push` with its twin `git -* push`, and no twin for `git* --no-verify*` |
| RS3 | `check`: the line with `81 rules` and `/stratum:st-update`. A linked worktree with `.stratum/` whose main checkout has none: `/stratum:st-init`. No git repo: nothing |
| RS4 | All rules in the project file, in the local file, in the user file, or split over the three: nothing. One taken out: `1 rules` |
| RS5 | An ask rule that stands in `deny` counts. A deny rule that stands in `ask` does not |
| RS6 | Linked worktree: the local file of the main checkout counts. The project file of the main checkout, not committed, does not |
| RS7 | `origin/HEAD` is `develop`: 85 rules, `git push*develop` is one. `origin/HEAD` is `main`, or not set: 81 |
| RS8 | Stricter values: `reset_hard: ask` and `force_push: deny` show. `force_push: ask`, `push: auto` and `clean: auto` do not. From a linked worktree the file of the main checkout counts |
| RS9 | Session in a subfolder with a complete project file at the top: the line names `add '<folder>' local`. After that command: nothing. With `reset_hard: ask` in the guard file: `/stratum:st-update` in its place |
| RS10 | `add project`: makes a missing file. A file with `env`, `allow` and one own deny rule keeps them, in order. File mode stays |
| RS11 | A second `add` prints `same`, and the bytes and the time of the file do not change |
| RS12 | `add local` from a linked worktree changes the file of the main checkout only |
| RS13 | `add project keep` with `reset_hard: ask`, `clean: deny`, `force_push: deny`: each rule in its list, the force rules in `deny`, the guard file not changed. With no `keep`: only the short list |
| RS14 | `{bad`, `[1]`, `permissions` as a text, `deny` as a text: exit 3, the file named, bytes the same |
| RS15 | `.claude/settings.json` links to the user settings file or to a file outside the checkout, and a repo at the top of the home folder where it is the user settings file: exit 3 with the reason, nothing written |
| RS16 | A remote `backup` gives `git push* backup` and `git push* backup -*`, each with its twin |
| RS17 | `.claude/settings.json` links to `config/claude.json` of the same checkout, `.claude/settings.local.json` links to `settings.json`, `.claude` is a link: exit 3 with the reason, no byte changed, the link stays |
| RS18 | The `.claude/settings.local.json` of a linked worktree links to the one of the main checkout: `add local` from the worktree writes the file of the main checkout, the link stays |
| RS19 | A remote that only a linked worktree has (`git config --worktree`): after `add <main> local` the worktree still misses its four rules, after `add <worktree> local` nothing is missing in both |
| RS20 | A submodule and a linked worktree of a bare repo, each with its own `.stratum/`: the line of `check` names `/stratum:st-init` |
| RS21 | `reset_hard: deny` and `clean: ask`, `add <main> project keep`, `add <main> local keep`, then the keys leave the guard file: the local file has the reset rules in `deny` and the clean rules in `ask`, and `check` prints nothing in the main checkout, in a subfolder and in a worktree whose branch has no project file |
| RS22 | A `git` that fails for `remote`, for `worktree list` or for `symbolic-ref`: `show`, `check` and `add local` exit with 1, name the call on stderr and write no file. No `git` in PATH: `show` exits with 1 |
| RS23 | `.stratum/git-guard.json` is `{"reset_hard": "deny",}` or `[1]`: `show`, `check` and `add local keep` exit with 1, name the file on stderr and write no file |
