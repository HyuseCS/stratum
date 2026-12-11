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

Then, in a new session in your project:

```text
/stratum:st-init
```

`st-init` creates the project's `.stratum/` files and `specs/`,
asks for the git guard modes and any model overrides, asks for the advisor mode, grills you for the project's rules (the
constitution), writes the `AGENTS.md` and `CLAUDE.md` pointers, sets the statusline and asks for its
theme, shape and Token Weather line, turns off a global ponytail or Token Weather plugin for this
project, offers to upgrade graphify, installs its post-commit hook, and checks your tools.

Before you update Stratum, let running locked tests and Codex reviews finish: the old and the new test lock do not see each other.

If your install has no `st-update` yet, update it once by hand. In your project folder, run only
the command for the scope you installed with. For a personal install:

```bash
claude plugin update stratum@stratum -s local
```

For the `--scope project` install above:

```bash
claude plugin update stratum@stratum -s project
```

Then restart the session and run:

```text
/stratum:st-update
```

### Requirements

| Tool | Used for |
|------|----------|
| `git`, `python3` | git guard, model overrides hook, phase hook, statusline, handoff facts, scripts |
| `node` | ponytail hooks |
| PyYAML (`pip install pyyaml`) | the frontmatter test `tests/test_upstream_text_yaml.py` |
| `puppeteer-core` (`npm i -g puppeteer-core`), Chrome or Chromium | the Design lane's render check |
| FigCraft 0.16.0 or later with `figcraft-cli` (`/stratum:st-init` gives the install command) | optional, the Design lane's custom mode |
| `bunx` (Bun) | statusline bar (falls back to markers only) |
| `graphify` 0.9.74 or later (`uv tool install graphifyy`) | code navigation graph, Dart support |
| `gh` | optional, for `st-issues` and `st-pr` |
| `herdr` 0.9.4, `jq` | optional, for `st-herdr-workspace` and `st-worker` |
| `codex` 0.163.0 or later, logged in, and GNU `timeout` | optional, the Codex advisor |

## Use

Describe the work. Stratum picks the lane:

```text
/stratum:st add a parent notice when the bus is 10 minutes away
```

It answers with one line, for example `Lane: full, risk high (privacy and access: new notice to parents).`
Say `full`, `fast`, `quick` or `design` to override.
The line also names the risk level, which picks the advisors. Say `risk high`, `risk normal`, `risk low` or `risk none` to change it.
When the task names GitHub issues (`#51` or an issue URL), `/stratum:st` runs `st-triage` on them first. If an issue is done or not valid, it tells you and waits for your word before it picks the lane.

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
| 1 | Define | Grilling, then the spec, then clarify (if needed) and checklist | You agree the spec |
| 2 | Plan | `st-plan` writes the plan and tasks. Open decisions come to you one at a time. | You answer its open decisions |
| 3 | Inspect | `st-inspect` checks the files agree and the plan can be built | You OK the build |
| 4 | Build | Per task: failing test, build, check, commit. Per story: one `st-review` pass, design review for screens. | None unless blocked |
| 5 | Close | Fix spec drift, optional gap report, proposed lessons, shortcut list | Push only when you say "push" |

**Fast lane:** a short change plan in `specs/<feature>/changes/`, your OK, test-first build,
`st-review`, commit, drift fix and shortcut list, commit docs.

**Quick lane:** one file, no gate, related tests, commit. A small fix across a few files goes to `st-build` in brief mode. It moves up a lane if it needs a change plan.

**Design lane:** a new look or a new page or screen. New look: a grill for the design file, one reference screen, its checks, your yes. Autonomous: the page in the existing look, checked, then your OK. Custom: you change the design by hand in FigCraft, then the screen is built from it, checked, then your yes.
In the Full lane, a task that makes a new screen goes to the Design lane (`st-design`) in the mode you pick at Plan: autonomous, new look or custom.
In a monorepo, custom design screens of an app that are still in `design/app.figcraft` stay there until `/stratum:st-update` moves them into the app's own saved design.

**Build with workers:** say `build with workers`, or name a machine ("US2 on the laptop"). Build sends each phase's `[P]` tasks to `st-worker`, one worker per task.

