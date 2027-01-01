# Stratum Design

Stratum is an agent harness for Claude Code: layered context and hierarchical sub-agent
delegation. It merges GitHub Spec Kit (spec-driven workflow) with the vc-pro-max (RIPER-5) agents,
and forks the tools it uses so it installs as one plugin.

Agreed with the owner in a grilling session on 2026-10-03. First project: Project Pool.

## 1. Repo, install, and sources

- **D1. Repo.** Private `HyuseCS/stratum`, MIT. It is a Claude Code plugin and a marketplace.
  It can go public later: every forked source allows it (see Licenses).
- **D2. Install.** `claude plugin marketplace add HyuseCS/stratum`, then
  `claude plugin install stratum`. Skills appear as `/stratum:<name>`.
- **D3. Forks.** Stratum forks all its sources and owns its copies. `vendor.lock` pins each
  upstream version. `THIRD_PARTY_NOTICES.md` keeps every copyright and license text, and the
  Apache-2.0 sources keep their NOTICE files and a note of what Stratum changed.
- **D4. Upstream sync.** `/stratum:st-sync` (maintainer only, in this repo, monthly) lists each
  upstream change since the pinned version, drafts the port into Stratum's copy, and waits for
  review. The graphify program stays a pip or uv install. Only its skill is forked, so st-sync
  also checks that the skill and program versions still match.
- **D5. Project files.** A project holds only its own data:
  - `.stratum/constitution.md`: project rules.
  - `.stratum/state.json`: current feature, phase, lane.
  - `.stratum/handoff.md`: session handoff (not in git, one per worktree).
  - `.stratum/templates/<name>.md`: optional overrides of plugin templates.
  - `specs/<NNN-feature>/`: spec, plan, research, data model, contracts, quickstart, tasks,
    and `changes/` for Fast-lane plans.
  - `AGENTS.md` and `CLAUDE.md`, pointing to the constitution.

  Templates and scripts live in the plugin. Skills find them through their own base directory,
  and hooks through `${CLAUDE_PLUGIN_ROOT}`. Template lookup: project override first, then plugin.

### Licenses

| Source | Upstream | License |
|--------|----------|---------|
| Spec Kit | github/spec-kit | MIT |
| vc-pro-max agents | withkynam/vibecode-pro-max-kit | MIT |
| ponytail | DietrichGebert/ponytail | MIT |
| grill-me, grilling | mattpocock/skills | MIT |
| ui-ux-pro-max | nextlevelbuilder/ui-ux-pro-max-skill | MIT |
| impeccable | pbakaus/impeccable | Apache-2.0 |
| graphify skill | Graphify-Labs/graphify | Apache-2.0 |
| Token Weather | anthropics/claude-code-playground | Apache-2.0 |
| claude-powerline theme colors | Owloops/claude-powerline | MIT |
| hallmark | nutlope/hallmark | MIT |
| emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo | emilkowalski/skills | MIT |
| system-atlas skill | NousResearch/hermes-agent | MIT |

## 2. Roles

- **D6. Orchestrator.** The main session. It runs Define itself (grilling needs the user), sends
  phases 2 to 5 to subagents, checks every result, brings big decisions to the user, makes small
  ones itself and lists them when the run ends, checks each finding against the source before
  acting on it, and owns merges. It routes and verifies. It does not implement.
- **D7. Agents.**

