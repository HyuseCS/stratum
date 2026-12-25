# Contract C2: push mode, guard file, git remote

Files: `hooks/st-git-guard.py`, `hooks/st-approve.py`, `.claude-plugin/plugin.json`. Tests: `tests/test_git_guard.py` (new class `UserPushTest`, method names `test_ng<n>_...`), `tests/test_approve_hook.py` (`test_gf<n>_...`). "Today" means `main` before this feature.

## C2.1 The mode

The first line that fits decides:

1. The guard file of the session's folder, or else of the root of its checkout, is there. It cannot be read, is broken JSON or is no object: `ask`. It has the key `push`: only the text `auto` is auto, each other value is `ask`. It has no such key: go to 3.
2. No guard file there, and the folder is a linked worktree: the same rule for `<main checkout>/.stratum/git-guard.json`. No file there: go to 3.
3. `CLAUDE_PLUGIN_OPTION_PUSH`: only `auto` is auto. All else is `ask`.

So a key that is present never falls through to the option. The helper `mode()` does fall through on a wrong value, and `guard_file()` reads a broken file as an empty one: use neither of them for `push`.

`plugin.json` `userConfig` gets the key `push`: title `git push`, options `auto` and `ask`, default `ask`, description `Own feature branch only. auto runs with no guard question, ask asks. Each other push asks.`

## C2.2 The own-branch push of a normal session

The guard answers nothing when all of these are true. Each has a row that is the allowed push with only this one thing changed. A row must go red when only its condition is taken out of the code (rule for the review of the task: take each one out and see its row fail).

| Row | Condition | The row's change | Answer |
|-----|-----------|------------------|--------|
| NG1 | all true | none: `git push origin <b>`, `git push -u origin <b>` and `git push origin <sha>:refs/heads/<b>` (D90) | nothing |
| NG59 | the form with a commit (D90): a full hash of a commit that is in the branch `<b>` | a short hash; a hash that is no commit here; a commit of another branch that is not in `<b>`; a ref that has the hash in its name, because git then sends that ref and not the commit; a broken ref file with the hash as its name (empty, zeros, garbage), because git then deletes the branch on origin; the refs cannot be read, or git warns while it lists them; `<sha>:<b>`; `<sha>:refs/heads/<other branch>`; `<sha>:refs/tags/<b>`; `HEAD:refs/heads/<b>`; `+<sha>:refs/heads/<b>` (the `force_push` mode); `-u` in front | ask |
| NG2 | the push is the whole command | a command before it; one after it; a pipe; a redirect; `git -C . push`; `VAR=x` in front | ask |
| NG3 | one of the two exact forms | `git push`; `git push origin`; `git push origin HEAD`; `<b>:<b>`; two branches; `--tags`; `--set-upstream`; `-u` at the end; another remote; a URL | ask |
| NG4 | the branch is the checked-out one | another local branch; a detached HEAD; `HEAD` at `base<U+00A0>` and a push of `base` | ask |
| NG46 | the branch exists, and its name does not read as a full ref (D63) | a new branch with no commit: `heads/main`, `refs/heads/main`, and `v1` beside a tag `v1`; a real branch `heads/x`, `tags/x`, `remotes/x` and `refs/x` | ask |
| NG5 | it is not `main` | on `main`, with `origin/HEAD` at `develop` | ask |
| NG6 | it is not `master` | on `master`, with `origin/HEAD` at `develop` | ask |
| NG7 | it is not the branch of `origin/HEAD` | on `develop`, with `origin/HEAD` at `develop` | ask |
| NG8 | `origin/HEAD` is set | the ref is deleted | ask |
| NG9 | the call is not from a subagent | `agent_id` in the hook input | ask |
| NG10a, NG10b, NG10c, NG10d, NG10e, NG10f, NG10g | each git config check of the worker rule | `remote.origin.push`; `remote.origin.receivepack`; `core.sshCommand`; `branch.<b>.merge` to another branch; `push.followTags`; `push.recurseSubmodules`; `submodule.recurse` | ask |
| NG11 | the mode is `auto` | `ask`; `deny`; `AUTO`; `true` (JSON); no key and no option | ask |
| NG12 | the push is not elsewhere | a guard file whose `branch` is another branch | ask |
| NG41 | it is the project's own repo (D51) | plugin option `auto`, and the session's folder is a clone inside the project, or a folder made with `git init`, each with its own `origin`; `CLAUDE_PROJECT_DIR` is not set | ask |
| NG13 | it is not a worker session | a `.stratum/worker` file; a `.stratum/approve` folder; a `worker-t1` branch; `hooks/st-approve.py` cannot be loaded | ask |

