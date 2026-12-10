# Research: worker run facts for 030
Written by: st-research

## Round 1

### Scope

Facts the plan of feature 030 needs to run three pane workers on the Full lane in autonomous build mode on this repo, one each for issues #140, #153 and #143. Questions Q1 to Q7 of the brief. Line numbers are of the working tree at `6919c48` unless marked `HEAD:`. `README.md` has 2 uncommitted lines after line 213, so README cites use `HEAD:` line numbers (what a worker worktree sees).

### Key facts

#### Q1. Doc commits (F6): how can a worker commit its spec-folder docs with no key from the user?

F1. When the Owns check runs at all. The approve channel (`commit_check`) runs only on a `PermissionRequest` event (`hooks/st-approve.py:505-506`, registered at `hooks/commands.json:44-49`). The PermissionRequest hook runs in the dialog path, after a PreToolUse `ask` (`specs/019-autonomous-prompts/research.md:30`, `:49`).
- `start` writes the worker's `.stratum/git-guard.json` as `{"commit":"auto","branch":<B>}`, merged over the main checkout's file (`scripts/st-worker.sh:402-403`, written at `:450`). The main checkout has no `.stratum/git-guard.json` today.
- With `commit: auto`, the git guard gives no decision for a plain `git commit` on the guard file's branch with no `--amend`, no `-C`/`--git-dir`, no `cd`, no `-c trailer.*` (`hooks/st-git-guard.py:279-283`, `:385-389`, `:430-431`). `tests/test_git_guard.py:355-361` pins this: `git commit -m 'fix: x'` on the worker branch gives `(None, "")`.
- `HEAD:README.md:311` says: "A commit on the worker's own branch runs with no prompt (`commit: auto`), so it is checked at the review, not here."
- `commit: auto` for workers is D24 (`specs/008-herdr-workers/decisions.md:15`, amended at `:20`), added in `12d3d6b` (2026-10-23, `git log -S'.commit="auto"'`). Live record: `specs/008-herdr-workers/research.md:278` (2026-10-23, Claude Code 2.1.302 per `:3`): "No permission dialog showed: the commit went through st-git with `commit: auto` (D24), and the file write showed `Allowed by auto mode classifier`." That run was before the approve channel existed.
- The other side, written later: `specs/019-autonomous-prompts/contracts/commit-form.md:59` says "For a plain `-m` commit in a worker in autonomous mode, `request()` ... writes" a request with `branch` and `staged`. The brief tells the worker "the orchestrator approves only this form" (`scripts/st-worker.sh:384`). Neither says what makes the dialog show for a commit the guard does not ask about.
- So by the code, a plain-form doc commit on the worker's own branch gets no guard prompt, and the Owns list is not read for it. Whether Claude Code's auto-mode classifier raises a dialog for it today cannot be read from the repo. No live record after 2026-10-23 was found (searched `specs/` for `commit: auto`, `"commit":"auto"` and `checked at the review`). The local Claude Code is 2.1.337. Related facts: `specs/019-autonomous-prompts/research.md:25` (F5: a PreToolUse `ask` goes to the prompt in auto mode), `:47` (F19: reports that PermissionRequest is not sent for some subagent prompts). The `st-git` subagent makes every commit (`agents/st-git.md:11`).
- The commit dialogs of earlier runs came from guard asks: heredoc or `$(` forms that the guard could not parse (`specs/019-autonomous-prompts/spec.md:38-42`, `hooks/st-git-guard.py:479`, `:484`). Since 019, those forms are denied with a retry text (`hooks/st-git-guard.py:490-491`, `agents/st-git.md:58`).
- "F6" has no definition in a repo file. It is named only in `specs/030-three-issue-run/decisions.md:16` and `:18`. `.stratum/lessons.md:11` uses F6 for an unrelated finding of another feature.

1a. `owns` and `chkowns` (`scripts/st-worker.sh:329-339`).
- `owns` reads the task file. It starts at the first line that holds `Owns:` and takes the text after it. It goes on line by line and stops at a blank line, at a line that starts with `- [`, or after a line that holds `Test:` (that line is cut at `Test:`). From that text it prints each backtick span, one per line (`:329`). Only the first `Owns:` block of the task file counts.
- `chkowns` (`:330-339`): fails when `owns` gives no path ("The task has no Owns: paths. Autonomous mode needs them."). Each path must have no `*`, `?` or `[`, must not start with `/`, `~` or `./`, and must have no `..` part (`:335`). The `dirname` of each path must be `.` or exist as a tree in commit `$sha` (`git cat-file -e "$sha:$d"`, `:336-337`). Only the parent folder is checked, not the file. Git trees hold no empty folder, so a folder exists in a commit only when a tracked file is in it.
- `start`: `sha=$(git rev-parse HEAD)` of the checkout that runs `start` (`:393`). `chkowns` runs only with `--autonomous` (`:404`), before anything is made. The worktree is made at that same `$sha` (`:428`). `owns` output is written to `<worktree>/.stratum/approve/owns` (`:453`, remote `:458-461`).
- `followup`: `sha=$(git rev-parse -q --verify "refs/heads/$BR" || git rev-parse HEAD)`, the worker branch head as the orchestrator's repo sees it (`:524`). It runs `chkowns` only when the worktree has `.stratum/approve` (`:522`), then appends the new paths to `.stratum/approve/owns` (`:533`). Paths are added, never removed.
- Tests: `tests/test_st_worker.sh:1490` (B4 owns file), `:1498` (B7 bad path), `:1503` (B8 folder not in base), `:2353` (FU6 round paths added), `:2359` (FU8 bad round path).