| Agent | From | Model | Writes code | Job |
|-------|------|-------|-------------|-----|
| `st-plan` | Spec Kit plan + tasks | Opus | No | Plan, research, data model, contracts, quickstart, tasks. Returns open decisions as a list. |
| `st-inspect` | Spec Kit analyze + vc validate | Opus | No | Spec, plan and tasks agree, and the plan is buildable: setup, test coverage, breaking changes, security. |
| `st-build` | vc execute | Opus | Yes | Builds tasks, or a brief with no plan. Loads the design skills for screen tasks. |
| `st-test` | vc tester | Sonnet | Yes | Writes each test and shows it fails before the build. |
| `st-review` | vc code-reviewer | Opus | No | Reviews each finished story. |
| `st-design` | issue #49 | Opus | Yes | Design-lane build: one screen from the design file with hallmark, its component tests and hallmark's checks. |
| `st-fast` | vc fast-mode | Sonnet | No | Fast-lane change plans. |
| `st-quick` | vc quick-fix | Sonnet | Yes | Quick-lane edits. |
| `st-close` | vc update-process + Spec Kit converge | Sonnet | Docs only | Drift fixes, gap report, lessons, shortcut list. |
| `st-git` | vc git-manager | Sonnet | Git only | Commits the given files on `/stratum:st-git` only. In a lane the orchestrator commits (`skills/st/commit.md`). |
| `st-impeccable` | impeccable audit | Opus | No | Background impeccable audit. Read-only. |
| `st-ponytail-audit` | ponytail audit | Opus | No | Background quality audit. Read-only. |
| `st-ponytail-debt` | ponytail debt | Sonnet | No | Background `ponytail:` ledger. Read-only. |
| `st-triage` | issue #15 | Opus | No | Checks a GitHub issue against the code and git history. Read-only. |
| `st-research` | issue #80 | Opus | Research file only | Answers numbered research questions with cites. Writes one research file. |
| `st-monitor` | issue #51 | Opus | Record file only | Watches one pane worker and settles its routine events; sends the rest up. |

- **D8. Rules every agent carries.** Navigate graph, then search,
  then read. When ponytail mode is on, the SubagentStart hook gives the ponytail rules to every
  agent except `st-git`, `st-monitor`, `st-close`, `st-triage` and `st-research`. Agents that write
  code carry the comment rule in their own file (no comments except `ponytail:` markers), so it
  holds even if the orchestrator forgets to pass it.

## 3. Skills

- **D9.** Twenty-eight entry skills:

| Skill | Job |
|-------|-----|
| `st <task>` | Main entry. Picks the lane by impact area, states it in one line, runs it. |
| `st-full`, `st-fast`, `st-quick` | Force a lane. |
| `st-design <task>` | Design lane: the design file with the user, a reference screen or a new page, checked before the user sees it. Custom: the user shapes it in FigCraft first. |
| `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close` | Run one Full-lane phase on the current feature, for resuming or redoing. |
| `st-status` | Feature, phase, lane, tasks done, git guard options, next gate, missing tools, duplicate installs, days since the last upstream sync, model overrides. |
| `st-shape arrow\|rounded\|slanted\|blocks\|flat` | Set the statusline shape. |
| `st-theme <name>` | Set the color theme of the statusline and Token Weather. |
| `st-model <agent> <value>...` | Set an agent's model or effort in `.stratum/models.json`. |
| `st-init` | Set up a project: data files, constitution (grilled), tool check. |
| `st-update [folder]` | Audit the project's Stratum files in every checkout, then update the install, statusline and harness lines after one OK. |
| `st-handoff` | Write the session handoff. |
| `st-pr [base]` | Open a PR: facts from git and the spec, one gate, a draft PR. Then `st-pr` fixes CI, reviews and fixes it, and watches it until you merge. |
| `st-review`, `st-test` | Run one Build-loop agent on demand, then the check the orchestrator runs after it in a lane. |
| `st-git [files...]` | Commit on demand through the `st-git` agent, then check the commit's file list. |
| `st-triage <issue#>...` | Check GitHub issues against the code and git history: verdict, what is built, blocker, next step. Read-only. |
| `st-research <words>` | Research on demand: scope and numbered questions, facts with cites from the code and the web, one research file. No plan needed. |
| `st-herdr-workspace <folder>` | Open a project folder as a new herdr workspace with the full or basic layout, here or on a saved machine. |
| `st-worker <task>...` | Run tasks in worker sessions (a `claude` in its own herdr pane and worktree, here or on a saved machine, or headless), then review and merge their branches. |
| `st-autonomous on\|off` | Turn autonomous build mode on or off for this session. Only the user starts it (`disable-model-invocation: true`). |

  The Spec Kit commands are folded into the phase skills. `st-constitution` (amend rules) and
  `st-issues` (tasks to GitHub issues) stay callable alone, as do the forked tools (`st-grill`,
  `st-impeccable`, `st-ui-ux`, `st-graphify`, `st-hallmark`, the five `emilkowalski/skills` forks, ponytail's skills).
  `st-sync` exists only in this repo.

  A skill called outside a lane skips that lane's gates but never the commit guard or the push
  rule. Calling a phase out of order gets one warning from the phase hook (D20), then runs.

## 4. Lanes

- **D10. Lane by impact area.** The highest area touched wins. The orchestrator picks; the user
  can override either way. Work that turns out to touch a higher area stops and moves up.

| Impact area | Examples | Lowest lane |
|-------------|----------|-------------|
| Privacy and access | access rules, data model, contracts, sign-in, personal or minors' data | Full |
| New look, page or screen | a new look, or a page or screen the project does not have yet, when the screen is the whole task | Design |
| New user story or feature | anything not in a current spec | Full |
| Core runtime | background services, offline queue, workers, notices | Fast |
| Screens | layout, components, navigation | Fast (Quick for a small fix in a few files) |
| Text and docs | labels, typos, wording | Quick |

### Full lane

| # | Phase | Steps | Gate after |
|---|-------|-------|------------|
| 1 | Define (orchestrator) | grill → specify → clarify only if gaps remain | User agrees the spec |
| 2 | Plan (`st-plan`) | plan → tasks. Open decisions return to the orchestrator and are grilled one at a time, then `st-plan` resumes. | User answers its open decisions |
| 3 | Inspect (`st-inspect`) | analyze and validate in one pass. Findings that need a decision go to the user. | User OKs the build |
| 4 | Build | See the build loop | None unless blocked or a decision falls outside the plan |
| 5 | Close (`st-close`) | Drift fixes, gap report, lessons, shortcuts, docs graph update | Push only on the user's "push". An Approve at `st-pr` is that word for its loop |

**Build loop**

1. Per task: `st-test` writes the test and shows it fails → `st-build` builds until it passes →
   the orchestrator re-runs the test, checks the diff has no added comments, and commits the task's exact
   paths itself (`skills/st/commit.md`): it looks for files that are already staged first, and checks the
   commit's file list after.
2. A test still red after 2 tries goes to the advisor, then to a new `st-build` for a debug try (`skills/st-build/debug.md`).
3. Per story: `st-review` on the story's diff (correctness, security, plan fit,
   over-engineering), impeccable for screens,
   findings checked against the source, `st-build` fixes the real ones, then the story's quickstart steps run.
