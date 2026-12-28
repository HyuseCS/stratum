---
name: st-update
description: Audit the project's Stratum files in every checkout, then update the install, statusline and harness lines after one OK.
---

# /stratum:st-update [folder]

Plugin root is two levels up from this skill's base directory. `<script>` is
`<plugin root>/scripts/st-update.sh`. Put single quotes around every argument you pass to the
script and to git (folder, kind, name, paths, message).

1. **Audit.** Run `bash <script> audit <folder>`, with the argument as `<folder>`, else the project root.
   Exit 1: show the line and stop.
   Own questions, once per run, before the rules below, also when those rules stop the run: the `figcraft-app` and `design-move` rows never go to the gate of step 3.
   An `outdated` `figcraft-app` row: ask one question, "Update FigCraft <installed> to the supported <supported>?". Yes: give the command of the Install line of `<plugin root>/skills/st-design/design-tool.md` for this machine: the first of `pacman`, `apt-get` and `dnf` that `command -v` finds, with `<arch>` from `uname -m`. Never run it. None of the three found: give the release page of the Install line.
   A `design-move` row: run the Design migration section at the end. It asks at most one question and commits its own files.
   Then leave both rows out of the rules below and of every later step, the second audit of step 4 included.
   A `git-rules` row that is `new` and a `git-old` row count as rows that are not current.
   No row other than `current`, `gone` and `listed`: say every item is current and stop. No gate.
   Only `warn`, `invalid` or `skip` rows besides those: show those rows with their details, say st-update can change nothing here, and stop. No gate.
2. **Table.** Show one table. The header: the marketplace version and folder, and the config folder.
   The config folder is `$CLAUDE_CONFIG_DIR`, else `~/.claude`.
   Then, per folder, only the rows that are not `current`: folder, kind, name, state, detail.
   Then one line per folder with the count of its `current` items.
   A folder with `worker` in a detail is a worker worktree: say so on its rows and its count line.
3. **Gate.** First the git questions, one at a time. They only collect answers: step 6 writes. No answer: stop, nothing changed.
   A `git-old` row: show each old value of its detail and what it stopped (the patterns of that key under `old` in `<plugin root>/templates/git-rules.json`, in plain words). Say that these values have no effect now, and name each other key of the file that step 6 takes out. Ask: keep them as built-in rules (recommended), or take the short list?
   A `git-rules` row that is `new`, or the answer "keep": show the two lists as st-init step 3 does.
   Run `python3 <plugin root>/scripts/st-rules.py show '<folder>'` for each checkout with a `new` row, and show each rule that is not in the two lists too, with its folder: those for another remote or another default branch. A rule with `git -* ` is the same as the one with `git `. The project file gets each rule that it lacks, also one that only the local or user settings have now: so name each remote of `git remote` other than `origin`, and the default branch when it is not `main` or `master`.
   Then say:
   `Plugin options other than commit, and old settings in the guard file of a linked worktree, have no effect now. Reset, clean, discard, branch delete and worktree delete ask no more, except the ones you keep.`
   Name each folder with `only local` in its detail and the reason: the project file there gets nothing.
   Then ask one time where the rules go: the project file (recommended: the whole team, through git), only this machine (each worktree too, and sessions that start in a subfolder), or no. With "keep", say that the project file answer writes the local file of this machine too. When each folder has `only local`, recommend only this machine in its place.
   A `marketplace-branch` row: above the next question, warn
   `The marketplace folder <installLocation> is on branch <branch>, not main. The update installs that branch.`
   Then ask one question: OK to update all, or `skip <worktree>` or `skip <folder> <kind> <name>` (one or more each), or no.
   No: stop, nothing changed.
   Change nothing before the OK.
   A skipped worktree or item is left out of every step after the gate, and the report names it.
   An item is named by its folder, kind and name, as the table shows them.
   An `allow` item is named as `fix` names it: `skip <folder> allow <settings file>:<entry>`.
   A skip that names no row: say so and ask again.