1b. `request()` and `commit_check` in `hooks/st-approve.py`.
- Silent return (no request, no `dropped` file) when: no real `.stratum/approve` folder in the worker root (`:294-296`), no git common dir (`:297-299`), the `session` line is not `[A-Za-z0-9-]+` (`:300-302`), the main checkout's `.stratum/autonomous/<session>` is missing, a symlink, or not a file (`:303-306`), or the tool is not Bash or an edit tool (`:307-310`).
- An edit tool call goes to the channel only when `edit_ok` passes (`:327-328`). `edit_ok` refuses a path outside the root, any part named `.git`, `.stratum`, `.claude`, `.githooks` or `.husky`, secret names, `.mcp.json`, `CLAUDE.md`, `AGENTS.md` and dependency files (`:143-160`).
- A Bash command that has a `git commit` part (`:317`) is dropped as `never-list` when `bash_ok` refuses the raw or the joined command (`:318-321`). `bash_ok` refuses a `NEVER` match (`:28-39`: push, branch delete, worktree remove or prune, prune, clean, update-ref, reset --hard, `.env`, key files, `secret`/`credential`, package installs, `curl`/`ssh`/`gh` and other network tools, a URL, clone/fetch/pull/ls-remote, `remote add`, `.stratum`, `.claude`, `.mcp.json`, `CLAUDE.md`, `AGENTS.md`, `.githooks`, `.husky`, `sudo`, `eval`), and any absolute, `~` or `..` path outside the root (`:169-175`).
- Drops inside `commit_check` (`:230-289`), each written to `.stratum/approve/dropped` as `<rule><TAB><detail><TAB><command>` (`:216-227`):
  - `commit-never`: `sh -c`, `bash -c`, `zsh -c`, `eval`, a `GIT_*=` prefix, `cd` or `pushd` (`:40`, `:231-232`).
  - `unjudgeable`: a backslash line break, `<<`, a backtick, `$(`, `${` followed by space or `|`, `<(` or `>(` (`:41`, `:46-47`, `:233-234`), or a commit segment with a heredoc (`:244-245`).
  - `git-word`: a `git` word followed by anything but `add` or `commit`; the detail is that word (`:237-239`).
  - `flag`: an `add` flag other than `-v`/`--verbose` (`:253-255`); a value option (`-m`, `--message`, `-F`, `--file`, `--author`, `--date`, `-t`, `--template`, `--cleanup`) with no value, or `-F -` (`:22-23`, `:256-259`); `-F=-` or `--file=-` (`:260-262`); any other commit flag than `-s`, `--signoff`, `-q`, `--quiet`, `-v`, `--verbose`, `-e`, `--edit`, `--no-edit` (`:24`, `:263-264`). So `--amend` and `--no-verify` drop as `flag`.
  - `branch`: the checkout's branch differs from `branch` in `.stratum/git-guard.json`; detail `<branch> vs <want>` (`:266-274`).
  - `owns-missing`: `.stratum/approve/owns` missing or empty (`:275-281`).
  - `git-error`: `git diff --cached --name-only` fails (`:282-284`).
  - `outside-owns`: the staged set is not a subset of the owns lines; detail is the first outside path in sort order (`:285-288`). The staged set is every path already staged (`git diff --cached --name-only`) plus every non-flag word after `git add`/`git commit` in the command, made relative to the root (`:249-250`, `:285-286`). Owns lines are compared as exact strings.
- A commit that passes gets a request with `branch` and `staged` (`:289`, `:322-326`). The hook then waits up to `ST_APPROVE_WAIT` seconds, default 300 (`:329-330`): `.ok` gives `allow` (`:343-345`), `.user` or the time limit gives no decision (`:346-347`), and Claude Code shows its own dialog.

1c. A commit dropped as `outside-owns`.
- The hook writes the `dropped` line and gives no decision (`hooks/st-approve.py:288`, `:323-325`). If a dialog was going to show, the worker pane shows Claude Code's normal Bash permission dialog for the command, with no request id.
- `wait` and `watch` report it as `state blocked`, print `dropped<TAB><rule><TAB>...` (`scripts/st-worker.sh:186`) and a `screen` hash when the whole dialog is on screen (`:187`).
- `skills/st-worker/SKILL.md:38`: bring the `dropped` line to the user with the dialog. `:39-40`: a normal-mode dialog is judged with the allow and never lists, and for a commit "check the commit rule against the command the dialog shows, take the staged paths from its `git add`, and send the dialog to the user when it does not show a part of the rule". The commit rule (`:43`) needs every staged path in the task's `Owns:`. An `outside-owns` commit fails it, so it goes to the user.
- `agents/st-monitor.md:19`: the monitor uses the step 6 lists, and "Where step 6 says to tell the user, end your run with `needs you`". So the monitor sends no key. The orchestrator brings it to the user, and sends the user's answer back through the monitor with the screen hash (`skills/st-worker/SKILL.md:32`). Under these texts, only the user decides it.
- `answer` itself does not read Owns. For a permission dialog it checks the screen hash, that the key is a one-time yes or a plain "No" option, that the top of the dialog is on screen for a yes, and that the dialog text does not match `NEVER` (`scripts/st-worker.sh:598-618`). A `git add <spec paths> && git commit -m ... -m ...` dialog does not match `NEVER`. So the bar on a yes for an `outside-owns` commit dialog is the rule text (`skills/st-worker/SKILL.md:40`, `:43`, `agents/st-monitor.md:19`), pinned by `tests/test_worker_rules.sh:16`, `:282` (W2) and `:285` (W16), not the script.
- With no dialog (F1), nothing is dropped and nothing blocks.

1d. A `followup` that adds Owns paths in a folder the worker made. Yes, when all of these are true:
- The worker is `idle` or `done` (`scripts/st-worker.sh:518`), has no open question (`:519`), and has a `result.md` (`:520`): the round is finished. A Full-lane worker writes `result.md` only at the end of its round (`:386-387`).
- `.stratum/approve/session` holds this session's id (`:523`).
- The folder of each new path is a tree in the worker branch head `refs/heads/<branch>` (`:524-525`, `:336-337`). For a local worker that ref is shared with the main checkout. So the worker must have committed at least one file in that folder, and in each subfolder (`checklists/`, `contracts/`, `research/`) whose files are listed.
- The commit that first puts the folder on the branch is itself outside the round-1 Owns, unless the folder was already in the base commit.