4. `[P]` tasks run in parallel, each subagent in its own built-in worktree, where it commits its own task. The orchestrator
   checks each branch and merges it into the feature branch.

**Close**

1. Fix drift: update spec, plan, data model and contracts to match what was built, listing each
   change.
2. Gap report (optional): unticked tasks or FRs without code and test. The user sends them back
   to Build, defers, or drops them. At most one send-back per feature.
3. Lessons: proposed in the report and held in `.stratum/lessons.md` (not tracked by git) until the
   user decides, each with a target file and the reason: repo constitution, app constitution, or
   app ordinance. On the user's keep, the main session writes the rule there.
   Changes to the constitution or the harness are proposed, never applied by the agent.
4. Shortcuts: `scripts/st-shortcuts.sh` lists the `ponytail:` markers the feature's diff adds. A
   routine marker (it names its limit and, after a comma, when to upgrade) is one report line. For
   each other marker the user picks fix now (st-build, st-verify, commit) or keep (no record:
   st-ponytail-debt finds the marker).

### Fast lane

`st-fast` writes `specs/<feature>/changes/NNN-<name>.md` (what, which FRs, files, tests) → user OK →
test first, build, `st-review` → commit → drift fix and shortcut list → commit docs.

### Quick lane

`st-quick`: one file, no gate, run the tests that cover it, commit. A small bounded fix across a few
files goes to `st-build` in brief mode, then verify and commit. Moves up to Fast when it needs a
change plan or touches a schema, access rules, money, contracts, personal data, secrets or a new
dependency.

## 5. Tools