The mode is read first: with push `ask` the guard runs at most one more `git` for a push of this form than before 040 (NG54, a fake `git` that counts its calls; D77).

More inputs for rows that exist, because a reviewer found that no case covers them (code-8): NG11 the option as `AUTO` and `deny`; NG18 a checkout with a separate git dir `<a>/repo.git`, no guard file and no option, where folder `<a>` has a guard file with `auto`; NG44 the guard file `ask` in the folder of the session below a root with `auto`; NG32 a guard file that is a symlink to nothing; NG27 the mode `auto` only in the target folder of `-C`, only in the folder of the session and only in `CLAUDE_PROJECT_DIR`; NG24 a worker with push `auto` keeps its silent `git symbolic-ref HEAD refs/heads/x`; NG43 `true\|>f`, `true;&>f` and `true&(>f` in front of a push, `true &>f` in front of a push as nothing (the push is an argument of `true`), `env X=1 -i` in front of a push, and `env -- git push --delete origin x`; NG38 `{a[0]}>/dev/null`; NG10e `push.followTags` with no value.

The answer `ask` keeps its text of today, `git push sends commits to the remote.` No row ever gives `allow` (NG14, over all rows).

| Row | Where the mode comes from | Answer |
|-----|---------------------------|--------|
| NG15 | plugin option `auto`, no guard file | nothing |
| NG16 | guard file `ask`, plugin option `auto` | ask |
| NG17 | linked worktree with no guard file, main checkout `auto` | nothing |
| NG18 | linked worktree with no guard file, main checkout `ask`, plugin option `auto` | ask |
| NG19 | linked worktree with a guard file with no `push` key, main checkout `auto`, no option | ask |
| NG20 | linked worktree with no guard file, main checkout with `commit: auto`: a commit still asks | ask |
| NG30 | own guard file with `push` as `false`, `null`, `1`, `""`, `"AUTO"` or `"deny"`, plugin option `auto` | ask |
| NG31 | linked worktree with no guard file, the main checkout's file with the values of NG30, plugin option `auto` | ask |
| NG32 | own guard file that is broken JSON, a list, or not readable, plugin option `auto` | ask |
| NG33 | linked worktree with no guard file, the main checkout's file as in NG32, plugin option `auto` | ask |
| NG37 | own guard file with no `push` key, plugin option `auto` | nothing |
| NG44 | the session is in a folder below the root with an empty `.stratum` folder of its own, the root's guard file has `ask`, plugin option `auto` | ask |
| NG45 | push `auto`, the allowed push with quotes around the branch, with a line break at its end, or with `agent_id` as `null` or empty | ask |

| Row | Kept rules (green before and after) | Answer |
|-----|------------------------------------|--------|
| NG21 | with push `auto`: `--force`, `-f`, `--force-with-lease`, `+<b>` | the `force_push` mode |
| NG22 | with push `auto`: `--delete`, `:<b>`, `--mirror`, `--prune` | deny |
| NG23 | each push form of `test_kept_pushes_keep_today_decision`, in a normal session with push `ask` | as today |

**A redirect in front of `git` (D41, D64, D81).** The guard takes each redirect that it can read in full out of the command, wherever it stands, and then judges the command as today. Each other redirect stays in the command as words. It asks with `The git guard could not read a git command on this line.` when such a redirect stands where a command word must be, and the command has a git word. The push is then not the whole command, so the rule of C2.2 does not hold. It is true for normal and worker sessions.