1e. `hooks/st-phase.py` and the feature folder.
- When `/stratum:st-define` starts (typed, or the Skill tool) with a non-empty description or `args`, the hook saves `define_before` = the sorted names of all folders in `specs/` (`:173-176`). With no description it removes `define_before` (`:177-178`).
- On each `PostToolUse` while `phase` is `define` and `define_before` is a list, it lists `specs/` folders that are not in `define_before`, match `[A-Za-z0-9._-]+` and hold `spec.md` (`:150-152`). If any, it sets `feature_directory` to `specs/<max name>` and deletes `define_before` (`:153-155`).
- A folder that was there before Define started is in `define_before`, so it is never found. `feature_directory` then keeps its old value from `.stratum/state.json`.
- Tests: `tests/test_phase_hook.py:622-658`.

1f. `procedures/specify.md:33-42`.
- `:35`: "If the input names a feature folder that Define made in this run for research during the grill, set `FEATURE_DIRECTORY` to it, keep its files, and skip the next three bullets. Make no second folder." Pinned by `tests/test_research.sh:126`.
- `:36-37`: else scan `specs/` for `NNN-*`; the number is the next free 3-digit number. With 031, 032 and 033 on disk, the next is 034.
- `skills/st-define/SKILL.md:35`: Define makes that folder (next free number, `mkdir -p`) only when the grill needs `/stratum:st-research`, once per run. "Outside a redo, never use the feature in `.stratum/state.json` for it." A folder made on main before the run is not a folder "Define made in this run".

1g. The Define redo path (`skills/st-define/SKILL.md:15-17`).
- Needs `.stratum/state.json` to exist and name a feature (`feature_directory`), and Define to start with no description. Then Define skips step 2 (Specify) and revises the existing `spec.md`.
- In a redo: no folder is made for research and research uses `feature <feature_directory>` (`:35`), the program comes from the `Program:` line of the existing `spec.md` (`:19`), and the queue and decisions go to that folder (`:41`).
- The hook keeps `feature_directory`, sets `phase` to `define` and `lane` to `full`, and removes `define_before` (`hooks/st-phase.py:167-182`).
- `skills/st-full/SKILL.md:10` names `/stratum:st-define` but does not say whether the task text is passed as its description.

1h. `.stratum/` in a worker worktree.
- Made by `git worktree add -q -b <B> <path> <sha>` (`scripts/st-worker.sh:428`). The path is `<parent of repo>/<B>` (`:415`). The branch is `<project>[-<env>]-<issue>` when `--issue` is given (`:399-401`), for example `stratum-140`. No local or remote-tracking branch `stratum-139`, `stratum-140`, `stratum-143` or `stratum-153` exists today (`git branch -a`), and origin has none of them (`git ls-remote --heads origin`). GitHub has a merged PR #154 whose head was `stratum-140` (`gh pr list --head stratum-140 --state all`). It has no PR with head `stratum-153` or `stratum-143`.
- Tracked in git, so the worktree gets the `$sha` blob: `.stratum/state.json`, `.stratum/advisor.json`, `.stratum/commit-standard` (`git ls-files .stratum`). `HEAD:.stratum/state.json` is `{"feature_directory": "specs/009-design-lane", "phase": "inspect", "lane": "full"}`. It has not changed since `d3cd93e`.
- The main checkout's index has the skip-worktree bit on `.stratum/state.json` (`git ls-files -v` prints `S`). That bit is per index, so a new worktree does not have it, and a hook write there shows as a change of a tracked file.
- `.stratum/commit-standard` is tracked, so the guard's subject rule applies in the worker (`hooks/st-git-guard.py:274-278`, `:40-41`).
- Written by `start` (local, `scripts/st-worker.sh:444-453`): `brief.md`, `.stratum/git-guard.json`, `.stratum/worker` (the id), a copy of `.stratum/models.json` if the repo has one. With `--autonomous` also `.stratum/approve/`, `.stratum/approve/owns` and `.stratum/approve/session`. `start` refuses when any of these already exists or is a symlink (`:445-447`).
- Then `start` runs `<repo>/.stratum/worker-setup.sh <repo>` in the worktree if that file exists (`:470`). No such file exists today. The skill says the user owns it and the orchestrator never writes it (`skills/st-worker/SKILL.md:22`).
- Ignored (`.gitignore:3-17`): `weather.json`, `powerline.json`, `handoff.md`, `lessons.md`, `git-guard.json`, `worker`, `models.json`, `advisor/`, `approve/`, `autonomous/`. `brief.md` and `result.md` are not ignored (`git check-ignore` exit 1), so they show as untracked in the worktree.
- `hooks/st-session-start.sh:11-17` links the main checkout's `.stratum/*constitution.md`, `.stratum/lessons.md` and `.stratum/templates` into a linked worktree. It does not link `state.json`.
- Who can write the worktree's `state.json`: the phase hook (`hooks/st-phase.py:102`, `:188-189`). `start` does not. The brief tells the worker "Do not edit tasks.md or .stratum/state.json." (`scripts/st-worker.sh:385`). `edit_ok` keeps any `.stratum` edit out of the approve channel (`hooks/st-approve.py:152`), and lock 2 does not cover `state.json` (`:110-111`, `:122-123`).
- `scripts/check-prerequisites.sh:23-28` reads `feature_directory` from `<repo root>/.stratum/state.json` of the checkout it runs in. In a fresh worktree that is `specs/009-design-lane` until Define sets it.