- **D11. Design.** Screen tasks outside the Design lane get build rules from five forks of
  emilkowalski/skills (#120): `st-emil-design-eng` and `st-break-ui` for every task with no
  Flutter file, `st-pick-ui-library` (read as a file) when the task picks a UI library, and
  `st-animate-expo` when the nearest `package.json` names `expo`. Web screen files also load
  `st-mobile-native` and build to four accessibility checks. Flutter (`.dart`) screen tasks still load `st-ui-ux` (ui-ux-pro-max,
  deprecated since 2026-11-26), because the forks hold no Flutter rules. impeccable reviews
  screens at each story's end. The visual-direction skill was removed in 010 (D6).
- **D12. Navigation.** Graphify is the first stop. Its post-commit hook rebuilds the code graph.
  `graphify-out/` stays out of git. The docs graph is updated once per feature in Close. The graph
  points to files; agents read a file before editing it.
- **D13. Worktrees.** Built-in worktrees for subagents inside a session. `st-worktree.sh` for the
  user's own parallel sessions (for example a big feature in one, ongoing work in another): it
  creates the worktree and branch and links shared settings and Claude memory. When a
  branch is merged and no session uses its worktree, the orchestrator removes the worktree and the
  local branch (`git worktree remove`, `git branch -d`, never forced). Unmerged branches, dirty
  worktrees and worktrees with open work in their handoff stay until the user says to delete them.
  Agents never delete a remote branch: the user does.
- **D13a. Local files in a worktree.** A project can keep `.stratum/` out of git, so a new
  worktree may have none of these files. Each `.stratum/` file that Stratum reads has one row
  here, with how a worktree gets it. `main`: the code reads the main checkout's file when the
  worktree has none. `link`: the session start hook links the main checkout's file into a
  worktree that has none. `own`: each checkout has its own on purpose.
  A feature that adds a `.stratum/` file adds its row. `tests/test_local_files.sh` fails on a
  file with no row. A change that removes a feature which wrote a project file adds that file to
  the discontinued list in `scripts/st-update.sh`.

  | File | Worktree | Why |
  |------|----------|-----|
  | `.stratum/advisor.json` | main | One advisor mode for the project (`st-advisor.sh`). |
  | `.stratum/advisor` | main | `st-advisor.sh review` writes each branch's review record to the main checkout's folder, also from a worktree. `st-pr-loop.sh` keeps each PR's record in `pr/` there. |
  | `.stratum/autonomous` | main | Only the main checkout holds the mode folder, one entry per session (`st-approve.py`, `st-worker.sh`). |
  | `.stratum/worker-setup.sh` | main | The user's own setup for a new worker worktree. `st-worker.sh start` runs the main checkout's file in the worktree before `claude` starts. Stratum never writes it. |
  | `.stratum/state.json` | own | Each checkout runs its own phase. `st-advisor.sh` reads `risk` from the same checkout's file. |
  | `.stratum/git-guard.json` | own | The commit setting of the project, and in a worker its branch. `st-worker.sh start` and `adopt` write each worker's own. |
  | `.stratum/review-limit` | own | Committed, so each checkout has it. The main checkout's file is its second place (`st-pr-loop.sh`). |
  | `.stratum/st-grant.json` | own | The commit and auto gates grant of this checkout's session. Only `st-phase.py` writes it. |
  | `.stratum/typed` | own | One typed stamp per session, `<session id>.json`, a SHA-256 of the typed prompt. `st-typed.mjs` writes it, `st-phase.py` reads and removes it. |
  | `.stratum/st-gates.json` | own | The user's gate stop settings. Only the user writes it. |
  | `.stratum/worker` | own | `st-worker.sh start` writes each worker's own. |
  | `.stratum/approve` | own | `st-worker.sh start` writes each worker's own. |
  | `.stratum/git-instructions-kept` | own | Committed. `st-init` and `st-update` write the empty marker on the "not at all" answer to turning off the built-in git instructions, and read it in each checkout to skip that question. |
  | `.stratum/commit-standard` | own | Committed. `st-init` writes the empty marker on a yes to its commit subject question. The marker turns on the commit subject checks of `st-git-guard.py` and the subject sentence of the session text. |
  | `.stratum/models.json` | own | Worktree agents use the plugin defaults, except a new worker worktree: `st-worker.sh start` copies the main checkout's file into it once (on a saved machine, that machine's file), if the file exists and the worktree has none. |
  | `.stratum/powerline.json` | own | The statusline look of that checkout. |
  | `.stratum/weather.json` | own | The statusline cache of that checkout. |
  | `.stratum/handoff.md` | own | Each checkout's session writes its own. |
  | `.stratum/decisions.md` | own | Grill decisions when no feature is set. |
  | `.stratum/research` | own | Research files of `/stratum:st-research` when no feature folder is named. Each checkout writes its own. |
  | `.stratum/commit-mode` | own | Discontinued. `st-update` removes it from each checkout. |
  | `.stratum/lessons.md` | link | Lessons written in a worktree go to the main checkout's file. |
  | `.stratum/constitution.md` | link | The project rules, also each `<app>-constitution.md`. |
  | `.stratum/templates` | link | The project's own templates. |