4. **Plugin.** For each folder with an `install` row that is `outdated`, skipped worktrees and skipped `install` items left out,
   run `bash <script> plugin <folder>`. Exit 0 prints `ok <version> <installPath>`.
   Exit 1 prints the message and a `Run:` command on stderr. Keep both for the report and
   go on with the next folder.
   Then run the step 1 audit once more, with the same argument.
   Steps 5 to 7 take their rows from this second audit.
   Leave the skipped worktrees and items out of these rows.
5. **Ask.**
   For each `ask` row: show the old and the new `statusLine` command and ask. Yes: `fix ... --force`. No: leave it.
6. **Fix.** For every `outdated`, `new` and `discontinued` row, `statusline` rows included and
   `install`, `git-rules` and `git-old` rows left out (they have no fix), run
   `bash <script> fix <folder> <kind> <name>`. It prints `changed <file>` or `same <file>`.
   An `allow` row: pass `<detail>:<name>` as the name, the settings file in its detail, a colon, then the entry in its name.
   Exit 3 prints `skip: <reason>` on stderr. Keep the reason for the report.
   `fix statusline` exits 3 when the folder's install is not at the marketplace version.
   Never run `fix` on a `skip` row. Report each `skip` row with its detail.
   Git rules, by the answers of step 3. The answer "no" to where they go: run no `add`. With "keep", put `keep` at the end of each `add`.
   Project file: run `python3 <plugin root>/scripts/st-rules.py add '<folder>' project`. Without "keep": for each checkout that has a `new` row. With "keep": for each checkout, also one whose row is `current`. Not for a checkout with `only local` in its detail: that is a line in the report.
   Only this machine: run it as `add '<checkout>' local`. Without "keep": for each checkout that has a `new` row, also one with `only local`. With "keep": for each checkout. Each call writes the local file of the main checkout, so a remote or a default branch that only one worktree knows gets its rule too. The user skipped the main checkout or its `git-rules` row: run no `add ... local`, and say so in the report.
   "Keep" and the project file: do the line of "Only this machine" too. The old values held on each branch and in each subfolder of this machine, and a project file does not.
   `add` prints `changed <file>` or `same <file>`, or exits 3 with `skip: <reason>`, as `fix` does. Another exit: it wrote nothing, so name it in the report. Run the `add` calls one after another, never side by side: they write the same file.
   Then the old settings, when there is a `git-old` row: take `worktree_remove`, `worktree_prune`, `branch_delete`, `reset_hard`, `clean`, `discard`, `force_push` and `push` out of `.stratum/git-guard.json` of the main checkout with the Edit tool, and keep each other key. The approve hook asks the user. When `.stratum` or `git-guard.json` is a link: leave the old settings where they are and say so in the report.
   No link, with "short list": always. No link, with "keep": only when `add '<checkout>' local keep` ran for each checkout of the project, and each `add` printed `changed` or `same`. Else leave the file and say so in the report.
   A `file` row of `git-guard.json`, `powerline.json` or `advisor.json`:
   ask the question of st-init step 3, 7 or 11, one at a time, each with a `skip` answer. Of step 3 only the commit setting.
   Skip: leave the file missing. Else write it as that st-init step does.
   A `constitution.md` row: tell the user to run `/stratum:st-constitution`.
   A Bash call a hook or the classifier blocks: keep the exact command for the user.
   Built-in git instructions, once per run: list the folders left after the gate that have no `.stratum/git-instructions-kept` and where the setting is at no level (the tests of st-init step 12, run per folder). None: skip. Else ask the question of st-init step 12 once, naming those folders, with a `skip` answer. Write it as st-init step 12 does: the project or local file of each listed folder, the user file once, or for "not at all" the marker in each listed folder. Skip: write nothing. A folder whose `git-rules` row had `only local` in the audit of step 1 or of step 4, in any state and also when the user skipped it, gets no write to its project file here: name it in the report.
   <!-- ponytail: one-time step for checkouts set up before 019, remove it when every Stratum checkout on the PC and the laptop has run this update (check: no checkout prints a folder in this list) -->
