# Contract: texts and their pins

A text in a code span is a pin: the file holds these words one time. The new rows go into the row table of `tests/test_pr_loop_rules.sh`, kind `pin` or `gone`, with the ID of this file. A pin of a skill or agent file has at most 5 words (`tests/test_pin_unique.sh`).

## Skills

| ID | File | What it says | Pins | Gone |
|---|---|---|---|---|
| GT1 | `skills/st/SKILL.md`, push line | Push only in three cases (D33): to open the PR after the Approve at the `/stratum:st-pr` gate, for the fixes of that open PR until its loop ends, and when the user asks | `Push only in three cases`, `fixes of that open PR` | `counts as that word` (it replaces LT63 and the two rows `#pr-flow st push word` of `tests/test_on_demand.sh`) |
| GT2 | `skills/st-init/SKILL.md` step 3 | Two parts. **Commit setting**: guard file missing: ask per repo (recommended) or global. Per repo: write `{"commit": "ask"}`. **Git rules**: run `st-rules.py show`. It fails: write no rules, and name it in the report. A line comes out: show the `deny` and `ask` lists of `templates/git-rules.json` in plain words, and each rule of the output that is not in them (another remote, another default branch). Name each remote other than `origin` and a default branch other than `main` and `master`, because the project file also gets a rule that only the local or user settings have now. Then ask where they go: the project file (whole team, through git), only this machine (all worktrees, and sessions that start in a subfolder), or no. `git check-ignore .claude/settings.json` prints the file: say that git does not take the project file, and recommend this machine. Then `add`. Exit 3: name the reason in the report. An `old` line: `/stratum:st-update` asks about it. In a submodule and in a worktree of a bare repo that command refuses to run: st-init asks the question on the old values itself, puts `keep` at the end of the `add` for "keep", runs `add ... local keep` too after a project file, says in a worktree of a bare repo that only this machine is only this worktree, and takes the old keys out of the guard file as st-update step 6 says, for "keep" only after `changed` or `same`. Before step 1, `git status` of the files that st-init can commit. Step 13: a file that `git check-ignore` prints is not committed. A file that the first status names, or that holds a change st-init did not make right before the commit, is not committed, and the report names it and says that the user commits it | `st-rules.py show`, `only this machine` | `all nine keys`, `also with no PR` |
| GT3 | `skills/st-status/SKILL.md` step 3 | The commit setting and where it comes from, as now. Then the number of missing rules and the stricter old values from `st-rules.py show` on the folder where the session started, or that the rules are complete, or that the check failed | `st-rules.py show` | `worktree_prune` (it replaces LT62) |
| GT4 | `skills/st-update/SKILL.md` | See below | `st-rules.py add`, `take the short list`, `"Keep" and the project file` | |
| GT5 | `skills/st-pr/SKILL.md` gate | The commit setting as `/stratum:st-status` step 3 reads it, with the prompts it still causes | `the prompts it still causes` (it replaces the row of LT39 with `they`) | `the push mode` |
| GT6 | `skills/st-pr/loop.md` step `push` | Word for word, because it names the checked commit | | `lets only this form` |
| GT7 | `skills/st-worker/SKILL.md` | The two sentences on `--push` go (PU8), and `A push in an adopted session still asks.` (AD1) | | `--push`, `adopted session still asks` |
| GT8 | `agents/st-build.md`, `st-close.md`, `st-design.md`, `st-fast.md`, `st-inspect.md`, `st-plan.md`, `st-quick.md`, `st-research.md`, `st-test.md` | The sentence on Bash text goes. The rule on the Write and Edit tools stays. In eight of them, not `st-research.md`: `Run git add or git commit.` becomes `Run git add, git commit or git push.` (S29). In `skills/st-build/SKILL.md`, the `general-purpose` line of the `[P]` brief gets `Its brief says: push nothing.` (S29) | | `stops on git words` |

`skills/st-close`, `st-build`, `st-fast`, `st-quick`, `st-full`, `st-constitution` and `st-git` say "push only when the user says push". That is the third case, so they stay. `agents/st-git.md`, `skills/st-autonomous/SKILL.md` and `agents/st-monitor.md` have nothing that gets wrong.

### `/stratum:st-update` (GT4)

- Step 1: the rows `git-rules` and `git-old` count as rows that are not current.
- Step 3, before the OK question, because nothing may change before the answers (FR-010):
  - `git-old` row: show each old value and what it stopped, and name each other key that step 6 takes out. Ask: keep them as built-in rules, or take the short list.
  - `git-rules` row that is `new`, or the answer "keep": show the two lists as st-init step 3 does. Run `st-rules.py show '<folder>'` for each checkout with a `new` row, and show each rule that is not in the two lists too, with its folder (FR-008). Name each remote other than `origin` and a default branch other than `main` and `master`, because the project file also gets a rule that only the local or user settings have now. Then say: `Plugin options other than commit, and old settings in the guard file of a linked worktree, have no effect now. Reset, clean, discard, branch delete and worktree delete ask no more, except the ones you keep.` Ask one time where the rules go: project file, only this machine (each worktree too, and sessions that start in a subfolder), or no. Name each folder with `only local` in its detail and the reason: the project file there gets nothing. When each folder has it, recommend only this machine.
  - No answer: stop, nothing changed.