1i. Doc commits of one Full-lane run.
- Define gate: "have `st-git` commit the spec files with exact paths" (`skills/st-define/SKILL.md:60`). These are `spec.md`, `decisions.md` (written from the time the folder exists, `:37`), `checklists/requirements.md` (`procedures/specify.md:81`), one `checklists/<domain>.md` per checklist run with a run-time name (`procedures/checklist.md:103-106`), and `research/<short-name>.md` when the grill ran research (`skills/st-define/SKILL.md:34-35`, `:41`). The 030 Define commit `6919c48` staged 4 files: `checklists/coordination.md`, `checklists/requirements.md`, `decisions.md`, `spec.md`.
- Plan step 5: "Have `st-git` commit the plan files with exact paths, and `<feature dir>/advisor.md` if it changed" (`skills/st-plan/SKILL.md:36`). These are `plan.md`, `research.md`, `data-model.md`, `contracts/*`, `quickstart.md` (`procedures/plan.md:25-26`, `:86`), `tasks.md`, and `research/<short-name>.md` from queued research (`skills/st-plan/SKILL.md:16`). Contract names are chosen at run time (`procedures/plan.md:73-76`).
- Inspect: fixes to spec, plan or tasks are committed (`skills/st-inspect/SKILL.md:27`), and `advisor.md` if it changed (`:36`). The inspect agent writes a `## Validate` section in `plan.md` (`:18-23`).
- Build: each task commit stages the task's paths "with tasks.md, and `<feature dir>/advisor.md` if it changed" (`skills/st-build/SKILL.md:34`). So `tasks.md` of the spec folder is in every Build commit. The brief line "Do not edit tasks.md" (`scripts/st-worker.sh:385`) names no folder.
- Close: "`st-git` commits the changed docs with exact paths" (`skills/st-close/SKILL.md:59`).
- So before Build there are at least 2 doc-only commits (Define, Plan) and 0 to 2 more at Inspect. For 029, Define's commit `f67c544` was on main, and the worker branch had 3 doc-only commits before Build: `1bab399` with 7 files (`advisor.md`, `contracts/interfaces.md`, `data-model.md`, `plan.md`, `quickstart.md`, `research.md`, `tasks.md`), `7953518` with 6 files, `ba6be9f` with `advisor.md`.

1j. The #139 worker (branch `stratum-139`, merged in `99b7aa2`, PR #155).
- Its spec commit `f67c544` ("docs(029): spec for aligning harness rules (#139)", 2026-12-07) is on main's first-parent line, not on the worker branch. It staged `checklists/consistency.md`, `checklists/requirements.md`, `decisions.md` and `spec.md`.
- The branch base is `83c042f` (`1bab399^`), which holds `specs/029-align-harness-rules/` (`git cat-file -e` succeeds) but not its `contracts/` folder (`git cat-file -e` fails).
- Branch commits (`git log 99b7aa2^2 --not 99b7aa2^1`, oldest first): `1bab399` plan(029), `7953518` plan(029) apply inspect findings, `ba6be9f` plan(029) record blocked plan review round 2, then feat, test, fix and docs commits through `4b62ba4`. Of the 25 branch commits, 19 stage at least one `specs/029-align-harness-rules/` file. Only the 3 plan commits stage nothing else. The other 16 mix spec-folder files (mostly 1 file) with code or doc files.
- So the worker started at Plan. Define and its commit ran on main before the worker. The lane text and whether `--autonomous` was used are not in git. The worker's first commit added `contracts/interfaces.md`, whose folder was not in the base commit, so a round-1 Owns line could not have listed it (`scripts/st-worker.sh:336-337`).
- `HEAD:.stratum/state.json` at `83c042f` named `specs/009-design-lane`. How the worker's Plan found 029 is not in git.
- The PR #155 body says "The worker panes were lost in a restart, so the last two review rounds (`4010dbb`, `cbcbb2a`) ran as an orchestrator subagent in this worktree, not in the worker." (`gh pr view 155`).

1k. Ways a doc commit can pass with no user key. "Harness change" means a change to `scripts/`, `hooks/`, `skills/`, `agents/` or `procedures/`, including text pinned by tests.
- K1. No change, rely on `commit: auto`. If the auto-mode classifier shows no dialog for a plain `git add <paths> && git commit -m '...' -m '...'` on the worker's own branch, the commit runs with no key and Owns is never read (F1). Cost: the one live record is from 2026-10-23 on Claude Code 2.1.302 (`specs/008-herdr-workers/research.md:278`). No record exists for the local 2.1.337 or for an autonomous worker. Owns is then not a commit gate for doc or code commits. `HEAD:README.md:311` says the review checks them. If a dialog does show, each case below still applies. Harness change: none.
- K2. Exact doc paths in `Owns:`, with every folder made on main first. Cost:
  - Each folder and subfolder needs a tracked file on main (`checklists/`, `contracts/`, `research/`).
  - Checklist, contract and research file names are chosen at run time, so the task text must fix them in advance, or later files fall outside Owns.
  - With the folder on main, Define does not reuse it: Specify takes 034 (`procedures/specify.md:36`), and the hook does not set `feature_directory` (`hooks/st-phase.py:151`), so Plan reads `specs/009-design-lane` from the tracked state file. Making the folder work needs either the redo path (no description and `state.json` naming the folder in the worktree, which no repo step writes today: `start` does not, the brief forbids it at `scripts/st-worker.sh:385`, and `worker-setup.sh` is the user's file), or a change to `procedures/specify.md:35` or `hooks/st-phase.py:150-155`.
  - Each worker PR then changes the stub files made on main.
  - A tracked `state.json` holds one `feature_directory`, so one committed value cannot name 031, 032 and 033 at once. A per-worker value on main means one `state.json` commit on main before each `start`. Workers start at different times (FR-018, FR-007), so the later commits come after the one push of main that `specs/030-three-issue-run/decisions.md:16` (D149) names. The main checkout's index has skip-worktree on `state.json` (`git ls-files -v` gives `S`), so its local changes are hidden from `git status` there.
  - Harness change: none for the Owns check itself. Yes for the folder reuse, except the redo path with a tracked `state.json` committed on main.
- K3. A small round-1 Owns, then a `followup` that adds the doc paths. Cost:
  - The first commit that puts the folder on the branch is outside round-1 Owns (1d), unless K2 already made the folder.
  - `followup` runs only after the worker finished its round and wrote `result.md` (`scripts/st-worker.sh:518-520`). The Full lane would have to stop after Define or Plan, with one round per phase.
  - Harness change: none, if the lane is split by task text.
- K4. The worker makes the docs and does not commit them. They are committed in one commit approved another way. Cost:
  - In the worker, a commit with staged paths outside Owns drops and goes to the user (1c).
  - `st-build` commits `tasks.md` with every task (`skills/st-build/SKILL.md:34`), so `tasks.md` must be in Owns, or every Build commit drops.
  - The Full-lane skills say to commit at the Define gate and Plan step 5 (`skills/st-define/SKILL.md:60`, `skills/st-plan/SKILL.md:36`), so leaving docs uncommitted is against the lane text.
  - `answer` does not check Owns (1c). An orchestrator yes on an `outside-owns` commit dialog is barred by the rule text of `skills/st-worker/SKILL.md:40`, `:43` and `agents/st-monitor.md:19`, which tests pin (W2, W16).
  - Harness change: none for a commit made by the user's key. Yes for one that skips the lane's commit steps, or for an orchestrator yes on an `outside-owns` dialog (rule text and pins).
- K5. The orchestrator makes the doc commits. Cost:
  - From the orchestrator session, `git -C <worktree> commit` counts as elsewhere and asks (`hooks/st-git-guard.py:282-288`, `:385-386`, `:429-431`). `cd <worktree> && git commit` sets `left` and also asks (`:419-424`). The orchestrator's own commit mode does not matter for this ask: `commit: auto` skips the ask only when it is not elsewhere (`:282`). (Outside the repo: the user's `~/.claude/settings.json` sets the stratum plugin option `commit` to `auto`.)
  - So each such commit is a permission prompt in the orchestrator session.
  - `skills/st-worker/SKILL.md:10` limits the orchestrator to `scripts/st-worker.sh`, git and `st-review` for workers. `SKILL.md:59` says "Never edit its `brief.md`, `result.md` or `.stratum/approve/owns` yourself."
  - Harness change: yes, to avoid the prompt.
