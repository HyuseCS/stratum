# Stratum

An agent harness for Claude Code. Stratum runs every change through a lane sized by its impact:
a main session (the orchestrator) plans with you, hands the work to `st-*` subagents, checks
what they return, and stops at a few clear gates for your decision.

Stratum merges two workflows and adds its own layer:

- **GitHub Spec Kit:** the spec, plan, and tasks files, and their templates.
- **vibecode-pro-max (RIPER-5):** role agents for validate, build, test, review, debug, and git.
- **Stratum's own layer:** lane selection, the build loop, a git guard, a session handoff, a
  statusline, and forked design and navigation tools, all shipped as one plugin.

The full design and the reason for each choice are in [DESIGN.md](DESIGN.md).

## Install

Stratum is a Claude Code plugin and its own marketplace.

```bash
claude plugin marketplace add HyuseCS/stratum
claude plugin install stratum@stratum --scope project
```

The install writes `.claude/settings.json`. Commit this file first: `/stratum:st-init` commits no file that has
open changes, and your team gets the git rules only through git.

Then, in a new session in your project:

```text
/stratum:st-init
```

`st-init` creates the project's `.stratum/` files and `specs/`,
asks for the commit setting, the git rules and any model overrides, asks for the advisor mode and the review limit, grills you for the project's rules (the
constitution), writes the `AGENTS.md` and `CLAUDE.md` pointers, sets the statusline and asks for its
theme, shape and Token Weather line, turns off a global ponytail or Token Weather plugin for this
project, offers to upgrade graphify, installs its post-commit hook, and checks your tools.
The tools it checks are in [Requirements](#requirements).

## Use

Describe the work. Stratum picks the lane:

```text
/stratum:st add a parent notice when the bus is 10 minutes away
```

It answers with one line, for example `Lane: full, risk high (privacy and access: new notice to parents).`
Say `full`, `fast`, `quick` or `design` to override.
The line also names the risk level, which picks the advisors. Say `risk high`, `risk normal`, `risk low` or `risk none` to change it.
When the task names GitHub issues (`#51` or an issue URL), `/stratum:st` runs `st-triage` on them first. A verified obsolete issue drops out with no stop. If every issue drops out, it shows the verdicts and ends with no lane; when a run grant was just written, it asks first whether to keep the grant. For an obsolete issue, a real blocker, a failed check or an unverified verdict makes it wait for your word before it picks the lane. Stratum never closes, labels or comments on the issue.

Next, answer each gate as the lane reaches it. When the work is done, `/stratum:st-pr` opens its pull request, fixes CI, reviews and fixes it, and watches it until you merge.

### Lanes

The lane follows the highest impact area the change touches.

| Impact area | Examples | Lane |
|-------------|----------|------|
| Privacy and access | access rules, data model, contracts, sign-in, personal data | Full |
| New look, page or screen | a new look, or a page or screen the project does not have yet, when the screen is the whole task | Design |
| New user story or feature | anything not in a current spec | Full |
| Core runtime | background services, offline queue, workers, notices | Fast |
| Screens | layout, components, navigation | Fast (Quick for a small fix in a few files) |
| Text and docs | labels, typos, wording | Quick |

**Full lane:** five phases and four gates.

| # | Phase | What happens | Gate |
|---|-------|--------------|------|
| 1 | Define | Grilling, then the spec, then clarify (if needed) | You agree the spec |
| 2 | Plan | `st-plan` writes the plan and tasks. Open decisions come to you one at a time. | You answer its open decisions |
| 3 | Inspect | `st-inspect` checks the files agree and the plan can be built | You OK the build |
| 4 | Build | Per task: failing test, build, check, commit. Per story: one `st-review` pass, design review for screens. | None unless blocked |
| 5 | Close | Fix spec drift, optional gap report, proposed lessons, shortcut list | Push only when you say "push". An Approve at `st-pr` is that word for its loop |

**Fast lane:** a short change plan in `specs/<feature>/changes/`, your OK, test-first build,
`st-review`, commit, drift fix and shortcut list, commit docs.

**Quick lane:** one file, no gate, related tests, commit. A small fix across a few files goes to `st-build` in brief mode. It moves up a lane if it needs a change plan.

**Design lane:** a new look or a new page or screen. New look: a grill for the design file, one reference screen, its checks, your yes. Autonomous: the page in the existing look, checked, then your OK. Custom: you change the design by hand in FigCraft, then the screen is built from it, checked, then your yes.
In the Full lane, a task that makes a new screen goes to the Design lane (`st-design`) in the mode you pick at Plan: autonomous, new look or custom.
In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay there until `/stratum:st-update` moves them into the app's own saved design.

**Build with workers:** say `build with workers`, or name a machine ("US2 on the laptop"). Build sends each phase's `[P]` tasks to `st-worker`, one worker per task.

**Autonomous mode:** run `/stratum:st-autonomous on` to turn on autonomous build mode for this run only, and `/stratum:st-autonomous off` to turn it off. Only you turn it on: the orchestrator, a worker or a subagent never does. It also ends by itself when the Build or worker run ends, and before the handoff. The statusline shows `autonomous` while it is on. It covers only the roster workers of this session, and it does not change the Claude Code classifier.
In normal mode the orchestrator answers a worker's permission prompt only for an action on the worker allow list, with the one-time yes. Every other prompt goes to you with the worker's workspace, tab and the exact prompt text.

**Test scope:** agents run the tests of the changed files and of the files that import them. Outside `st-pr`, the full suite runs only when you ask. At `st-pr`, CI is the check: with CI on pull requests the PR path runs the tests of its own fixes, and `st-review` runs the tests of the changed files. The PR path runs the full suite there only when no CI check ran the tests and you say "go on". With no CI it runs the full suite at the draft and again on each commit that needs it.
When a change touches shared config, test setup, a schema or migration, middleware, or a file more than 20 files import, the orchestrator asks you first: a named list of tests or the full suite.

### Commands

Every skill and agent, with what it does, is in [docs/commands.md](docs/commands.md).

## Requirements and updates

### Requirements

Stratum is tested on Linux only.

| Tool | Used for |
|------|----------|
| `git`, `python3` | git guard, model overrides hook, phase hook, statusline, handoff facts, scripts |
| `node` | ponytail hooks |
| PyYAML (`pip install pyyaml`) | the frontmatter test `tests/test_upstream_text_yaml.py` and the CI test `tests/test_ci_split.py` |
| `puppeteer-core` (`npm i -g puppeteer-core`), Chrome or Chromium | the Design lane's render check |
| FigCraft 0.16.0 or later with `figcraft-cli` (`/stratum:st-init` gives the install command) | optional, the Design lane's custom mode |
| `bunx` (Bun) | statusline bar (falls back to markers only) |
| `graphify` 0.9.74 or later (`uv tool install graphifyy`) | code navigation graph, Dart support |
| `gh` | optional, for `st-issues` and `st-pr` |
| `herdr` 0.9.4, `jq` | optional, for `st-herdr-workspace` and `st-worker` |
| `codex` 0.163.0 or later, logged in, and GNU `timeout` | optional, the Codex advisor |

### Update

Before you update Stratum, let running locked tests and Codex reviews finish: the old and the new test lock do not see each other.

If your install has no `st-update` yet, update it once by hand. In your project folder, run only
the command for the scope you installed with. For a personal install:

```bash
claude plugin update stratum@stratum -s local
```

For the `--scope project` install in [Install](#install):

```bash
claude plugin update stratum@stratum -s project
```

Then restart the session and run:

```text
/stratum:st-update
```

The review risk is now saved per checkout: a worktree with no risk of its own runs at `normal`, not at the main checkout's risk. After an update, say `risk <level>` again in each worktree that runs work.

## Project files

```text
.stratum/
├── constitution.md      project rules (committed)
├── state.json           current feature, phase, lane (committed)
├── advisor.json         advisor mode (auto, codex, both, off), optional Codex model and effort (committed)
├── review-limit         reviews per PR before the loop asks (committed)
├── templates/           optional overrides of plugin templates (committed)
├── handoff.md           session handoff (git-ignored)
├── powerline.json       statusline theme, shape, colors (git-ignored, per machine)
├── git-guard.json       commit setting of this repo, and in a worker its branch (git-ignored, per machine)
├── models.json         agent model and effort overrides (git-ignored, per machine)
├── st-grant.json        commit and auto gates grants of the run (git-ignored)
├── typed/               typed-prompt stamps, one per session (git-ignored)
├── st-gates.json        auto gates stops you set by hand (git-ignored)
└── weather.json         Token Weather growth and compact point (git-ignored)
specs/NNN-feature/       spec, plan, research, research/, data model, contracts, quickstart, tasks, checklists/, changes/, advisor.md
AGENTS.md, CLAUDE.md     point every tool at the constitution
```

Templates and scripts stay in the plugin. A file in `.stratum/templates/` overrides the plugin's
copy for that project only: to change a template, copy `<name>.md` from the plugin's `templates/` folder there and edit the copy. `scripts/st-lock.sh` runs tests marked `[lock]` one at a time per repo; it is not checked on Windows.

## Harness diagram

[![Stratum workflow architecture showing how a task moves through the Quick, Fast, Full or Design lane, and how a branch reaches main](docs/workflow-architecture.svg)](docs/workflow-architecture.svg)

[docs/harness/atlas/atlas.html](docs/harness/atlas/atlas.html) is the system atlas: one page that
shows the harness a few parts at a time. Hover a part to read it, click to pin it, and go inside
for its steps. It is for people. To open it on your machine, run
`xdg-open docs/harness/atlas/atlas.html`, or run
`python3 -m http.server 8765 -d docs/harness/atlas` and open `http://localhost:8765/atlas.html`.
`docs/harness/atlas/SYSTEM.md` is the same content as text.

To change the atlas, edit `docs/harness/atlas/data.mjs` and rebuild from the repo root:

```bash
t=$(mktemp -d) && cp ~/.claude/skills/system-atlas/assets/build.mjs ~/.claude/skills/system-atlas/assets/template.html docs/harness/atlas/data.mjs "$t" && node "$t/build.mjs" && cp "$t/atlas.html" "$t/SYSTEM.md" docs/harness/atlas/ && rm -rf "$t"
```

The rebuild needs the system-atlas skill at `~/.claude/skills/system-atlas`. To read the atlas,
you do not need the skill.

The LikeC4 model is the detailed, checked model for the LLM.
[docs/harness/README.md](docs/harness/README.md) shows the harness in 15 views: the Full, Fast,
Quick and Design lanes step by step with their gates, the agents, the harness (hooks by event,
statusline, advisors), and the data flow between files. The Full and Design lanes each have an
overview, and in the VS Code LikeC4 preview a click on a phase or mode step opens its own view.
GitHub shows all 15 views on the page, with no clicks. A LikeC4 model in `docs/harness/` makes
the page.

To edit, change `docs/harness/model/*.c4` for elements and links, and `docs/harness/views/*.c4`
for views. A drag in the VS Code LikeC4 preview saves the layout to `docs/harness/.likec4/`.

The commands need Node 22.22.3 or later. To check and rebuild:

```bash
npx -y likec4@1.60.0 validate docs/harness
bash tests/test_harness_model.sh
npx -y likec4@1.60.0 export markdown docs/harness
```

Commit the new page with the model change.

To let Claude Code query the model, add the MCP server once per machine:

```bash
claude mcp add --scope user likec4 -- npx -y @likec4/mcp@1.60.0
```

User scope starts this server in every project you open, not only this repo. An LLM can also
read the `.c4` text, or run `npx -y likec4@1.60.0 export json docs/harness`.

## Built in

- **Advisor.** Codex (OpenAI's `codex` CLI), a model from another vendor, and `/advisor` if you set one, review four points in the Full lane: the plan before the Plan gate, a test still red after two tries, each story's small decisions, and the diff at the end of Build. At the plan point Codex only advises on a simpler or better approach and does not validate the plan (`st-inspect` does that). In mode `auto` the risk level picks Codex, `/advisor`, both or none at each point. The whole Fast lane uses `/advisor` if you set one. The Quick lane has no advisor.
  The orchestrator starts `scripts/st-advisor.sh watch`, runs `scripts/st-advisor.sh` in the background, and waits for the answer. Codex only reviews: it never builds or fixes.
  It answers `APPROVED`, `REVISE` (findings, checked against the source like any finding; one more run only when a CRITICAL or HIGH fix changed the plan, two rounds at most, except in the st-pr loop, which has its own limit), or `BLOCKED` (the orchestrator stops and asks you; the st-pr loop first runs the review one more time, but asks at once when the block names changed files).
  A failed, empty, malformed or late answer is `BLOCKED`, never approval. Late means 540 seconds, and only in the background (headless) run.
  Each run appends the point, a SHA256 of the input, the verdict and the findings to `specs/<feature>/advisor.md`. A record made from a Codex answer ends with `session: <id>`, the reviewer's Codex session, when the run gave its id. An approval of a plan that changed since then is stale.
  The `review` point, run by `/stratum:st-advisor`, reviews finished work with no spec folder: the range from a base to HEAD, and a plan file if you name one. Its headless limit is 1800 seconds (lane points keep 540). It records to `<main checkout>/.stratum/advisor/branch/<branch>.md`, with `%` as `%25` and `/` as `%2F` in the branch name. What leaves the machine: the whole range (its diff leaves out `specs/*/advisor.md`) and the plan file go to OpenAI. In the PR form (`#<n>`) CodeRabbit also gets the PR diff. The plain form never runs CodeRabbit. The `st-pr` loop sends the PR's diff and the brief to OpenAI at each review, and the diff to CodeRabbit one time. A CodeRabbit run that gave no review is tried again at the next review. With no `codex` or with mode `off`, `st-review` takes the place of Codex in that loop and nothing goes to OpenAI.
  What leaves the machine: each call sends the prompt and the files Codex reads to OpenAI, on your Codex login and quota (about 37,000 tokens per plan review). At the plan point the prompt names the plan files and Codex reads them; at the test point it holds the task text, the test path and both failure outputs. At the diff point Codex reads the diff since the last review, and at the decisions and round points the prompt holds the list or the views text. A plan or change round also names that point's files, and Codex reads them. At the change point (Fast lane, before its gate) the prompt names the spec and the change plan, and Codex reads them.
  The prompt tells Codex to stay inside the named inputs, never open env or secret files, and never quote a secret value. The sandbox does not block reads.
  Whether Codex's own shell sees your environment variables is not checked.
  `.stratum/advisor.json` sets the mode. `{"mode": "auto"}` (the default when the file has no `mode`): the risk level picks the advisors at each point. The others are `{"mode": "codex"}`, `{"mode": "both"}` (Codex, then `/advisor` if you set one), or `{"mode": "off"}`. `"mode": "off"` is the off switch: nothing goes to OpenAI.
  A worktree with no file reads the main checkout's file. With no file in either, the point prints `no advisor: mode not set. Write .stratum/advisor.json with "mode": "auto", "codex", "both" or "off".` and the lane stops to ask you the mode, then writes it to the main checkout. `st-init` writes the file for new projects.
  With no `codex` on PATH you get one line, `no advisor: codex not found`, and the flow runs as before, with `/advisor` if you set one.
  Optional `model` and `effort` keys in the same file pick the Codex model and reasoning effort, for example `{"mode": "codex", "model": "gpt-6-astra", "effort": "high"}`. Without them Codex uses its own default.
  Run `/stratum:st-model advisor` to see the mode, the model and the effort, and `/stratum:st-model advisor mode <mode>`, `model <name>`, `effort <level>` or `default` to set them. It checks each value with the rules of `scripts/st-advisor.sh` and never writes a file that a point would block. It does not commit: commit `.stratum/advisor.json` to share it.
  Inside herdr, Codex runs as the agent `st-codex-<workspace label>` (in a worker, `st-codex-worker-<id>`, in the worker's own workspace) in a `Codex` tab of your workspace, one per workspace, with your own Codex setup: your Codex home, config, login, history, skills, trust and approvals. You can watch each review there and use the tab yourself between points. Review prompts and the files Codex reads land in your own Codex history.
  A point never types into the tab while your own turn runs, and never closes it. When `model` or `effort` in `.stratum/advisor.json` changed, the point prints a line: close the tab to apply the new values.
  Each review is a new agent, never a resumed one, and its request holds no earlier findings or verdicts. A talk round is the one exception: it carries the views of its own talk. CodeRabbit reads the whole diff, so it also sees each `specs/*/advisor.md` that the branch commits. In a tab that is already open, Stratum sends `/clear` before each point and talk round: your own chat leaves the screen and stays in your Codex history. When the input box holds text that you did not send, Stratum types nothing there and the point runs headless. When the session log shows that the review landed in an old chat, Stratum drops that answer and runs the point again headless.
  A review in the tab has no time limit. It ends early only when the tab ends (you close it or Codex exits): the point is then `BLOCKED`, and it does not run the review in the background. Press Esc in the tab to stop a hung review.
  Each review in the tab compares HEAD and the changed and untracked files before and after the turn. Any difference ends the point `BLOCKED` with the files named. Nothing is reverted.
  The last line of each Codex point says where Codex ran: `codex: tab st-codex-<workspace label>` (`codex: tab st-codex-worker-<id>` in a worker) or `codex: headless (<reason>)`. When that name is live in another workspace or folder (two workspaces with the same label, or a worktree in the same workspace), the point runs in the background and says so.
  Stratum no longer uses `~/.local/state/stratum/codex-home`. You may delete that folder. Close any old `st-codex-<feature>` Codex tab yourself: points no longer use or close it.
  The background call runs with `--ignore-user-config`: neither `~/.codex/config.toml` nor a project `.codex/config.toml` is read, so no MCP server, hook or notify command from them runs during a review, and the model and effort come only from this file. Your Codex login works as before.
- **Git guard.** It refuses or asks you when an agent stages everything, skips your git hooks, pushes to main or force pushes, and it checks each commit. It has two parts: a list of rules, and a small hook for commits.

  **The rules.** Claude Code's own permission rules stop the risky git commands. The list is `templates/git-rules.json`. `/stratum:st-init` and `/stratum:st-update` show it to you and add it with `scripts/st-rules.py`, only after your OK.

  Refused:
  - `git add -A`, `git add --all` and `git add .`
  - `--no-verify`, `git commit -n` and `git -c core.hooksPath=...`
  - The delete of a remote branch, also with `--mirror` or `--prune`. You delete remote branches yourself.

  Asks you first, also in auto mode:
  - A force push: `--force`, `--force-with-lease`, `-f` or `+branch`
  - A push to `main`, `master` or the default branch of `origin`
  - A push that names no branch: `git push`, `git push origin` or another remote alone, `git push origin HEAD` (also with a branch behind it), `--all`, `--tags`, a branch name from a variable or `$(...)`, or a version tag such as `v1.0.0`

  A push that names a feature branch, such as `git push -u origin my-feature`, runs with no question from Stratum.

  You pick where the rules go: `.claude/settings.json` (the whole team, through git), or `.claude/settings.local.json` of the main checkout (only this machine: all its worktrees, and sessions that start in a subfolder). Old, stricter values that you keep go into the local file in both cases, because they held on each branch. Rules that you put in your user settings count too. Stratum never writes them there. While rules are missing, Claude tells you at each session start which command adds them.

  **The commit hook.** `hooks/st-git-guard.py` looks only at commits:
  - The setting `commit`: `auto` runs, `ask` asks you and shows the staged files, `deny` refuses. It comes from `.stratum/git-guard.json`, else from the plugin option in `/config` or `/plugin config` (global to the machine), else it is `ask`. Plugin options other than commit have no effect, and old settings in `.stratum/git-guard.json` have none either: `/stratum:st-update` asks if you want to keep the stricter ones as rules.
  - The setting of the project where the session runs counts for each commit of that session, also for a commit in another repo. The folder where the session starts counts: a session that starts in a linked worktree does not read the main checkout's git-guard.json.
  - A message with a `Co-Authored-By:` line or a "Generated with Claude" line is refused.
  - A commit with a heredoc, a backtick, `$(...)`, `<(...)`, a backslash line break or an open quote is refused, because the hook cannot check it. The agent writes it again with `git commit -m '...'`. You get no question.
  - A commit from a Stratum agent other than `st-git` (`/stratum:st-git`) is refused, in each repo. In the lanes the main session commits, and the subagent of a `[P]` task commits its own task in its worktree.
  - In a worker, a commit asks when the folder of the call is not in its own checkout, or when another branch than its own is checked out there. It also asks when the call has a `cd` in it (only `cd <the same folder>` does not count, when its path has no space and no other special character such as `(`), a `checkout` (also `gh pr checkout`), an option in front of the git command (`git -C <another folder>`, `git -c`), or a git command that is not one of `add`, `commit`, `diff`, `log`, `mv`, `push`, `restore`, `rev-parse`, `rm`, `show` and `status`, because the commit can then go to another folder or branch.
  - `git commit --amend` gets the same checks as each other commit.

  A project with the empty, committed file `.stratum/commit-standard` also gets its commit subjects checked: the guard denies a `git commit -m` subject that is not `type(scope): what` (`agents/st-git.md` step 6). `st-init` asks whether to write it (default no). Delete the file to turn the check off.

  When Claude changes `.stratum/git-guard.json` with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) in a normal session, you are asked first. This question does not come for a Bash command, also when it writes the file.

  **When an agent pushes.** Its instructions allow three cases: to open the PR after your Approve at the `/stratum:st-pr` gate, for the fixes of that open PR, and when you ask. No rule checks this, because a rule cannot see if a PR exists.

  **All other git commands.** Auto mode judges them, and it can miss one: `git reset --hard`, `git clean`, `git checkout .`, a delete of a local branch or a worktree, `git rebase`, `git config`, `git remote` and the like. In Manual mode, the normal permission question of Claude Code comes. In bypass mode, nothing stops them.

  Known gaps: the rules compare the text of a command, so they stop mistakes. They are no security wall.
  - **Other spellings.** These get past the rules: a path such as `/usr/bin/git push`, `bash -c '...'`, a script file, options that are shortened or grouped (`--no-verif`, `git commit -qnm`, `git push -qf`, `git add -vA`), a push with only a rare option (`git push --porcelain`), a push to a URL with no branch, a push of `'refs/heads/*'`, `git add ./`, `git add *`, `git add :/` and `git am -n`.
  - **Where a push goes.** Only a tag that starts with `v` and has a dot asks. `1.0.0`, `v2` and `release-5` look like a branch and run. The rules do not see a git config that sends a branch to `main`, a default branch with another name while `origin/HEAD` is not set, or, from another checkout, a remote that only one worktree has. A push with no branch to a remote that was added or renamed after the rules were written (`git push backup`) runs with no question: run `/stratum:st-update` after such a change. The next session start says that rules are missing. In a repo in which each git call fails, for example with a broken `.git/config`, the check says nothing, but a push cannot run there either.
  - **Stopped by mistake.** A push asks when the branch name looks like a default branch (`add-domain`), a tag (`v2.1-fix`, `prefs/tags/editor`) or `HEAD` (`@team/feature`), or is the name of a second remote. It asks too with `--follow-tags`, when an option stands behind the remote (`git push origin -u my-feature`) or an option value ends in `main` (`-o target=main`). A commit is refused when its message has ` --no-verify`, ` -n ` or ` -c core.hooksPath` in it, or ends in ` -n`. A search for these words is refused too (`git grep -- '--no-verify'`), and so is a commit with an apostrophe in a comment behind it (`# don't`). In a project that keeps `clean` as a rule, a dry run with an `f` in its path is stopped too (`git clean -n docs/file.md`). Text that names `git commit` can count as a commit when it stands in a `"$(...)"` that has quotes, an apostrophe or a single bracket such as `1)` in its text (a PR text in a heredoc: use `--body-file`), or in a heredoc whose first line also starts a shell (`cat > notes.md <<'EOF' && bash check.sh`). With `git -C` or `git -c` in front, `git -C <folder> stash push` asks, and words in a message such as "push to main" can trigger a rule: run git from the folder.
  - **Commits that the hook does not see.** The hook finds the usual ways to write `git commit`, not all of them. Examples of what it misses: a commit behind a program that starts it, such as `bash -c`, `sudo`, `xargs`, `uv run` or `eval`; in a script; after a redirect; after an option of `env`, `nice`, `time` or `timeout`, or after `env` with a whole `'NAME=value'` in quotes that has a space, a `$` or another special character in it; with a name that is put together, such as `$g commit`; in a `case` inside `"$(...)"`; with `--namespace x`; with `git -C $(...)` without quotes when a space is in it; and when a quote mark hides it: after a heredoc that starts with `<<\EOF`, after a comment right behind `(`, `|` or `&`, or after a `"$(...)"` that has quotes and brackets in its text. The hook reads the name of a variable, not its value: an AI line in `git commit -m "$MSG"` is not seen, and with `.stratum/commit-standard` such a commit is refused. The hook also misses an AI line in a `-F <file>` message or from `git -c trailer.*`, and one with a redirect right in front of its text (`-m 2>/dev/null '...'`) or behind `>| <file>`. When `python3` is missing, or the hook stops early or takes more than 10 seconds, the commit runs with no check.
  - **Whose setting counts.** The folder where the session starts, also for a commit in another project, and after `/cd`. The list of staged files is also that of the session's folder, not of the repo that `git -C <other> commit` names. The question names the folder. Old, stricter settings are read only from the main checkout's `.stratum`: those of a Stratum project in a subfolder of a repo, or beside a bare repo in a folder named `.git`, are not named at the session start. In a session in a subfolder it can take two starts until each rule is there: each start line names the next command.
  - **Rules that do not load or do not stay.** An agent can edit the settings file that holds the rules: auto mode judges that, and bypass mode allows it. The local file reaches no worktree when the repo is your home folder, when another user owns it, or on Windows. Managed settings can turn project rules off, and cloud sessions with several repos do not read them. When git tracks `.claude/settings.local.json`, the rules of "only this machine" show there as a change, and Stratum never commits that file. A settings file with the git flag `assume-unchanged` counts as one with no open change.

- **Commit grant and auto gates.** Two run grants, written to `.stratum/st-grant.json` by a Stratum hook only from words you type. Three ways to grant: end a typed `/stratum:st`, `/stratum:st-full`, `/stratum:st-fast` or `/stratum:st-define` line with `auto gates`, `commit auto` or both; answer the build gate (Inspect "OK to build?", the Fast change-plan gate) with `yes, commit auto`, which grants the commit only; or answer the Define grill's last question with `auto gates`, `commit auto` or `auto gates commit auto`. A plain `yes`, a Skill call, a subagent report, another session's message, a wakeup and `/stratum:st-quick` grant nothing. The hook says `Stratum: grant written: <names>.` Only Stratum hooks and you write the three `st-*.json` files.
  The commit grant lets a commit run with no prompt in commit mode `ask` (`deny` stays `deny`), in this session, this run and its feature. It never applies in the Quick lane or on the default branch: `main`, `master` and the branch `origin/HEAD` points to. It does not apply either to a call that has a `cd` to another folder in it, or a git command such as `git -C`, `switch` or `branch`, because that commit can go to another folder or branch: that one asks. The worker rule above has the list of commands that do not ask. It ends when the build ends (`Build done.` or phase `close`).
  Auto gates pass the Fast plan gate, each Plan choice and the Inspect gate on the recommended option after the advisor review, and write each choice to `decisions.md`. The Define grill and the spec gate still stop. Floor stops, always: the advisor says BLOCKED, says to stop, names a HIGH or CRITICAL issue, or gives no review; a HIGH or CRITICAL finding is open; the Inspect verdict is BLOCKED; the next step needs a push, a PR merge, a delete, an outside audience, a new dependency, a release (other people can get a new version: publish, tag, deploy), or a change to access (who can sign in, or who can read or change data), secrets (a key, a password, a token) or money (something that charges or pays). No setting turns a floor stop off, also not `risk-high`. No record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
  Both grants end at `Phase: done`, a refused gate, a new typed lane command, a lane or feature change, and the session end, resume or clear.
  `.stratum/st-gates.json`, which you edit by hand, sets the user stops: `{ "risk-high": true, "move-up": true }`. `risk-high` stops every gate of a `risk: high` run, and `move-up` stops at a lane move-up. Only the value `false` turns a stop off; a missing key or a missing or broken file leaves it on. With move-up off, the run moves up without asking, and the new lane starts with no grant.
  At an open gate, only "yes" or "yes, commit auto" keeps the grants: any other answer, an option code or a question ends them.
  Limits: the Bash write lock on the grant, gates and typed-stamp files matches text, so a path built at run time passes. Keys sent into the main session's pane (for example a `herdr send-keys` that an agent runs) read as typed and can grant. The typed stamp comes from the plugin module API, which is early access: if it changes, no grant is made. If you leave a build with no gate open, the commit grant stays on until your next typed lane command, a lane change or the session end.
- **Decision records.** Each time you answer a question that had a recommended option, the session writes one private note: the time, the repo, the question, the options, the recommended option, your answer, if you agreed, who answered, if it asked you why, and your reason when you gave one. You see only the tool row of the command. When you go another way, the reply asks one time, in one line, why not the recommended option. You can skip it, and the work does not wait.
  The question stops for good at 30 working days, 60 reasons or 10 skips in a row, counted for you over all repos. The records go on. `/stratum:st-model why` shows the setting and the count. `/stratum:st-model why off` turns the question off and `why on` turns it on. `why days <n>`, `why reasons <n>` and `why skips <n>` change a limit, and `why default` goes back to the defaults.
  The records are in `~/.claude/stratum`: one file `records-<host name>.jsonl` for each machine, and the setting in `why.json`. The folder ignores itself in git, only your account can read it, and no part of Stratum sends it anywhere. Your reason never goes into a project, unless you ask for that.
  To delete the records, run `rm ~/.claude/stratum/records-*.jsonl` on each machine. The count then starts at zero, so the question can come again. When you delete the whole folder, the setting is back at the defaults too, also an `off`.
  Limits: the session writes the note, so it can miss an answer. Keys that a tool sends into the pane count as yours. A session that starts in a subfolder of the project can miss them all. The words also stay in the transcript of Claude Code, like all you type.
- **Worker guard.** `st-worker` writes the worker's guard file with `commit: auto` and its
  branch. A commit runs without a question only while that branch is checked out in the worker's
  folder. `st-worker.sh close` deletes the file, and refuses while the branch has an open PR.
  A push of the worker's own branch runs with no question. A branch name that a git rule matches, such as `add-domain`, still asks, and Claude Code's own permission check still judges the push. The worker's brief lets it push only when its task says to run `/stratum:st-pr`.
  Each worker's worktree folder and branch get the same name: `<project>-<issue>` (for example `stratum-94`), `<project>-<issue>_<task id>` for one task, or `<project>-<env>-<issue>` when the project's naming rule has an env part; with no issue the task words take the issue's place. `start` also writes `.stratum/worker` with the worker id: the worker checks use it, and `close` deletes it last.
- **Worker setup.** Put what a new worker worktree needs (installs, local hook copies, env links)
  in `.stratum/worker-setup.sh` in the main checkout. You write it, Stratum never does.
  `st-worker.sh start` runs it as `bash <main checkout>/.stratum/worker-setup.sh <main checkout>`
  inside the new worktree, after the worktree is made and before `claude` starts there, and shows
  its output. If it exits non-zero, `start` stops and starts no `claude`. On a saved machine it
  runs that machine's own file. It runs with no prompt of its own, so read it before you add it.
- **Autonomous build mode.** In autonomous build mode a worker's permission prompt goes to the orchestrator, which approves only the worker's test command, an edit inside the worker's worktree, or a commit of the task's own files on the worker's own branch with no `--amend` and no `--no-verify`, one time. A lint is approved only as a part of the test command. Never put `st-worker.sh` on a permission allow list: each `approve` call names the full command it approves, and your permission check must see it. The hook acts only while autonomous build mode is on for the orchestrator's session (the main checkout's `.stratum/autonomous/` folder holds an entry named with the session id in the worker's session file). It sends a Bash command that is not a commit only when the command is the worker's test command word for word, or that command in the test lock form `bash <plugin root>/scripts/st-lock.sh -- bash -c '<test command>'`, with each `'` in the test command written as `'\''`. The test command is the `--test` of `st-worker.sh start`, `adopt` or the latest `followup`, stored in the worker's `.stratum/approve/test`. The hook gives no answer to any other command, so its prompt goes to you, and `st-worker.sh answer` sends no one-time yes on a permission dialog of a worker in autonomous build mode. The dialog also shows in the worker pane while the orchestrator decides, and a key there answers it at once: Enter means Yes, because Yes is already selected, and a later answer from the hook changes nothing (seen with Claude Code 2.1.354). For a commit it checks that each part of the command starts with `git add` or `git commit`, the branch is the worker's, every staged file is one the task owns, and there is no `--amend`, no `--no-verify` and no option it does not know. A commit on the worker's own branch runs with no prompt (`commit: auto`), so it is checked at the review, not here. In a worker session, a check before every Bash command, Edit, Write, Read, Grep and Glob blocks any that touches `.stratum/approve/`, `.stratum/autonomous` or `.stratum/worker` (for Bash, also a command that names `.stratum` and `approve`, `autonomous` or `worker` in separate words or by a glob or brace, any command that names `.stratum` and holds `$'`, and a path that leads there through a symlink or from the current folder), and any Bash command that runs `st-worker.sh` with `approve`, `pass`, `autonomous-on`, `autonomous-off`, `wait`, `start`, `resend`, `followup`, `watch` or `adopt`. It also blocks an Edit, Write, MultiEdit or NotebookEdit of `.stratum/git-guard.json`, and a Bash command that names that file unless each of its commands is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`) with no redirect other than to `/dev/null`. Workers run as the same OS user as you, so this is a guard against mistakes and simple prompt injection, not a wall: a worker that works around it on purpose, for example by building that path at run time, is not stopped. The check on the stored test command in `.stratum/approve/test` is a text check too. Shell tricks get past it and can change the file, for example: a path built at run time (a variable or command output), an escape code that spells `.stratum` (`$'\x2estratum'/approve/test`), a brace split inside a name (`.stratum/a{p,}prove/test`), an interpreter (`python3 -c`), a glob after a `cd` (`cd .stratum && echo x > */test`), a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder (`mv .stratum d`, then a write to `d/approve/test`, then `mv d .stratum`). Such a command is not the test command, so its prompt goes to you, unless Claude Code runs it with no prompt (an allow rule or the worker's own classifier). The second check is the monitor: it compares each request with the test command in its own brief, not with the stored file. Only OS isolation (a sandbox) is a real wall. A write outside the worker's worktree still prompts and goes to the user.
- **PR flow.** Every merge into main goes through its GitHub PR, never a local merge. The
  session that works a branch opens its own PR with `st-pr` and stays open until it is merged.
  The order: draft, CI, ready, review and fix, "safe to merge", watch.
  A failed check that the PR causes is fixed first. Then the PR is marked ready, and Codex and CodeRabbit review it. The loop checks each finding against the code, fixes each real CRITICAL and HIGH one and each smaller one that is worth a fix, and Codex reviews again until a review is clean.
  The loop counts the reviews and the CI fixes of each PR, and asks you at the limit in `.stratum/review-limit` (default 5). Change it with `/stratum:st-model reviews <n>`.
  "Safe to merge" means that a clean review covers the head commit, its checks and the project's tests passed, and GitHub shows no conflict. In a project with no tests, the loop asks you one time whether to go on, and the report says that there are none.
  The watch runs while the session is open. It fixes failed checks, conflicts with the base, and real problems in comments from you or CodeRabbit. It only shows comments from others. A new `st-pr` run starts it again.
  Nothing merges before you test it. The loop never merges. An Approve at the `st-pr` gate counts as "push", also for the fix pushes of its loop. A worker
  whose branch goes to main opens its own PR.
- **Model overrides.** `.stratum/models.json` maps an agent name to an optional `model` and
  `effort`, for example `{ "st-close": { "model": "haiku", "effort": "xhigh" } }`. Agents:
  `st-build`, `st-close`, `st-design`, `st-fast`, `st-git`, `st-impeccable`, `st-inspect`, `st-monitor`,
  `st-plan`, `st-ponytail-audit`, `st-ponytail-debt`, `st-quick`, `st-research`, `st-review`, `st-test`, `st-triage`. Models:
  `sonnet`, `opus`, `haiku`, `fable`. Efforts: `low`, `medium`, `high`, `xhigh`, `max`. With no file, each agent keeps its default. `st-init` writes the file only when you ask for a change, starting from `templates/models.json`:
  `st-build`, `st-quick`, `st-plan`, `st-fast` on opus with effort high, and
  `st-close`, `st-git`, `st-test` on haiku with effort xhigh.
  `st-inspect` and `st-review` have no entry and keep the plugin default.
  `st-design`, `st-impeccable`, `st-monitor`, `st-ponytail-audit`, `st-ponytail-debt`, `st-research` and `st-triage` have no entry either. A hook applies
  the file each time a Stratum agent starts, so the next start picks up an edit. Bad JSON, a top level
  that is not an object, or a bad entry for the agent that starts blocks that start with a message that
  names the problem. A bad entry for another agent only shows a warning, and the start goes on.
  Only Stratum agents are affected.
  `CLAUDE_CODE_EFFORT_LEVEL` beats the file's effort.
  The per-call `effort` needs Claude Code 2.1.292 or later. On an older client, remove the
  `effort` keys from the file.
  A linked worktree has no `models.json`: it is git-ignored and `scripts/st-worktree.sh` does not
  link it, so agents there use the plugin defaults. The exception is a
  worker worktree from `st-worker.sh start`: it gets a copy of the main checkout's file (on a saved
  machine, that machine's), made once at start, so a later edit does not reach a worker that already
  started. No copy is made when the main checkout has no file or the worktree already has one.
  To change an entry, run `/stratum:st-model st-close opus`, say it in plain words ("make
  st-close use opus"), or edit the file.
- **Session handoff.** `st-handoff` writes the goal, decisions, open questions, and next step.
  Mid-session it runs in a background fork that has the whole conversation, so you keep talking.
  When you say you are done, it runs in the main session. A hook adds a facts block (branch,
  last commits, uncommitted files) at session end and before compaction. The
  next session starts by reading it and shows you a summary of at most 3 lines.
  When a command can check the next step, the handoff also holds a goal condition, unless that step
  waits for your decision or needs a push, a merge or a delete. To start it, type `/goal ` by hand
  and paste the condition.
- **Background audits.** Say "run st-ponytail-audit in the background" (or st-ponytail-debt, an
  st-impeccable audit, or st-review). The agent of the same name runs it read-only while you keep talking,
  and its report comes back. Any other skill runs only in the main session.
- **Phase tracking.** A hook sets `phase` and `lane` in `.stratum/state.json` when a phase skill,
  `st-fast`, `st-quick`, `st-full` or `st-design` starts, whether you type `/stratum:st-plan` or the
  orchestrator starts it. A phase out of order gets one
  warning, then runs.
- **Who is speaking.** Each reply starts with a label: `[Full lane | Plan]`, `[Fast lane]`,
  `[Quick lane]` or `[Design lane]` while a lane runs, `[st-build]` or `[st-worker]` while one runs with no lane,
  `[st-<name>]` on the reply to a typed Stratum skill (not to the mode and settings skills `st-ponytail`,
  `st-ponytail-help`, `st-shape`, `st-theme` and `st-model`), else `[Orchestrator]`. The phase hook adds the label from
  `state.json`; the `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit, and the `st-quick` skill (Quick lane) does it after its check and commit pass. The `[Design lane]` label stays until another lane starts, or until `st-build` or `st-worker` runs. After you upgrade, a project whose
  last feature is finished may still show its old phase: set `phase` to `done` once. Each Agent call is named with only its
  task, like `US1 review`, and each agent's report starts with its tag, like
  `[st-build]`.
- **Verify in one call.** After a subagent builds, the orchestrator runs
  `scripts/st-verify.sh '<test command>' <files>`. It re-runs the test and checks the listed files
  (new ones too) for added comment lines, and prints one `ok` or `FAIL` line, so each check is one short call.
- **Statusline.** A powerline in two lines. Line 1: `Stratum`, project path, and session length on
  the left, git branch on the right. Line 2: model with its thinking level, and ponytail on the left,
  the `commit` option on the right. Each line fits the terminal width: the path becomes the folder name, other segments
  get shorter, then drop. The branch and the `commit` option always stay. See
  [Statusline colors](#statusline-colors).
- **Token Weather.** A context forecast as the statusline's third line, from ☀ Clear to ↯ Compact
  soon, with a fill bar and tokens used on the left and the turns left before auto-compaction on
  the right: `☂ Showers ━━━━━━━━━━━━──────── 600k/1M            about 4 turns left`.
- **Parallel sessions.** `scripts/st-worktree.sh <branch> <name>` makes a sibling worktree that
  shares this project's local settings and Claude memory. When the branch
  is merged and its session is finished, the orchestrator removes the worktree and the local
  branch. All others stay until you delete them.

## Statusline colors

The defaults are in `statusline/powerline.json` (rose-pine). To change them for one project,
create `.stratum/powerline.json`. Its keys merge over the defaults. Git ignores it, so each person
keeps their own look.

Pick a theme: `rose-pine`, `nord`, `tokyo-night`, `gruvbox`, `dark`, or `light`. All segments
and the Token Weather line follow it. Pick a shape: `arrow` (default), `rounded`, `slanted`, `blocks`, or `flat` (colored
text, no backgrounds). `arrow`, `rounded`, and `slanted` need a Nerd Font.
`/stratum:st-shape <shape>` and `/stratum:st-theme <theme>` set them for you.

Claude Code draws the statusline a few columns narrower than the terminal and cuts what does not
fit with `…`. Each line leaves `reserve` columns free (default 8). If the right side is still cut,
raise it: `{ "reserve": 10 }`.

To hide the Token Weather line, set `{ "weather": false }`.

The `Stratum` label starts with a Nerd Font layers icon (󰌨). Set `"logo"` to another character, or
to `""` for none. The font itself comes from your terminal settings.

```json
{ "theme": "nord", "shape": "rounded" }
```

Or set your own colors. Keys you leave out keep the rose-pine color.

```json
{
  "theme": "custom",
  "colors": {
    "custom": {
      "git": { "bg": "#1f1d2e", "fg": "#9ccfd8" },
      "ponytail": { "bg": "#2a273f", "fg": "#eb6f92" },
      "stratum": { "bg": "#191724", "fg": "#ebbcba" },
      "commit": { "bg": "#1f1d2e", "auto": "#9ccfd8", "ask": "#f6c177", "deny": "#eb6f92" }
    }
  }
}
```

Other keys: `directory` (project folder), `model`, and `metrics` (session length). The `stratum`
label uses the `model` colors unless you set it. Other color options from the
[claude-powerline docs](https://github.com/Owloops/claude-powerline) also work here.

## Duplicate installs

If ponytail, impeccable, ui-ux-pro-max, graphify's skill, grilling, hallmark, or emilkowalski/skills are also installed globally,
their hooks or skills can run twice. `st-init` turns off a global ponytail or Token Weather plugin
in the project's `.claude/settings.json`. `st-status` lists the rest. Turn the global ones off for
projects that use Stratum.

## Maintaining the forks

Stratum owns modified copies of its sources. `vendor.lock` pins each upstream commit. Once a
month, run `/stratum:st-sync` in this repo: it lists upstream changes since the pin, drafts the
ports, and waits for review before updating `vendor.lock`.

## Tests

```bash
python3 tests/test_git_guard.py
python3 tests/test_git_rules.py
python3 tests/test_model_hook.py
python3 tests/test_phase_hook.py
python3 tests/test_approve_hook.py
python3 tests/test_decisions.py
python3 tests/test_upstream_text_yaml.py
python3 tests/test_ci_split.py
bash tests/test_advisor.sh
bash tests/test_advisor_config.sh
bash tests/test_design_check.sh
bash tests/test_design_lane.sh
bash tests/test_figcraft.sh
bash tests/test_model_files.sh
bash tests/test_herdr_workspace.sh
bash tests/test_inspect.sh
bash tests/test_on_demand.sh
bash tests/test_pr_skill.sh
bash tests/test_pr_loop.sh
bash tests/test_pr_watch.sh
bash tests/test_pr_loop_rules.sh
bash tests/test_decision_rules.sh
bash tests/test_session_hooks.sh
bash tests/test_shortcuts.sh
bash tests/test_state.sh
bash tests/test_st_worker.sh
bash tests/test_st_worktree.sh
bash tests/test_statusline.sh
bash tests/test_verify.sh
bash tests/test_prereq.sh
bash tests/test_lane_steps.sh
bash tests/test_advisor_waive.sh
bash tests/test_advisor_rules.sh
bash tests/test_test_scope.sh
bash tests/test_lock.sh
bash tests/test_lock_rules.sh
bash tests/test_advisor_matrix.sh
bash tests/test_codex_agent.sh
bash tests/test_plan_rules.sh
bash tests/test_screen_rules.sh
bash tests/test_triage_rules.sh
bash tests/test_research.sh
bash tests/test_no_frontend_design.sh
bash tests/test_risk_rules.sh
bash tests/test_worker_rules.sh
bash tests/test_local_files.sh
bash tests/test_st_update.sh
bash tests/test_update_rules.sh
bash tests/test_update_items.sh
bash tests/test_harness_model.sh
bash tests/test_shell_writes.sh
bash tests/test_goal_check.sh
bash tests/test_pin_unique.sh
node tests/test_token_weather.mjs
node tests/test_typed_module.mjs
node tests/test_pr_workflow.mjs
node tests/test_live_browser.mjs
claude plugin validate .claude-plugin/plugin.json
```

## Credits and license

Stratum is MIT licensed. It contains modified copies of GitHub Spec Kit, vibecode-pro-max-kit,
ponytail, mattpocock/skills, ui-ux-pro-max, impeccable, graphify's skill, Token
Weather, hallmark, emilkowalski/skills, the theme colors of claude-powerline, and a page built from the system-atlas
skill, each under its own MIT or Apache-2.0 license.
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `licenses/`.