| Row | Case | Answer |
|-----|------|--------|
| NG38 | each of `2>/dev/null`, `>/dev/null`, `> out.txt`, `>> out.txt`, `&>/dev/null`, `2>&1`, `< in.txt`, `2>/dev/null >out.txt`, `X=1 2>/dev/null`, `2>$S/err`, `2>${S}/err` and `2>"$S/a b"` in front of: `git push --force origin main`, `git push origin --delete x`, `git reset --hard`, `git commit --no-verify -m 'x'`, `git push origin main` | the answer of the command with no redirect |
| NG39 | push `auto`: `2>/dev/null git push origin <b>`, `2>/dev/null git remote set-url origin x`, `2>/dev/null git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/x`. A worker with its full push grant: `2>/dev/null git push origin <b>` | ask |
| NG42 | a redirect between `git` and its command word: `git 2>/dev/null push origin main`, `git 2>/dev/null push --force origin main` | the answer of the command with no redirect |
| NG43 | a redirect glued to a separator: `true;>f git push origin main`, `(>f git push origin main)`; behind a wrapper: `env 2>f -i git push origin main` | ask |
| NG40 | `2>/dev/null git status`, `2>/dev/null ls`, `> out.txt echo git push` | nothing, as today |
| NG47 | a redirect between an option and its value (D64): `git -C 2>f . push --force origin main`, `git -c 2>f a.b=c push --force origin main`, `git --git-dir 2>f x push --force origin main`, `env -u 2>f X git push --force origin main`, `nice -n 2>f 1 git push --force origin main`; a target that looks like an option: `git push >-o --delete origin main`, `git push >-- --mirror origin main` | the answer of the command with no redirect |
| NG52 | a redirect that the guard cannot read, where a command word must be (D81): each of ``>`echo f` ``, `>${F:-f }`, `>$[1 + 1]`, `>$(echo f)`, `> >(cat)`, `>! f`, `>$(echo f)x`, `2>/tmp/push-$(date +%s).log`, `>${LOG:-$(echo f)}`, `10>f`, `{fd}>f`, `2&>f` and `<<- x` in front of `git push --force origin main` and between `git` and `push`. With push `auto` also in front of `git remote set-url origin x`. Also `env > >(cat) -u X git push --force origin main` and `nice > >(cat) -n 1 git push --force origin main` | ask |
| NG53 | the same targets behind the command word: `git log > $(mktemp)`, ``git diff >`echo f` ``, `git log >! f`, `git diff > "$OUT/x"` | nothing |
| NG55 | no word of a command gets lost (D81), `<CR>` is one carriage return: `git config <<- get core.hooksPath x` with a second line `get`, `git config core.hooksPath 10>/dev/null`, `git config core.hooksPath {a[1]}>/dev/null`, `git config core.hooksPath <1-9>`, `git config ><CR> core.hooksPath x`, `git config set (N) core.hooksPath x`, `git config unset (N) core.hooksPath`, `git add <-> .`, `git commit -m 'feat: x' <-> --no-verify`, `git push -o <-> --delete origin main` | deny |
| NG56 | the same: `git reset ><CR> --hard`, `git clean <-> -f`, and `cd <<- . /tmp && git merge x` with a second line `.`. With push `auto`: `git remote <<- show set-url origin x` with a second line `show`, `git remote -v ><CR> update`, `git symbolic-ref refs/remotes/origin/HEAD 10>/dev/null`, `git symbolic-ref ><CR> -d refs/remotes/origin/HEAD` | ask |
| NG58 | an operation of `git worktree` behind a redirect that the guard cannot read (D82): `git worktree 2>${LOG:-/dev/null} remove x`, `git worktree 10>f prune`; and `git worktree list 2>${LOG:-/dev/null}` | the answer of `git worktree remove x`, that of `git worktree prune`, and nothing |
| NG57 | harmless redirects: `exec 2>${LOG}/err.txt; git status`, `for f in a b; do > ${S}/$f; git show HEAD:$f >> ${S}/$f; done`, `2>${S}/err git status`, `while read f; do echo $f; done < <(git ls-files)`, `diff <(git show a:x) <(git show b:x)`, `git status>f`, `git log -2>f`, `git config --get a.b > ${S}/x` | nothing |
| NG48 | a quoted word that looks like a separator (D64): `git -C ';>' push --force origin main`, `git push -o ';>' --delete origin main`, `git commit -m 'feat: x' -m '\|>' --no-verify`, `git config core.hooksPath ';>'`, `echo '\|>' f git push origin main` | as before 040: ask, deny, deny, deny, nothing |
| NG49 | `: '<40 times &>'; git push --force origin main`, and the same with 100,000 times `&` , with 85,000 line breaks, and with 10,000 times each of ``;&\|()<>$`!``: the answer comes in less than 5 s | the `force_push` mode |

## C2.3 Workers: only the commit form is new (FR-037, D91)

All methods of `WorkerPushTest` keep their cases and stay green. `own_push` takes `git push origin <sha>:refs/heads/<b>` where it takes the branch form. The checks of the commit are one helper that `user_push` uses too. New rows:

| Row | Case | Answer |
|-----|------|--------|
| NG24 | worker with no `push` key, main checkout's guard file `auto` | ask |
| NG25 | worker with no `push` key, plugin option `auto`, main checkout `auto`, autonomous mode on | ask |
| NG26 | worker with no guard file, main checkout `auto` | ask |
| NG60 | worker with its full push grant and the commit form (D91) | nothing |
| NG60 | the same with only one thing changed, for each condition of the worker rule (the cases of `WorkerPushTest` with the commit form), and for each check of the commit (the cases of NG59). A row must go red when only its condition is taken out of the code | ask, `force_push` for `+<sha>:...` |
| NG60 | worker, and git does not answer for the commit: the checks of the commit run one time and not again for `user_push`, so the guard asks inside its time limit | ask |
| NG60 | worker without `--push` and the commit form | ask |

## C2.4 git remote and git symbolic-ref

While the mode of C2.1 is `auto` in a normal session (the mode of the folder of the session, of the command or of `CLAUDE_PROJECT_DIR`):

- Each `git remote` form asks but the four read forms: no word, `-v`, `show` and `get-url`. The test reads the first word that is no `-v` or `--verbose`: it must be `show` or `get-url`, or be missing. It is no list of write forms. A redirect that the guard can read in full is taken out before the test. A worker keeps its answer of before by a match on the command text (`REMOTE_CUT`, D53, D82). Each other redirect stays in as words, so the command asks when it stands in front of `show` or `get-url`, or behind `-v` or no word (D81). Text: `A git remote change asks while push is auto.`
- Each `git symbolic-ref` that can write or delete asks: all but a read of exactly one name that fits `HEAD` or `refs/[\w./-]*\w` as a whole, with no delete option (D77). The test of today for the branch of a later command in the same line (`moves`, which sets `left`) stays, in each session. Text: `A git symbolic-ref change asks while push is auto.` It could move `origin/HEAD` and so take away the stop of NG7.

The conditions and the text for a worker session stay.

| Row | Case | Answer |
|-----|------|--------|
| NG27 | `git remote set-url` with mode `auto` from the guard file, from the main checkout, from the plugin option: one row each | ask, the new text |
| NG34 | mode `auto`, from each of the three places: `git remote` with `add`, `rename`, `remove`, `rm`, `set-head`, `set-branches`, `prune`, `update`, and `-v update`. The same with a redirect that hides a word: `>$(mktemp) set-url origin x`, `{set-url,origin,x}>/dev/null` | ask, the new text |
| NG35 | mode `auto`, from each of the three places: `git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/x`, the same with `-m x` in front, `-d refs/remotes/origin/HEAD`, `--delete refs/remotes/origin/HEAD`, `R="refs/remotes/origin/HEAD refs/remotes/origin/x"; git symbolic-ref $R`, `git symbolic-ref refs/remotes/origin/{HEAD,x}`, `git symbolic-ref refs/remotes/origin/HEAD >$(mktemp) refs/remotes/origin/x`, and `refs/remotes/origin/HEAD <r> refs/remotes/origin/x` with `2>&-`, `>-m`, `>--` and `{fd}>-m` for `<r>`; `refs/remotes/origin/(HEAD\|x)`, `refs/remotes/origin/*`, `refs/remotes/origin/?` and `refs/remotes/origin/[Hx]` | ask, the new text |
| NG36 | mode `auto`: `git symbolic-ref HEAD`, `--short HEAD`, `-q refs/remotes/origin/HEAD`. Mode `ask`: the first form of NG35 | nothing, as today |
| NG28 | mode `ask`: `git remote set-url` | as today |
| NG50 | `git config` that writes (D65): `--commen get remote.origin.pushurl x`, `--fil get remote.origin.url x`, `--global include.path -x`, `--unset-a remote.origin.push`, `--remove-s push`, `--ed`, `--comm list a.b x` | deny, the text of today |
| NG51 | `git config` that reads: `a.b`, `--get a.b`, `--get-all a.b`, `--get-regexp x`, `--list`, `-l`, `get a.b`, `list`, `--global --get a.b`, `--type bool a.b`, `-z --list`, `--show-origin --get a.b`, `--default x --get a.b` | nothing, as today. Also with `2>/dev/null` behind it, where the guard of today counts the redirect as a value and denies |
| NG29 | mode `auto`: the four read forms, and `git remote -v 2>/dev/null` and `git remote 2>/dev/null` (D53) | nothing |

## C2.5 A write to a guard file in a normal session (FR-036)

`hooks/st-approve.py`, PreToolUse. The two tests of `lock2()` for `git-guard.json` (the Bash words with `guard_read()`, and the edit tools with the path) become one function. `lock2()` calls it, so a worker session keeps its deny, also for the git forms below. A normal session that matches gets `permissionDecision` `ask` with the text below. In `main()` this ask comes last: after the grant lock, the worker rule and the rule for `st-monitor`, so each deny of today wins (GF7, GF10, GF12).

In a normal session a Bash command that names the file asks nothing when each of its commands is one of these (D39):

- a read of `guard_read()` as today (`cat`, `head`, `jq` and the others)
- `git add`, `git commit`, `git diff`, `git log`, `git show` or `git status`, with nothing in front of `git` and nothing between `git` and that word, and with no word that starts with `--ou` (`--output`, also cut short) anywhere behind the first `git` form. With `git diff`, `git log` or `git show` in it, the command also has no `$`, `{`, `*`, `?`, `[` and no backtick, because the shell can build `--output` from them (D42)

For a normal session two more rules hold. A `{`, a `[` or a `(` outside all quotes asks, also behind a read. Inside double quotes it asks when a `$` stands before it in the same word (D46, D60). A pattern with `*`, `?` or `[` right after `.stratum/` that fits `git-guard.json`, as it is written or in small letters, counts as the name of the file, so the command asks when it is no read and no plain git form (D47). The known limits are in D48.

The other rules of `guard_read()` stay: a command it cannot parse, and each redirect other than to `/dev/null`, asks. So this is `guard_read()` with a second set of first words, for a normal session only. A pipe of the two kinds, as in `git diff <file> | head`, asks nothing. A try on a copy of the hook gave the right answer for 11 silent and 26 asking commands.

`This can change the git guard settings (.stratum/git-guard.json). Only you set them: allow it only if you asked for this change.`

| Row | Case | Answer |
|-----|------|--------|
| GF1 | `Write`, `Edit`, `MultiEdit` and `NotebookEdit` on the file, by a relative path, an absolute path, a path in capitals, a symlink, and `Write` to `x\ud800/../<file>` (a path that cannot be encoded) | ask |
| GF2 | Bash: `echo x > .stratum/git-guard.json`, `cp`, `mv`, `rm`, `sed -i`, `tee`, `jq ... > tmp && mv tmp ...`, `python3 -c` | ask |
| GF3 | Bash: `cat`, `jq . `, `ls`, `grep` of the file, `grep -- --output <file>`, `cat "$HOME/<file>"`, `ls .stratum/git-*`, `Read`, `Grep`, `Glob` | nothing |
| GF4 | `Write` to another file of `.stratum/` | nothing |
| GF5 | worker session: the write | deny, the text of today |
| GF6 | subagent of a normal session (`agent_id`) | ask |
| GF7 | the grant lock still wins: a write to `.stratum/st-grant.json`, and `rm .stratum/*` | deny |
| GF8 | normal session: `git add <file>`, `git commit -m '...git-guard.json...'` with one and with two `-m`, `git add a.md && git commit -m ...`, `git diff <file>`, `git diff -- <file> \| head -5`, `git log -- <file>`, `git show HEAD:<file>`, `git status <file>`, `git commit -m "docs: git-guard.json saves $1"`, `git commit -m 'docs: ${x} in git-guard.json'`, `git commit -m "fix(040): a [b] {c} in git-guard.json"` | nothing |
| GF9 | normal session: `git diff --output=<file>`, `git diff --outp=<file>`, `git log --output <file>`, `git show HEAD:x > <file>`, `git -C . diff <file>`, `X=1 git diff <file>`, `git checkout -- <file>`, `git restore <file>`, `git rm <file>`, `git add a && echo x > <file>`, `git diff <file> \| tee <file>`, `git diff {--output=<file>,HEAD}`, `git diff --{output=<file>,stat}`, `git show ${x:---output=<file>}`, `git log -1 $EMPTY--output=<file>`, `git diff --o[u]tput=<file>`, `git diff --o?tput=<file>`, `git diff --o*=<file>`, `>/dev/null git diff <file>`, `git commit -m "${x@P}" <file>`, `git commit -m "don't ${x@P} can't" <file>`, `git commit -m $['${x@P}'] <file>`, `git add "${x}" <file>`, `git status "${x}" <file>`, `cat "${x@P}" <file>`, `rm .stratum/git-*`, `cp a.json .stratum/git-guard.jso?`, `echo x > .stratum/git-g[u]ard.json`, `cat <file> $path['${(e):-x}']`, `cat "$path['${(e):-x}']" <file>`, `(( ls = '${(e):-x}' ))` and `(( ls = "a[x]" ))` with the file name, `cat <file> {a["b[x]"]}>/dev/null`, `git show -S ';' cat --output=<file>`, `git diff --ou=<file>`, `git show --o?tput=<file>`, `cp a.json .stratum/[!A-Z]it-guard.json`, `git commit -m "a\" ' ${x@P} '" <file>`, a write to a file that `git-guard.json` links to under another name, by its link | ask |
| GF10 | worker session: each command of GF8 that names the file | deny, as today. A worker gets no new ask: `rm .stratum/git-*` and `cat "${x@P}" <file>` stay silent |
| GF11 | normal session, false questions that stay: `sed -n 1p <file>`, `rg push <file>`, `test -f <file>`, `cat <file> 2>&1`, `cd /tmp && cat <file>`, `git grep -n git-guard.json`, `grep -rn git-guard.json . \| sort`, `git commit -m '...git-guard.json...' && git push` | ask |
| GF13 | normal session: `git diff; ` 12,000 times and `rm <file>`: the answer comes in less than 5 s | ask |
| GF12 | normal session, agent type `stratum:st-monitor`: `Write` to the file and `echo x > <file>` | deny, the text of today |

`test_orchestrator_guard_file_write_is_silent` pins the old rule. GF1 and GF2 replace it.