## 6. Display, comms, and safety

- **D14. Statusline.** A powerline in two lines: `Stratum` label, project path (`~` for home) and
  session length, with git branch on the right; model with thinking level, ponytail, with commit mode on the
  right. Right-side segments are padded to the width less `reserve` columns (default 8), as Claude
  Code cuts the statusline short of `COLUMNS`. The label starts with a layers icon (`logo` key); when
  narrow, the label becomes the icon alone. The `shape` key picks `arrow`, `rounded`,
  `slanted`, `blocks`, or `flat`. Powerline gives branch, session length
  and model; the script draws the rest (also without bunx) and reads the ponytail level from its
  state file. Each line fits the terminal width by shortening, then dropping segments; branch and
  commit mode always stay. Colors come from a theme or custom
  colors in `statusline/powerline.json`, with `.stratum/powerline.json` merged over it per project.
  Stratum's segments take theme colors from `statusline/themes.json`, copied from claude-powerline.
- **D15. Token Weather.** The context forecast, drawn as the statusline's third line. It replaces
  the powerline context and token segments. Left: forecast, fill bar, tokens used, from the
  statusline input (`context_window`). Right: turns left before auto-compaction, from the mean
  growth of the last 5 growing turns and `autoCompactThreshold` (the full window when it is off).
  The mod `hooks/token-weather.mjs` measures these two each turn into `.stratum/weather.json`,
  because the statusline cannot read the threshold or keep a history; the mod's session id differs
  from the statusline's, so the file is not keyed by session. When narrow, the bar drops first,
  then the turns.
- **D17. Commit guard (`st-git-guard`) and git rules.** Claude Code's own permission rules stop the risky
  git commands, and a PreToolUse hook on Bash looks only at commits. Neither parses shell text for a risky command.
  - The rules: `templates/git-rules.json` holds the short list. `deny`: `git add -A`, `git add .`, `--no-verify`
    (and `-n` on commit), remote branch delete (and `--mirror` or `--prune` on push). `ask`: a force push, a push to
    `main`, `master` or the default branch of `origin`, and a push that names no branch. A push that names a feature branch runs.
  - `scripts/st-rules.py` shows what is missing and adds it. `st-init` and `st-update` run it after the user's OK, for
    `.claude/settings.json` or `.claude/settings.local.json` of the main checkout, never for the user settings file. The
    SessionStart hook prints one line while rules are missing.
  - One plugin option: commit (`userConfig` in `plugin.json`), `auto` (allow), `ask` (the default) or `deny`. It is global
    to the machine. `.stratum/git-guard.json` (git-ignored, written by `st-init`) comes first. The setting of the
    session's project counts for each commit of that session. `ask` and `deny` show a staged-file summary.
  - The user sets it: in a normal session `st-approve.py` asks before an edit tool writes the guard file. A Bash command asks nothing.
  - The hook also refuses an AI line in the message, a form it cannot check (heredoc, backtick, `$(`), and a commit from a
    Stratum agent other than `st-git` (the hook input's `agent_type`; the orchestrator has none, so it commits). In a
    worker, a commit on another branch than its own or outside its own checkout asks.
  - Auto mode judges all other git commands and can miss one. The rules compare text and are no security wall. `README.md`
    lists the known gaps.
  - An agent pushes only to open the PR after the Approve at `st-pr`, for the fixes of that open PR, and when the user
    asks. The instructions hold this, because a rule cannot see if a PR exists.
- **D18. Handoff.**
  - `st-handoff` writes `.stratum/handoff.md`: goal, decisions, lane, phase and task, open
    questions, blockers, exact next step, and a goal condition for the next session (or "none")
    that only the user starts.
  - A SessionEnd and PreCompact hook always appends a facts block: branch, last 5 commits, uncommitted files.
  - The SessionStart hook prints the handoff, without its `## Goal command` section, into each new
    session and tells the orchestrator to show a summary of at most 3 lines in its first reply. The
    orchestrator starts from it.
  - Mid-session st-handoff starts an Agent with subagent_type "fork" (it inherits the
    conversation and runs in the background). When the user says they are done or is ending the
    session, it runs in the main session so it finishes before exit. It starts no second fork
    while one runs. If the fork cannot start, or reports no file written, it runs in the main
    session.
- **D19. Model overrides (`st-models`).** A PreToolUse hook on `Agent`, `hooks/st-models.py`:
  - On every `stratum:` agent start it reads the repo's `.stratum/models.json` (git-ignored,
    written by `st-init` from `templates/models.json` only when the user asks for a change). Each key is an agent name with an
    optional `model` and `effort`.
  - It sets only `model` and `effort` on the call. Other agents and other fields are untouched.
    No file or no entry keeps the plugin default.
  - Bad JSON, a top level that is not an object, or a bad entry for the called agent denies the
    start with a message. A bad entry for another agent only warns, and the call goes on.
  - `st-model` edits the file. `st-status` shows the overrides.