7. **Commit.** `<paths>` are the files that `fix` printed in its `changed <file>` lines for this checkout,
   and `.stratum/advisor.json` when step 6 wrote it, and `.claude/settings.json` or `.stratum/git-instructions-kept` when the git instructions paragraph wrote it, and the file that `add <checkout> project` printed as changed, minus each file that `git check-ignore` ignores.
   A file that holds a change st-update did not make when you look right before the commit is not committed: name it in the report, and say that the user commits it.
   Never `.claude/settings.local.json`, never `.stratum/models.json`, never `.stratum/commit-mode`.
   Per checkout with such a file, one Bash call:
   `git -C <checkout> add -- <paths> && git -C <checkout> commit -m 'chore(stratum): update harness files to <version>' -m '<one line per item>' -- <paths>`
   The line of the git rules is `git rules: <n> added`, the kept rules counted too. Name no command there: a line that names a push to main can make the new rules ask.
   The commit ends with `-- <paths>`, so files the user staged before stay out of it.
   No `-A`, no `--amend`, no `--no-verify`, no push.
   A denied commit: quote the deny reason and give the exact command (D11).
   Name no personal script. Never work around it.
8. **Report.** Per folder: what changed, what was skipped and why, the commands the user must run.
   Name each worktree and item skipped at the gate.
   Last line: `Restart running Claude Code sessions in these folders to load Stratum <version>.`

Never: change a user data file (FR-013), write before the gate, stage a path it did not change, run `claude plugin update` in a folder without its own record, edit `installed_plugins.json`.
The design migration is an exception to "change a user data file" and to "write before the gate": it is the one write before the gate of step 3, behind its own yes. It only makes new saved designs and never changes `design/app.figcraft`.
The edit of `.stratum/git-guard.json` in step 6 is the second exception to "change a user data file".

## Design migration

For a `design-move` row. `<fc>` is `bash <plugin root>/scripts/st-figcraft.sh`. `<c>` is the row's checkout.
Run `bash <script> moves '<c>'` once. It reads `design/app.figcraft` and changes nothing. Exit 1: show its line and ask nothing.
Its `move` lines give each app's page ids. Its `stay` lines give each page that stays in `design/app.figcraft`, with the reason: no app, more than one app, folder name has a quote, folder name has a control character, folder is a link, has its own saved design. No question per page.
No `move` line: ask nothing. So a run after a migration asks nothing: each app that got pages now has its own saved design.
Show the `move` lines per app and the `stay` lines. Then ask once: move them, or no. No: change nothing.
A no writes nothing, so the next st-update run asks again.
Yes: first take `sha256sum '<c>/design/app.figcraft'` and keep it for the check below.
Then, per app of the `move` lines: `mkdir -p '<c>/apps/<app>/design/.read/migrate'`.
With the Write tool, write `trim.json` there: for each id on a line of the `moves` output that is not a `move` line of this app, a `page.select` with `{"id": <id>}` and then a `page.delete` with `{}`.
When `apps/<app>/design/` now holds a `*.figcraft` file, skip that app and list it as `has its own saved design`.
Run `<fc> cli run '<c>/apps/<app>/design/.read/migrate/trim.json' --in '<c>/design/app.figcraft' --out '<c>/apps/<app>/design/<app>.figcraft' --automation-read-root '<c>' --automation-write-root '<c>/apps/<app>/design'`.
Check that `<fc> cli info` of the new file lists exactly the moved pages, and that `sha256sum` of `design/app.figcraft` is the same as the sum taken before the first `cli run`.
After each app's check, also after a skip or a failed step or check, run `rm -rf '<c>/apps/<app>/design/.read/migrate'`, so no `trim.json` is left behind.
A failed step or check: report it, remove the app file this run wrote, and go on with the next app.
A detached HEAD in `<c>` (`git -C '<c>' symbolic-ref -q HEAD` fails): do not commit, and give the exact commit command.
Else commit the new app files in one Bash call: `git -C '<c>' add -- <files> && git -C '<c>' commit -m 'chore(stratum): move app screens out of design/app.figcraft' -m '<body>' -- <files>`.
`<body>` has one line per app, `<app>: <n> pages`, and never a page name.
A denied commit: quote the deny reason and give the exact command.
Report: the pages moved per app, the apps left out and why, and the pages that stay.