- Step 6: these rows have no `fix`. The `add` calls run one after another, because they write the same local file. With "keep", put `keep` at the end of each `add`.
  - Project file: `python3 <plugin root>/scripts/st-rules.py add '<folder>' project` for each checkout with no `only local` that has a `new` row, and with "keep" for each checkout with no `only local`. A checkout with `only local`: a line in the report.
  - Only this machine: `add '<checkout>' local` for each checkout that has a `new` row, also one with `only local`, and with "keep" for each checkout, also when the user picked the project file: the old values held on each branch and in each subfolder of this machine, and a project file does not. The question of step 3 says so. Each call writes the local file of the main checkout, so a remote or a default branch that only one worktree knows gets its rule too. The user skipped the main checkout or its `git-rules` row: no `add ... local`, and the report says so.
  - Then take the eight old settings out of the guard file of the main checkout with the Edit tool, and keep each other key. The approve hook asks the user. When `.stratum` or `git-guard.json` is a link: leave the old settings and say so in the report. With "take the short list": always. With "keep": only when `add '<checkout>' local keep` ran for each checkout of the project, and each `add` printed `changed` or `same`. Else leave the file and say so in the report.
  - Built-in git instructions: a folder whose `git-rules` row had `only local` in the audit of step 1 or of step 4, in any state and also when the user skipped it, gets no write to its project file, and the report names it.
  - The sentence that sends a missing `git-guard.json` to `the question of st-init step 3` gets the words `of step 3 only the commit setting`.
- Step 7: the file that `add <checkout> project` printed as changed belongs to `<paths>`. A file that holds a change st-update did not make right before the commit is not committed, and the report names it. Its body line is `git rules: <n> added`: a line that names a push to main can make the new rules ask.
- Never line: this edit of the guard file is the second exception to "change a user data file".

## Session start text

In the line of `[$label]`: the sentence on Bash text goes, and this one comes after `echo or printf redirect.`:

> Push only in three cases: to open the PR after the Approve of /stratum:st-pr, for fixes of that open PR, and when the user asks.

The session's folder has no `.stratum/`, but the top of its checkout has one: the hook prints only `Stratum rule: ` and this sentence, with no label rule (FR-021). In a subfolder of a linked worktree the hook first makes a `.stratum/` with links, as before, so the whole line comes. The script holds the sentence one time.

## README.md and DESIGN.md

`README.md`, **Git guard** (new text in place of 27 lines), holds:

- the short list as two lists (refused, asks), where it stands (project or local file), and who writes it: `st-init`, `st-update`;
- the hook: `commit` with `auto`, `ask`, `deny`, the message check, the subagent rule, the worker rule, and that the setting of the session's project counts for each commit (D35);
- what auto mode judges, and that it can miss one;
- the known gaps of the security note in `plan.md`, in the same groups;
- the three cases of D33.

The README line on `/stratum:st-init` says `asks for the commit setting, the git rules and any model overrides` (pinned in `tests/test_inspect.sh`).

| ID | File | Pins | Replaces |
|---|---|---|---|
| GT10 | README.md | `Claude Code's own permission rules stop the risky git commands`, `templates/git-rules.json`, `Known gaps:`, `Auto mode judges`, `Plugin options other than commit have no effect` | LT71, LT72, LT96, LT102 and PU1 to PU10 |
| GT11 | README.md | `The folder where the session starts counts: a session that starts in a linked worktree does not read the main checkout's git-guard.json.` | LT84 |
| GT12 | README.md, Worker guard | `A push of the worker's own branch runs with no question.` Gone: `the merge family` | PU2, PU9 |
| GT13 | DESIGN.md D17 | `One plugin option: commit`, `templates/git-rules.json` | LT76 |
| GT14 | DESIGN.md D13a | the row of the guard file: `The commit setting of the project, and in a worker its branch.` | LT86 |

`gone` rows for `README.md`: `reset_hard`, `--autonomous --push`, `cannot parse`. For `DESIGN.md`: `ninth option`, `rebase` and `--push`. LT85 (the ask on a write of the guard file by an edit tool) stays, and so do CS4 and CS4b of `tests/test_update_rules.sh`. README also gets `python3 tests/test_git_rules.py` in its test list, `scripts/st-rules.py` where it names the guard, and the new comment of `git-guard.json` in its file list. DESIGN line "`st-update`" and `docs/commands.md` stay.

## Harness docs

| ID | File | Change |
|---|---|---|
| GT20 | `docs/harness/model/hooks.c4` | Summary of `st-git-guard-py`: `Looks only at commits: the commit setting, the message, Stratum subagents and the branch of a worker.` It replaces LT89 and C4B. The label to `git-guard-json`: `commit setting and worker branch` (LT90) |
| GT21 | `docs/harness/model/scripts.c4`, `data.c4`, `skills-tools.c4`, `hooks.c4` | New elements `st-rules-py` (`scripts/st-rules.py`) and `templates-git-rules-json`, with their relations: read by the script, run by st-init, st-update, st-status, `st-update.sh` and the session start hook, writes to the two settings files. Corrected labels for `git-guard-json` |
| GT22 | `docs/harness/atlas/data.mjs` | Structure `W` and the story `hooks`: `Looks only at commits`. It replaces the LT92 rows for the guard, for `data.mjs` and `SYSTEM.md`. The new script id goes in `W`, and the counts go up by one: files mapped 109 to 110, scripts 18 to 19. `18 shell scripts` becomes `19 scripts`. The line `templates/` also names `git-rules.json` |
| GT23 | `tests/test_harness_model.sh` | `HARNESS` counts `.py` files in `scripts/` too, so the new script needs an element. In the count table, `(\d+) shell scripts` becomes `scripts/\s+(\d+) ` |

`docs/harness/README.md` is made with `npx -y likec4@1.60.0 export markdown docs/harness`. `atlas.html` and `SYSTEM.md` are made with `buildCmd` of `docs/harness/atlas/data.mjs`.