- K6. Let the channel accept a folder prefix (for example the worker's own spec folder) in place of exact paths, or let `chkowns` accept a folder that is not in the base commit. Cost:
  - Code change in `hooks/st-approve.py:275-288` and `scripts/st-worker.sh:330-339`.
  - Test change in `tests/test_approve_hook.py` and `tests/test_st_worker.sh:1490-1503`, `:2353-2359`.
  - Rule text change in `skills/st-worker/SKILL.md:43`, `:75` and `HEAD:README.md:311`, pinned by `tests/test_worker_rules.sh:38` (W15).
  - Harness change: yes.

#### Q2. Push and PR

- `skills/st-pr/SKILL.md`, step by step:
  - 1.1 base from the argument or `gh repo view`.
  - 1.2 `git fetch origin <base> && git rev-parse --verify origin/<base>`.
  - 1.3 stop if the branch is the base or has no commits.
  - 1.4 `gh pr list --head <branch> --state all`; if a PR exists, ask the user.
  - 1.5 path: the workflow path only with Ultracode on and more than 30 commits or 40 files.
  - 1.6 CI judgement from `.github/workflows/` at HEAD.
  - Steps 2 to 4: facts, draft into `<scratchpad>/pr-body.md`, verify.
  - Step 5: gate with Approve, Revise or Abort.
  - Step 6.1: `git push -u origin <branch>`, then `git fetch origin <branch>` and `git rev-parse HEAD origin/<branch>`. If the two differ, stop and report. Never force (`:86-87`).
  - 6.2: `gh pr create --draft ...`, or `gh pr edit`, or `gh pr reopen` (`:88-92`).
  - 6.3: check polling and `gh pr ready` (`:93-115`).
  - Step 7: report.
- `workflows/pr.js` only replaces steps 2 to 4. It is read-only, with no push and no `gh` (`:11`), and returns `title`, `bodyPath`, `warnings`, `blocked` and `tests` (`:76`, `:89`, `:119`). Steps 5 and 6 still run in the skill (`skills/st-pr/SKILL.md:33`).
- The push hook is `hooks/st-git-guard.py`:
  - `git push` with `-d`, `:ref`, `--delete`, `--mirror` or `--prune` is denied (`:290-292`).
  - A force push goes by the `force_push` mode (`:293-296`).
  - Every other push is `ask` with "git push sends commits to the remote." (`:297`). This holds in every session, the orchestrator's included. The commit mode does not change it.
  - No user-level push hook exists (`~/.claude/settings.json` has only `SessionStart` hooks).
- In an autonomous worker, a push never reaches the approve channel: `NEVER` matches `git ... push` (`hooks/st-approve.py:29`), and also `gh` (`:35`) and `git fetch` (`:36`). So the st-pr calls `git fetch`, `gh repo view`, `gh pr list`, `gh pr create`, `gh pr checks` and `gh pr ready` never reach the channel either. The guard does not judge `gh`. Whether those raise a dialog depends on the classifier. `answer` refuses a one-time yes on any dialog whose text matches `NEVER` (`scripts/st-worker.sh:614-617`), so a dialog on any of them is the user's. `answer` still sends a "No" option (`:610-611`).
- Step 1.4 on the #140 branch: `gh pr list --head stratum-140 --state all` returns PR #154, state `MERGED`. Step 1.4 names only an open PR and a closed PR (`skills/st-pr/SKILL.md:18-21`). `st-worker.sh close` checks only open PRs (`scripts/st-worker.sh:685`). Origin has no `stratum-140` branch today, so the push in 6.1 is not refused as a non-fast-forward.
- Push refused or answered No: st-pr has no branch for it. Its "Always" rule says "If a push is blocked, tell the user; do not work around it." (`skills/st-pr/SKILL.md:125`). The skill does not say whether `gh pr create` still runs after that.
- Branch already pushed by the orchestrator: st-pr has no "already pushed" check. Step 6.1 always runs `git push -u origin <branch>` (`:86`), which gets the guard's `ask` (a dialog) even when it would push nothing. After a "No", the `git rev-parse HEAD origin/<branch>` check would match if the orchestrator had pushed the same HEAD, but the skill names that check only after its own push. The orchestrator's own `git push origin <branch>` from the main checkout also gets the guard's `ask` (`hooks/st-git-guard.py:297`), so it is a permission prompt in the orchestrator session.
- Lists that forbid approving a push:
  - `skills/st-worker/SKILL.md:38`: "The st-pr gate question and the push before it reach an audience: they always go to the user."
  - `skills/st-worker/SKILL.md:45`: "Never approve a push, a force-push, ...". Pinned by `tests/test_worker_rules.sh:288` (W5) and `:334` (O1, once only).
  - `skills/st-worker/SKILL.md:72`: "never push" for the orchestrator.
  - `agents/st-monitor.md:48`: "An action on the never list, a push, ...". `:49`: "the st-pr gate".
  - The worker brief, team rule 4: the st-pr push "is the only push allowed" (`scripts/st-worker.sh:383`).
  - "Push only when the user says push": `skills/st-define/SKILL.md:66`, `skills/st-plan/SKILL.md:47`, `skills/st-full/SKILL.md:14`, `skills/st-close/SKILL.md:67`, `:72`, and `agents/st-git.md:56` ("Never push").

#### Q3. Issue #140: atlas files

- `docs/harness/atlas/data.mjs` is the source of `atlas.html` and `SYSTEM.md`. Rebuild: `META.buildCmd` (`data.mjs:6`, same line at `HEAD:README.md:224`) copies `~/.claude/skills/system-atlas/assets/build.mjs` and `template.html` (outside the repo, present on this machine) and runs `node build.mjs`, then copies `atlas.html` and `SYSTEM.md` back. `HEAD:README.md:221-227` documents it.
- `docs/harness/README.md` is generated from the LikeC4 model (`docs/harness/model/*.c4`, `views/*.c4`) by `npx -y likec4@1.60.0 export markdown docs/harness` (`HEAD:README.md:243-247`), not from `data.mjs`.
- `tests/test_harness_model.sh` checks (default list at `:10`):
  - coverage of every skill, agent, hook, statusline, script and procedure file by a model element, and every `.stratum/<name>` named in harness code (`:211-220`, `:537-539`).
  - model paths exist (`:223-231`), summaries (`:234-246`), link lines (`:249-254`), kinds (`:257-275`), vendored tags (`:278-289`), screen links (`:292-315`), views (`:339-403`).
  - `README.md` names the build line, and `META.buildCmd` equals it (`:428-461`). No `.mcp.json` and only model-format files under `docs/harness/` (`:464-478`).
  - atlas: each `data.mjs` node's `how` names only model ids or views; each of the harness files is in exactly one node; each decision of `specs/013-harness-diagram/decisions.md` has a `DECISIONS` row; the questions in `atlas.html`'s own `NODES` render (`:55-73`, `:490-534`).
  - `likec4 validate` (`:18-28`), and a rebuild of `docs/harness/README.md` with export markdown compared by `diff` (`:30-53`). Both SKIP when `npx` is missing or node is below 22.22.3 (`:12-16`), and need `likec4@1.60.0` from the npm cache or the network.
  - No test rebuilds `atlas.html` or `SYSTEM.md` from `data.mjs` and compares them. No test compares the typed counts with the real counts. `c_atlas` already counts the harness files (`len(files)`, `:511`, printed at `:534`).
- Counts typed by hand (live: 48 skills, 17 agents, 17 hook files, 3 statusline files, 16 scripts, 10 procedures, 48+17+17+3+16+10 = 111):
  - `docs/harness/atlas/data.mjs:7` (`'111'`), `:9` (111 files, 24 structures, 10 open questions), `:13` (48 skills, 17 agents, 17 hook files, 3 statusline files, 16 scripts, 10 procedures), `:14` (48 skill folders), `:15` (17 agent files), `:16` (7 hook files), `:17` (8 ponytail hook files), `:19` (16 shell scripts), `:20` (10 step files).
  - `docs/harness/atlas/SYSTEM.md:9`, `:447`, `:452`, `:453`, `:454`, `:455`, `:457`, `:458`.
  - `docs/harness/atlas/atlas.html:166` (`STATS`, `"111"`). The `weOwn` and `filesystem` text is not in `atlas.html`.
  - Others: `skills/st-init/SKILL.md:28` ("table of the 17 agents", pinned by `tests/test_inspect.sh:104`). `tests/test_inspect.sh:94-95` checks that `agents/*.md` count is 17.
- `docs/harness/atlas/data.mjs:189` is Q-N1: "ponytail-activate.js copies `ponytail-statusline.ps1` on Windows (`hooks/ponytail/ponytail-activate.js:106`), but `hooks/ponytail/` has no such file, and the catch at `:165` swallows the copy error. Add the file or drop the copy?" Today `hooks/ponytail/ponytail-activate.js` has no `.ps1` text: it copies `ponytail-statusline.sh` (`:104`, `:123`). The same question text is in `SYSTEM.md:318` and `:440`, and in `atlas.html:161` (`NODES`). The atlas question count "10 open questions" is at `data.mjs:9` and `SYSTEM.md:9` (10 `<b>Q-` items in `data.mjs`). No test pins that count (`grep -rn "open questions" tests/` finds only an unrelated `test_research.sh:89` row).

#### Q4. Tests

- CI (`.github/workflows/ci.yml:26-36`): with `shopt -s nullglob`, it runs each `tests/*.sh` with `bash`, `tests/*.py` with `python3` and `tests/*.mjs` with `node`, stdin from `/dev/null`, and fails if any fails. CI also installs `pyyaml==6.0.4` (`:25`), validates the plugin with `claude plugin validate` (`:37-41`), and runs `shellcheck -S warning` on tracked `*.sh` (`:42-47`). The last two are not in the test loop.
- The CI loop uses `failed=()` and `${#failed[@]}`. `st-worker.sh` refuses a `--test` with `(` or `)` or a newline (`scripts/st-worker.sh:103`). A one-line form with neither, used in the PR #155 body:
  `f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f`
- Local tools: node v24.14.1, Python 3.14.10, pyyaml 6.0.4 import works, `npx` present, `shellcheck` not installed.
- `st-worker.sh`: `tests/test_st_worker.sh` (2973 lines, script behavior). `tests/test_approve_hook.py` covers `hooks/st-approve.py`, including the `st-worker.sh` subcommands that lock 2 and the monitor guard refuse (`:155-168`, `:1099-1119`).
- `st-worker` skill and monitor text: `tests/test_worker_rules.sh` (skill, `agents/st-monitor.md`, `skills/st-autonomous/SKILL.md`, README rows). Also `tests/test_on_demand.sh:242-290`, `tests/test_lane_steps.sh:26-27`, `:58`, `tests/test_state.sh:20`, and `tests/test_pin_unique.sh` (runs the rule tests and checks that pins are unique and short, `:7`, `:62`).
- Atlas and harness model: `tests/test_harness_model.sh`. Also `tests/test_inspect.sh:267` (gate phrases in `data.mjs`), `tests/test_inspect.sh:94-95` (17 agents), `tests/test_screen_rules.sh:39` (README credit line).

#### Q5. Issue #153: `adopt`

- `scripts/st-worker.sh` places a new subcommand must reach:
  - the usage line (`:3`), the command case (`:24-28`), the option parse (`:32-71`), the required-option check (`:72-80`).
  - the orchestrator-checkout and autonomous check (`:88-95`), the herdr-pane check (`:132`), and a new `case` branch (`:391-969`).
- Files that list the subcommands today:
  - `hooks/st-approve.py:17` (`RISKY`: approve, pass, autonomous-on, autonomous-off, wait, start, resend, followup, watch). Lock 2 denies a worker Bash call that runs one of these (`:125-126`). A subcommand not in `RISKY` is not denied in a worker session.
  - `hooks/st-approve.py:57-58` (`MONITOR_SUBS`, what a monitor may run).
  - `skills/st-worker/SKILL.md:10` ("Run only `scripts/st-worker.sh`, git and the `st-review` skill"), `:45` (never list with the RISKY names), `:65` (step 12, a new session finds workers with `list`).
  - `agents/st-monitor.md:11`, `:23-42` (the commands it runs).
  - `HEAD:README.md:311` (the RISKY names in prose).
  - `docs/harness/model/skills-tools.c4:160` (the label `start, watch, wait, answer, approve, pass, result, followup, close or headless with worker id`).
  - `docs/harness/atlas/data.mjs:84` names `scripts/st-worker.sh` with no subcommand list.
- Tests that pin those lists:
  - `tests/test_worker_rules.sh:288` (W5, the never list items with the subcommand names).
  - `tests/test_approve_hook.py:155-168` (`LOCK2_WORKER_CALLS`), `:1099-1105` and `:1115-1119` (the monitor denies result, followup, close, start, goal, autonomous-on, autonomous-off, watch, list, headless).
  - `tests/test_on_demand.sh:242-283` (skill command lines).
  - `tests/test_st_worker.sh:1570`, `:1742`, `:1748`, `:1907`, `:2944` match only the start `usage: st-worker.sh`. No test pins the full usage line.
- `tests/test_worker_rules.sh:333` (D1) requires `agents/st-monitor.md` to equal the fenced block of `specs/022-worker-monitors/contracts/monitor-agent.md`. Any change to the monitor file needs the same change there.
- A new `.stratum/<name>` written by harness code needs a model data element (`tests/test_harness_model.sh:219-220`) and is read by `tests/test_local_files.sh:7`.
- `skills/st-autonomous/SKILL.md:12` is step 2 (`on`): run `bash <plugin root>/scripts/st-worker.sh autonomous-on`, show its lines word for word, say `Autonomous build mode: on for this run` on exit 0, run it only for the user's own command, never turn it on again yourself, it makes only this session's entry, and it ends when the Build or worker run ends or the user is done (then step 3).
- Pins on `skills/st-autonomous/SKILL.md`, all in `tests/test_worker_rules.sh`:
  - `:96` AU1 (`` `on`: run ``), `:97` AU2 (`` `off`: run ``), `:383` AU4 frontmatter, `:384-385` AU5.
  - `:386` AU6: only `st-worker.sh autonomous-on` and `autonomous-off` may appear.
  - `:389-390` AU9 (`or worker run ends` in step 2), `:391-392` AU9b (`user says they are done`), `:393-395` AU10 (`only for the user's own` and `never turn it on again` on one line of step 2).
- Pins on the `autonomous on` line that `autonomous-on` prints (`scripts/st-worker.sh:887`, `printf 'autonomous on\t%s\n' local`): `tests/test_st_worker.sh:1295`, `:1530`, `:1549`, `:1576`, `:1589`, `:1616`. The `hint` line (`:893`) is pinned at `tests/test_st_worker.sh:1615-1634`. `README.md` (W row AU3, `tests/test_worker_rules.sh:98`) pins the README text of the mode.

#### Q6. Tests that read `specs/`

- Read fixed folders only:
  - `tests/test_harness_model.sh:517` (`specs/013-harness-diagram/decisions.md`).
  - `tests/test_screen_rules.sh:116-120` (`specs/010-workflow-overhaul/spec.md`).
  - `tests/test_worker_rules.sh:86-91` (`specs/014-prompt-answers/research.md`), `:121`, `:140-143`, `:150`, `:333`, `:362-377` (`specs/022-worker-monitors/...`).
- Exclude `specs/`: `tests/test_no_frontend_design.sh:7`, `tests/test_inspect.sh:92`.
- Use temp projects with their own `specs/`: `tests/test_advisor.sh`, `test_advisor_matrix.sh`, `test_advisor_waive.sh`, `test_codex_agent.sh`, `test_phase_hook.py`, `test_prereq.sh`, `test_research.sh`, `test_session_hooks.sh`, `test_shortcuts.sh`. `tests/test_approve_hook.py:1471-1481` and `tests/test_st_worker.sh:2939` hold `specs/022-worker-monitors/` only as dialog text.
- No test lists all folders of the repo's `specs/` or walks it. `tests/test_upstream_text_yaml.py:52-53` reads only `agents/*.md` and `skills/*/SKILL.md`. `tests/test_local_files.sh:7` greps only `scripts`, `hooks`, `statusline`, `skills`, `agents`.
- So by reading, a new `specs/031-<name>/` with only a stub `spec.md`, or with empty stub files for each doc name, makes no test fail. The suite was not run.

#### Q7. `report.md`

- `report.md` is untracked (`git status`: `?? report.md`) and not ignored (`git check-ignore` exit 1).
- No procedure, skill, hook, script or test names it: `git grep "report.md" -- ':!specs'` finds nothing. Only `specs/030-three-issue-run/spec.md:9` names it.
- A worker worktree is made with `git worktree add ... <sha>` (`scripts/st-worker.sh:428`), so it holds only files tracked at `<sha>`. An untracked file of the main checkout is not in it. `start` copies only `.stratum/models.json` from the main checkout (`:452`). `hooks/st-session-start.sh:13-16` links only `.stratum/*constitution.md`, `lessons.md` and `templates`.

### Open questions

- [planner] Does a plain `git add <paths> && git commit -m '...' -m '...'`, run by the `st-git` subagent in an auto-mode worker pane on its own branch, raise a permission dialog on Claude Code 2.1.337? The git guard gives no decision for it (`hooks/st-git-guard.py:282-283`). The last live record (2026-10-23, 2.1.302) showed no dialog. No probe was run in this round. The answer decides whether Owns is read at all for doc commits (Q1 F1, K1).
- [planner] Which of K1 to K6 of Q1 1k, alone or mixed, the plan uses. Each has its cost and harness-change mark above.
- [user] D136 says a worker push needs no user key. Every `git push` gets the guard's `ask` in every session (`hooks/st-git-guard.py:297`), worker and orchestrator alike. The channel never takes a push (`hooks/st-approve.py:29`), and `answer` refuses its yes (`scripts/st-worker.sh:614-617`). No file read in this round shows a path that pushes with no key.
- [planner] st-pr does not say what happens after its push dialog gets "No" (`skills/st-pr/SKILL.md:86`, `:125`), it has no "already pushed" skip, and step 1.4 has no case for the merged PR #154 that `--head stratum-140` finds.
- [planner] `skills/st-full/SKILL.md:10` does not say whether the task text is passed to `/stratum:st-define`. With no description in a fresh worktree, Define is a redo on the tracked `feature_directory` `specs/009-design-lane` (`skills/st-define/SKILL.md:15-17`, `HEAD:.stratum/state.json`).
- [planner] How the #139 worker's Plan found `specs/029-align-harness-rules` while its base `state.json` named 009, and its lane text and autonomous flag, are not in git.
- [planner] Q6 is from reading only. The test suite was not run (the brief allows no tests).

### Commands

- `wc -l` on the key files, `ls hooks tests`, `git status --short`
- `cat -n .gitignore`, `git ls-files .stratum`, `git check-ignore -v ...`, `ls -la .stratum`
- `git show HEAD:.stratum/state.json`, `git log --oneline -5 -- .stratum/state.json`, `git ls-files -v .stratum/state.json`
- `grep` for `PermissionRequest`, `classifier`, `commit`, `F6` in `specs/018-*`, `specs/019-*`, `specs/030-*`, `.stratum/lessons.md`, `.stratum/handoff.md`
- `git log --format='%h %ad %s' 99b7aa2^2 --not 99b7aa2^1`, `git show --stat` of `1bab399 7953518 ba6be9f b6a8324 a0c767f f67c544 6919c48`
- `git merge-base --is-ancestor f67c544 83c042f`, `git cat-file -e 83c042f:specs/029-align-harness-rules[/contracts]`, `git log --first-parent main`
- `gh pr view 155 --json body`
- `git branch -a`, `git worktree list`, `git ls-remote --heads origin`, `gh pr list --head stratum-140|stratum-153|stratum-143 --state all`
- `git log -S'.commit="auto"' -- scripts/st-worker.sh`, `git grep "checked at the review" -- specs`, `git grep 'commit: auto' -- specs`, `claude --version`
- `git rev-list 99b7aa2^2 --not 99b7aa2^1` with `git show --name-only` per commit
- `grep -lE 'specs/[0-9]{3}-' tests/*`, `grep -rn "open questions" tests/`
- `jq` on `~/.claude/settings.json` (`pluginConfigs`, `permissions`, `hooks` keys only)
- `grep` for counts and Q-N1 in `docs/harness/atlas/*`, `README.md`, `hooks/ponytail/ponytail-activate.js`; `ls` counts of `skills`, `agents`, `scripts/*.sh`, `procedures/*.md`, hook files, `statusline`
- `ls ~/.claude/skills/system-atlas/assets`; `node --version`, `python3 --version`, `python3 -c "import yaml"`, `command -v shellcheck npx`
- `grep` in `tests/` for `st-worker.sh`, `skills/st-worker`, `st-monitor`, `st-autonomous`, `atlas`, `specs`, `usage: st-worker.sh`, `followup`, `Owns path`, `define_before`
- `git grep followup`, `git grep "on for this run"`, `git grep report.md -- ':!specs'`
- `git diff -U0 README.md`, `git show HEAD:README.md | sed -n 216,250p`