**Autonomous mode:** run `/stratum:st-autonomous on` to turn on autonomous build mode for this run only, and `/stratum:st-autonomous off` to turn it off. Only you turn it on: the orchestrator, a worker or a subagent never does. It also ends by itself when the Build or worker run ends, and before the handoff. The statusline shows `autonomous` while it is on. It covers only the roster workers of this session, and it does not change the Claude Code classifier.
In normal mode the orchestrator answers a worker's permission prompt only for an action on the worker allow list, with the one-time yes. Every other prompt goes to you with the worker's workspace, tab and the exact prompt text.

**Test scope:** agents run the tests of the changed files and of the files that import them. Outside `st-pr`, the full suite runs only when you ask. At `st-pr`, CI is the check: with CI on pull requests the PR path runs no tests itself, and with none it runs the full suite once.
When a change touches shared config, test setup, a schema or migration, middleware, or a file more than 20 files import, the orchestrator asks you first: a named list of tests or the full suite.

### Skills

| Skill | What it does |
|-------|--------------|
| `st <task>` | Main entry. Picks the lane and runs it. |
| `st-full`, `st-fast`, `st-quick` | Force a lane. |
| `st-design <task>` | Design lane: design file, reference screen or new page, checked before you see it. |
| `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close` | Run or resume one Full-lane phase. |
| `st-review`, `st-test`, `st-debug`, `st-git` | Run one Build-loop agent on demand. A missing feature comes from `.stratum/state.json`, a missing range is `main..HEAD`. |
| `st-triage <issue#>...` | Check GitHub issues against the code and git history, read-only: verdict, what is built, blocker, next step. |
| `st-advisor [base \| #PR] [plan file]` | On-demand Codex review of finished work with no spec folder, from the base to HEAD. A PR gets a CodeRabbit review too. |
| `st-research <words>` | Research on demand: a scope and numbered questions, facts with cites from the code and the web, one research file. No plan or feature needed. |
| `st-herdr-workspace <folder>` | Open a project folder as a new herdr workspace with the full or basic layout, here or on a saved machine. |
| `st-worker <task>...` | Run tasks in worker sessions (a `claude` in its own herdr pane and worktree, here or on a saved machine, or headless), then review and merge their branches. |
| `st-autonomous on\|off` | Turn autonomous build mode on or off for this session. Only you start it. |
| `st-status` | Feature, phase, lane, tasks done, git guard options, next gate, missing tools, duplicate installs, days since the last upstream sync, model overrides. |
| `st-shape arrow\|rounded\|slanted\|blocks\|flat` | Set the statusline shape. |
| `st-theme <name>` | Set the color theme of the statusline and Token Weather. |
| `st-model <agent> <value>...`, `st-model advisor [<key> <value>]...` | Set an agent's model or effort for this project. Plain words work too: "make st-close use opus". With `advisor`: show or set the Codex advisor's mode, model and effort in `.stratum/advisor.json`. |
| `st-handoff` | Write the session handoff. |
| `st-init` | Set up a project. |
| `st-update [folder]` | Audit the project's Stratum files in every checkout, then update the install, statusline and harness lines after one OK. |
| `st-template <name>` | Copy a template into the project to edit it. |
| `st-constitution` | Amend the project rules. |
| `st-issues` | Turn tasks into GitHub issues. |
| `st-pr [base]` | Open a draft PR from git facts and the spec; ready when CI passes. |
| `st-sync` | Maintainers: port upstream changes into Stratum's forks. |
| `st-grill` | Grilling interview, one question at a time. |
| `st-ui-ux`, `st-impeccable`, `st-hallmark` | Design build rules for Flutter, design review, new-look engine. `st-ui-ux` is deprecated: `st-build` loads it only for Flutter screen tasks. |
| `st-emil-design-eng`, `st-mobile-native`, `st-break-ui`, `st-pick-ui-library`, `st-animate-expo` | Screen build rules for web and React Native: UI polish, phone fixes for web apps, worst-case data, a library list (read as a file), Expo motion. |
| `st-graphify` | Build or query the code graph. |
| `st-ponytail`, `st-ponytail-review`, `-audit`, `-debt`, `-gain`, `-help` | Minimal-code mode and its reviews. |

All skills are called as `/stratum:<name>`.

### Agents