- **D20. Phase (`st-phase`).** A UserPromptSubmit hook, a PreToolUse hook on `Skill` and `Agent`,
  a PostToolUse hook and a Stop hook, `hooks/st-phase.py`:
  - When `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close`, `st-fast`, `st-quick`,
    `st-full` or `st-design` starts (the user types `/stratum:st-<name>` or the model starts the skill), it
    writes `.stratum/state.json` and keeps the other keys. The skills make no tool call for it.
  - It writes `risk` to its own checkout's file from a `Lane: <lane>, risk <level>` line in the
    current turn's reply, from the first line of the args of a lane skill or of the prompt of an
    `st-build` or `st-quick` agent, or from a `risk <level>` prompt. A `Lane:` line lower in the args
    or prompt is quoted text and does not count. It writes `phase: done` from a `Phase: done` line
    and `skill: ""` from a `Build done.` line, both from the reply text only. Only the main session's
    turn after the last user prompt counts, and the newest `Lane:` line wins.
  - It writes `feature_directory` for a new Define. A Define with a description stores
    `define_before`, the sorted names of the `specs/` folders that have a `spec.md`, so a folder
    left by a stopped Define can still become the feature. While `phase` is `define`, after a tool
    call, the new folder that has a `spec.md` and a name that fully matches `[A-Za-z0-9._-]+` becomes
    `feature_directory` (the name that sorts last, if there are several), and `define_before` is
    removed. A Define with no description, or with only a `Lane:` line (a redo), removes `define_before`.
  - `st-fast` and `st-quick` set `lane` and `phase` to `fast` or `quick`. `st-full` sets `lane`
    to `full`. If `phase` is `fast` or `quick`, it sets `phase` to null. `st-define` sets `phase`
    and sets `lane` to `full`. `st-plan` to `st-close` set `phase`, and set `lane` to `full` only
    when `lane` is unset, so a Fast run that opens `st-close` keeps `lane: fast`.
  - A standalone `st-design` start sets `phase` and `lane` to `design`. Inside Build (the Skill
    tool starts it while `phase` is `build`, or a held `st-build` or `st-worker` runs in this
    session) it changes nothing, unless the last `Lane:` line of the turn names `design`. A typed
    `/stratum:st-design` prompt is always standalone.
    The router's few-file Quick route (a `Lane: quick` line, then an Agent call) from `design`
    sets `phase` to null and `lane` to `quick`.
    `st-full` from `design` sets `phase` to null, and `st-plan` to `st-close` set `lane` to `full`.
    From `design` with a `feature_directory`, `st-build` sets `phase` to `build` and `lane` to `full`.
    A held `st-build` (no `feature_directory`) or `st-worker` started from `design` sets `phase` to null.
    After a finished feature (`phase` is `done`), a standalone `st-design` then `st-build` with a saved `feature_directory` gives `[Full lane | Build]`, where it gave `[st-build]` before.
  - If the last phase is not the one that comes before it (or the same phase), it adds one warning line to
    the context. It never blocks. Define, Fast, Quick and Full are never out of order.
  - No `state.json`: it does nothing. With no `feature_directory`, only `st-define`, `st-fast`,
    `st-quick`, `st-full` and `st-design` write. The other phases do nothing.