| Agent | Model | Job |
|-------|-------|-----|
| `st-plan` | Opus | Plan, research, data model, contracts, quickstart, tasks |
| `st-inspect` | Opus | Spec, plan, and tasks agree; setup, test coverage, breaking changes, security |
| `st-build` | Opus | Builds tasks or a brief; loads design rules for screens |
| `st-test` | Sonnet | Writes each test and shows it fails first |
| `st-review` | Opus | Reviews each finished story |
| `st-debug` | Opus | Takes over after 2 failed tries |
| `st-design` | Opus | Design-lane build: one screen, its component tests and the engine's checks |
| `st-fast` | Sonnet | Fast-lane change plans |
| `st-quick` | Sonnet | Quick-lane edits (one file) |
| `st-close` | Sonnet | Drift fixes, gap report, lessons, shortcut list |
| `st-git` | Sonnet | Commits each finished task, exact paths only |
| `st-impeccable` | Opus | Background impeccable audit, read-only |
| `st-ponytail-audit` | Opus | Background ponytail audit, read-only |
| `st-ponytail-debt` | Sonnet | Background ponytail debt ledger, read-only |
| `st-triage` | Opus | Checks a GitHub issue against the code and git history, read-only |
| `st-research` | Opus | Answers numbered research questions with cites and writes one research file, read-only otherwise |
| `st-monitor` | Opus | Watches one pane worker and settles its routine events; sends the rest up |