- **D21. Reply label.** On each prompt, `st-phase` reads `phase` and `lane` and adds one line: start the
  reply with `[Full lane | <Phase>]`, or `[Fast lane]` or `[Quick lane]` when `lane` is `fast` or
  `quick`, whatever the phase, or `[Design lane]` when `phase` is `design`. The hook sets `phase` to `fast` or `quick` when st-fast or st-quick starts.
  The `st-close` skill (Full Close) and the `st-fast` skill set `phase` to `done` after their last commit.
  The `st-quick` skill does it after its check and commit pass.
  With no lane running, `st-build` and `st-worker` set `lane` to `none` and `skill` to their name, and
  the label is `[st-build]` or `[st-worker]` in that session until the skill says `Build done.` at its end and the hook sets `skill` to `""`.
  Any other Stratum skill typed as a prompt labels that one reply `[st-<name>]`, but not the mode and settings
  skills `st-ponytail`, `st-ponytail-help`, `st-shape`, `st-theme` and `st-model`.
  Else the hook adds nothing, and the session-start line says to start with `[Orchestrator]`.
- **D22. Verify script (`scripts/st-verify.sh`).** The orchestrator's check after a build: run
  the test command, then check the listed files (tracked diff, or the whole file if new) for
  added comment lines. Prints the test's last
  20 lines on a red test, the comment lines on a hit, else one `ok` line. Exit 0 ok, 1 fail, 2
  no command or no files. St, st-build, st-fast and st-quick use it. The `[P]` branch check stays as it was.
- **D23. Agent names.** The session-start rule says to set each Agent call's description to the
  task only (`US1 review`, `T004 test`), since the panel shows the agent's name and the reply
  label shows the lane, and to keep
  a subagent's tag when relaying its report. Each agent file says to start its report with
  `[<agent name>]`.
- **D24. Background agents.** st-impeccable (audit only), st-review, st-ponytail-audit and st-ponytail-debt each have a read-only agent of the same name (no Edit or Write tool). The session-start rule points to `skills/st/background.md`, read only when the user asks for a skill in the background. That rule starts the agent, compares git rev-parse HEAD and git status --porcelain --untracked-files=all before and after, and says any other skill runs only in the main session. The agents' tool lists are the real guard (the ponytail agents cannot write; st-impeccable and st-review only have Bash, since st-review runs tests), and the git check is their backup that cannot see edits to files that were already changed.

- **D25. Shortcut list (`scripts/st-shortcuts.sh`).** Close lists the `ponytail:` markers that the feature's diff adds, as `file:line: text`. The base is `main` on a branch, the parent of the first commit that added spec.md on `main`, or the HEAD noted at Fast step 1. A routine marker (`ponytail: <the limit>, <when to upgrade>`) is one report line; for each other marker the user picks fix now or keep. Kept markers need no record, because `st-ponytail-debt` finds them. When HEAD has no commits after the base, the script prints `No commits after <base>.`
- **D26. Decision records (`scripts/st-decisions.py`).** A record is one private line for one answer of the user to a question that had a recommended option: the time, the repo, the question, the options, the recommended option, the answer, if the user agreed, who answered, if the session asked why, and the reason when there is one. The session-start rule, or `st-init` in the session that sets the project up, sends the main session to `skills/st/record.md`, and the session writes the record. The script counts, and answers if the session may ask why. A hook that reads the record from the reply would run too late for that answer. `hooks/st-approve.py` allows, only in the main session and with no permission question, the exact `add` or `reason` call and the read of `skills/st/record.md`. It refuses the call for a worker and a subagent. The records and the setting are in `~/.claude/stratum`, with one record file for each machine, also when Claude Code runs with another config folder. They are no `.stratum/` file, because the count is for the person over all repos and a private reason must not get into the git of a project. The folder has its own `.gitignore`, so git does not take it either when `~/.claude` is a repo. The setting is the file `why.json`, which `/stratum:st-model why` shows and changes. It is no plugin option, because a script that the session runs cannot see one, and it would not be the same on each machine.