The Model column is the plugin default, and an agent keeps it unless `.stratum/models.json` changes
it. `st-init` writes that file only when you ask for a change at setup; it then starts from
`templates/models.json`, which runs `st-build`, `st-debug`, `st-quick`, `st-plan`, and `st-fast` on
Opus with effort high, and `st-close`, `st-git`, and `st-test` on Haiku with effort xhigh. See
**Model overrides** under [Built in](#built-in).

Every agent reads the SR-OPUS-5 communication contract first and finds files graph first, then
search, then read. Code-writing agents carry the ponytail rule and add no explanatory comments.

## Project files

```text
.stratum/
├── constitution.md      project rules (committed)
├── state.json           current feature, phase, lane (committed)
├── advisor.json         advisor mode (auto, codex, both, off), optional Codex model and effort (committed)
├── templates/           optional overrides of plugin templates (committed)
├── handoff.md           session handoff (git-ignored)
├── powerline.json       statusline theme, shape, colors (git-ignored, per machine)
├── git-guard.json       git guard modes for this repo (git-ignored, per machine)
├── models.json         agent model and effort overrides (git-ignored, per machine)
└── weather.json         Token Weather growth and compact point (git-ignored)
specs/NNN-feature/       spec, plan, research, research/, data model, contracts, quickstart, tasks, checklists/, changes/, advisor.md
AGENTS.md, CLAUDE.md     point every tool at the constitution
```

Templates and scripts stay in the plugin. A file in `.stratum/templates/` overrides the plugin's
copy for that project only. `scripts/st-lock.sh` runs tests marked `[lock]` one at a time per repo; it is not checked on Windows.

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
  It answers `APPROVED`, `REVISE` (findings, checked against the source like any finding; one more run only when a CRITICAL or HIGH fix changed the plan, two rounds at most), or `BLOCKED` (the orchestrator stops and asks you).
  A failed, empty, malformed or late answer is `BLOCKED`, never approval. Late means 540 seconds, and only in the background (headless) run.
  Each run appends the point, a SHA256 of the input, the verdict and the findings to `specs/<feature>/advisor.md`. An approval of a plan that changed since then is stale.
  The `review` point, run by `/stratum:st-advisor`, reviews finished work with no spec folder: the range from a base to HEAD, and a plan file if you name one. Its headless limit is 1800 seconds (lane points keep 540). It records to `<main checkout>/.stratum/advisor/branch/<branch>.md`, with `%` as `%25` and `/` as `%2F` in the branch name. What leaves the machine: the whole range and the plan file go to OpenAI. In the PR form (`#<n>`) CodeRabbit also gets the PR diff. The plain form never runs CodeRabbit.
  What leaves the machine: each call sends the prompt and the files Codex reads to OpenAI, on your Codex login and quota (about 37,000 tokens per plan review). At the plan point the prompt names the plan files and Codex reads them; at the test point it holds the task text, the test path and both failure outputs. At the diff point Codex reads the diff since the last review, and at the decisions and round points the prompt holds the list or the views text. At the change point (Fast lane, before its gate) the prompt names the spec and the change plan, and Codex reads them.
  The prompt tells Codex to stay inside the named inputs, never open env or secret files, and never quote a secret value. The sandbox does not block reads.
  Whether Codex's own shell sees your environment variables is not checked.
  `.stratum/advisor.json` sets the mode. `{"mode": "auto"}` (the default when the file has no `mode`): the risk level picks the advisors at each point. The others are `{"mode": "codex"}`, `{"mode": "both"}` (Codex, then `/advisor` if you set one), or `{"mode": "off"}`. `"mode": "off"` is the off switch: nothing goes to OpenAI.
  A worktree with no file reads the main checkout's file. With no file in either, the point prints `no advisor: mode not set. Write .stratum/advisor.json with "mode": "auto", "codex", "both" or "off".` and the lane stops to ask you the mode, then writes it to the main checkout. `st-init` writes the file for new projects.
  With no `codex` on PATH you get one line, `no advisor: codex not found`, and the flow runs as before, with `/advisor` if you set one.
  Optional `model` and `effort` keys in the same file pick the Codex model and reasoning effort, for example `{"mode": "codex", "model": "gpt-6-astra", "effort": "high"}`. Without them Codex uses its own default.
  Run `/stratum:st-model advisor` to see the mode, the model and the effort, and `/stratum:st-model advisor mode <mode>`, `model <name>`, `effort <level>` or `default` to set them. It checks each value with the rules of `scripts/st-advisor.sh` and never writes a file that a point would block. It does not commit: commit `.stratum/advisor.json` to share it.
  Inside herdr, Codex runs as the agent `st-codex-<workspace label>` (in a worker, `st-codex-worker-<id>`, in the worker's own workspace) in a `Codex` tab of your workspace, one per workspace, with your own Codex setup: your Codex home, config, login, history, skills, trust and approvals. You can watch each review there and use the tab yourself between points. Review prompts and the files Codex reads land in your own Codex history.
  A point never types into the tab while your own turn runs, and never closes it. When `model` or `effort` in `.stratum/advisor.json` changed, the point prints a line: close the tab to apply the new values.
  A review in the tab has no time limit. It ends early only when the tab ends (you close it or Codex exits): the point is then `BLOCKED`, and it does not run the review in the background. Press Esc in the tab to stop a hung review.
  Each review in the tab compares HEAD and the changed and untracked files before and after the turn. Any difference ends the point `BLOCKED` with the files named. Nothing is reverted.
  The last line of each Codex point says where Codex ran: `codex: tab st-codex-<workspace label>` (`codex: tab st-codex-worker-<id>` in a worker) or `codex: headless (<reason>)`. When that name is live in another workspace or folder (two workspaces with the same label, or a worktree in the same workspace), the point runs in the background and says so.
  Stratum no longer uses `~/.local/state/stratum/codex-home`. You may delete that folder. Close any old `st-codex-<feature>` Codex tab yourself: points no longer use or close it.
  The background call runs with `--ignore-user-config`: neither `~/.codex/config.toml` nor a project `.codex/config.toml` is read, so no MCP server, hook or notify command from them runs during a review, and the model and effort come only from this file. Your Codex login works as before.
- **Git guard.** One mode per command: `commit`, `worktree_remove`, `worktree_prune`,
  `branch_delete`, `reset_hard`, `clean` (`clean -f`), `discard` (`checkout .`, `restore .`,
  `checkout -f`, `switch --discard-changes`), and `force_push` (a `+` refspec counts too). Each is `auto` (runs), `ask`, or `deny` (blocked). The guard reads the repo's
  `.stratum/git-guard.json` first (`st-init` writes it), then the plugin option of the same name
  from `/config` or `/plugin config`, which is global to the machine. The default is `ask`. A commit that asks or is blocked shows a
  staged-file summary. `rebase` and `commit --amend` always ask. A push asks, except the own-branch push of a worker in autonomous build mode (see **Worker guard**). `git config` writes,
  `git add -A`, `git add .`, `--no-verify` (also short, such as `--no-veri`), and `commit -n`
  (also in a group, such as `-anm`) are always blocked. Remote branch delete, `push --mirror` and
  `push --prune` are blocked: you delete remote branches yourself.
  `commit: auto` runs only in this checkout. A commit asks when `cd`, `pushd` or `-C` points at
  another checkout, or with `--git-dir`, `--work-tree`, `env -C`, or a `GIT_DIR=`, `GIT_WORK_TREE=`
  or `GIT_CONFIG_*=` prefix. `merge`, `pull`, `cherry-pick`, `revert` and `am` there ask too. `update-ref`,
  `branch -f`, `-M` or `-C`, and a `fetch` or `pull` with a `<src>:<dst>` refspec always ask:
  they move a branch with no commit. `-c core.hooksPath` is blocked like `--no-verify`, and
  `-c alias.*` asks. A command the guard cannot parse asks. The guard looks through
  `env`, `nice`, `nohup` and `time`. Known gap: an `export`, `sudo`, `timeout` or `xargs`
  wrapper, or `env -S`, is not checked.
  A project with the empty, committed file `.stratum/commit-standard` also gets its commit subjects checked: the guard denies a `git commit -m` subject that is not `type(scope): what` (`agents/st-git.md` step 6). `st-init` asks whether to write it (default no). Delete the file to turn the check off.
- **Worker guard.** `st-worker` writes the worker's guard file with `commit: auto` and its
  branch. Commit and the merge family run without a question only while that branch is checked
  out. `st-worker.sh close` deletes the file, and refuses while the branch has an open PR.
  `start --autonomous` also writes `push: auto`. Then the git guard asks no question for `git push origin <branch>` or `git push -u origin <branch>` of the worker's own branch, but only while autonomous build mode is on for the orchestrator's session, the branch is the guard file's branch and the checked-out branch, and it is not `main`, `master` or the main checkout's branch. The push must also come from the worker's own pane: `start --autonomous` writes its pane id as `pane` in the guard file, and the guard asks when `HERDR_PANE_ID` is not that id. It also saves a digest of the push URLs of `origin` as `url`, and the guard asks when the push would go anywhere else. The push must be the whole command, and every other push asks or is blocked as before. Claude Code's own permission check still judges the push. While `push: auto` is set, a `git remote` change asks. `st-worker.sh adopt` writes no push mode, so a push in an adopted session asks.
  Each worker's worktree folder and branch get the same name: `<project>-<issue>` (for example `stratum-94`), `<project>-<issue>_<task id>` for one task, or `<project>-<env>-<issue>` when the project's naming rule has an env part; with no issue the task words take the issue's place. `start` also writes `.stratum/worker` with the worker id: the worker checks use it, and `close` deletes it last.
- **Worker setup.** Put what a new worker worktree needs (installs, local hook copies, env links)
  in `.stratum/worker-setup.sh` in the main checkout. You write it, Stratum never does.
  `st-worker.sh start` runs it as `bash <main checkout>/.stratum/worker-setup.sh <main checkout>`
  inside the new worktree, after the worktree is made and before `claude` starts there, and shows
  its output. If it exits non-zero, `start` stops and starts no `claude`. On a saved machine it
  runs that machine's own file. It runs with no prompt of its own, so read it before you add it.
- **Autonomous build mode.** In autonomous build mode a worker's permission prompt goes to the orchestrator, which approves only a test, a lint, an edit inside the worker's worktree, or a commit of the task's own files on the worker's own branch with no `--amend` and no `--no-verify`, one time. Never put `st-worker.sh` on a permission allow list: each `approve` call names the full command it approves, and your permission check must see it. The hook acts only while autonomous build mode is on for the orchestrator's session (the main checkout's `.stratum/autonomous/` folder holds an entry named with the session id in the worker's session file). For a commit it checks that the command's git parts are only `git add` and `git commit`, the branch is the worker's, every staged file is one the task owns, and there is no `--amend`, no `--no-verify` and no option it does not know. A commit on the worker's own branch runs with no prompt (`commit: auto`), so it is checked at the review, not here. In a worker session, a check before every Bash command, Edit, Write, Read, Grep and Glob blocks any that touches `.stratum/approve/`, `.stratum/autonomous` or `.stratum/worker`, and any Bash command that runs `st-worker.sh` with `approve`, `pass`, `autonomous-on`, `autonomous-off`, `wait`, `start`, `resend`, `followup`, `watch` or `adopt`. It also blocks an Edit, Write, MultiEdit or NotebookEdit of `.stratum/git-guard.json`, and a Bash command that names that file unless each of its commands is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`) with no redirect other than to `/dev/null`. Workers run as the same OS user as you, so this is a guard against mistakes and simple prompt injection, not a wall: a worker that works around it on purpose, for example by building that path at run time, is not stopped. A write outside the worker's worktree still prompts and goes to the user.
- **PR flow.** Every merge into main goes through its GitHub PR, never a local merge. The
  session that works a branch opens its own PR with `st-pr` and stays open until it is merged.
  Nothing merges before you test it. An Approve at the `st-pr` gate counts as "push". A worker
  whose branch goes to main opens its own PR.
- **Model overrides.** `.stratum/models.json` maps an agent name to an optional `model` and
  `effort`, for example `{ "st-close": { "model": "haiku", "effort": "xhigh" } }`. Agents:
  `st-build`, `st-close`, `st-debug`, `st-design`, `st-fast`, `st-git`, `st-impeccable`, `st-inspect`, `st-monitor`,
  `st-plan`, `st-ponytail-audit`, `st-ponytail-debt`, `st-quick`, `st-research`, `st-review`, `st-test`, `st-triage`. Models:
  `sonnet`, `opus`, `haiku`, `fable`. Efforts: `low`, `medium`, `high`, `xhigh`, `max`. With no file, each agent keeps its default. `st-init` writes the file only when you ask for a change, starting from `templates/models.json`:
  `st-build`, `st-debug`, `st-quick`, `st-plan`, `st-fast` on opus with effort high, and
  `st-close`, `st-git`, `st-test` on haiku with effort xhigh.
  `st-inspect` and `st-review` have no entry and keep the plugin default.
  `st-design`, `st-impeccable`, `st-monitor`, `st-ponytail-audit`, `st-ponytail-debt`, `st-research` and `st-triage` have no entry either. A hook applies
  the file each time a Stratum agent starts, so the next start picks up an edit. A bad file blocks every
  Stratum agent start with a message that names the problem. Only Stratum agents are affected.
  `CLAUDE_CODE_EFFORT_LEVEL` beats the file's effort.
  The per-call `effort` needs Claude Code 2.1.292 or later. On an older client, remove the
  `effort` keys from the file.
  A linked worktree has no `models.json`: it is git-ignored and `scripts/st-worktree.sh` does not
  link it, so agents there use the plugin defaults, as with `git-guard.json`. The exception is a
  worker worktree from `st-worker.sh start`: it gets a copy of the main checkout's file (on a saved
  machine, that machine's), made once at start, so a later edit does not reach a worker that already
  started. No copy is made when the main checkout has no file or the worktree already has one.
  To change an entry, run `/stratum:st-model st-close opus`, say it in plain words ("make
  st-close use opus"), or edit the file.
- **Session handoff.** `st-handoff` writes the goal, decisions, open questions, and next step.
  Mid-session it runs in a background fork that has the whole conversation, so you keep talking.
  When you say you are done, it runs in the main session. A hook adds a facts block (branch,
  phase, tasks done, last commits, uncommitted files) at session end and before compaction. The
  next session starts by reading it.
- **Background audits.** Say "run st-ponytail-audit in the background" (or st-ponytail-debt, an
  st-impeccable audit, or st-review). The agent of the same name runs it read-only while you keep talking,
  and its report comes back. Any other skill runs only in the main session.
- **Phase tracking.** A hook sets `phase` and `lane` in `.stratum/state.json` when a phase skill,
  `st-fast`, `st-quick`, `st-full` or `st-design` starts, whether you type `/stratum:st-plan` or the
  orchestrator starts it. A phase out of order gets one
  warning, then runs.
- **Who is speaking.** Each reply starts with a label: `[Full lane | Plan]`, `[Fast lane]`,
  `[Quick lane]` or `[Design lane]` while a lane runs, `[st-build]` or `[st-worker]` while one runs with no lane,
  `[st-<name>]` on the reply to a typed Stratum skill, else `[Orchestrator]`. The phase hook adds the label from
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
  shares this project's local settings and Claude memory. Worktrees and branches stay
  until you delete them.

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
python3 tests/test_model_hook.py
python3 tests/test_phase_hook.py
python3 tests/test_approve_hook.py
python3 tests/test_upstream_text_yaml.py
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
bash tests/test_pin_unique.sh
node tests/test_token_weather.mjs
node tests/test_pr_workflow.mjs
claude plugin validate .claude-plugin/plugin.json
```

## Credits and license

Stratum is MIT licensed. It contains modified copies of GitHub Spec Kit, vibecode-pro-max-kit,
ponytail, mattpocock/skills, ui-ux-pro-max, impeccable, graphify's skill, Token
Weather, hallmark, emilkowalski/skills, the theme colors of claude-powerline, and a page built from the system-atlas
skill, each under its own MIT or Apache-2.0 license.
See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `licenses/`.
