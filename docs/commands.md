# Stratum commands

Every Stratum skill and agent. The [README](../README.md) shows how to start.

## Skills

| Skill | What it does |
|-------|--------------|
| `st <task>` | Main entry. Picks the lane and runs it. |
| `st-full`, `st-fast`, `st-quick` | Force a lane. |
| `st-design <task>` | Design lane: design file, reference screen or new page, checked before you see it. |
| `st-define`, `st-plan`, `st-inspect`, `st-build`, `st-close` | Run or resume one Full-lane phase. |
| `st-review`, `st-test` | Run one Build-loop agent on demand. A missing feature comes from `.stratum/state.json`, a missing range is `main..HEAD`. |
| `st-git [files...]` | Commit on demand, only the files you name or pick. |
| `st-triage <issue#>...` | Check GitHub issues against the code and git history, read-only: verdict, what is built, blocker, next step. |
| `st-advisor [base \| #PR] [plan file]` | On-demand Codex review of finished work with no spec folder, from the base to HEAD. A PR gets a CodeRabbit review too. The `st-pr` loop runs its reviews through it. |
| `st-research <words>` | Research on demand: a scope and numbered questions, facts with cites from the code and the web, one research file. No plan or feature needed. |
| `st-herdr-workspace <folder>` | Open a project folder as a new herdr workspace with the full or basic layout, here or on a saved machine. |
| `st-worker <task>...` | Run tasks in worker sessions (a `claude` in its own herdr pane and worktree, here or on a saved machine, or headless), then review and merge their branches. |
| `st-autonomous on\|off` | Turn autonomous build mode on or off for this session. Only you start it. |
| `st-status` | Feature, phase, lane, tasks done, git guard options, next gate, missing tools, duplicate installs, days since the last upstream sync, model overrides. |
| `st-shape arrow\|rounded\|slanted\|blocks\|flat` | Set the statusline shape. |
| `st-theme <name>` | Set the color theme of the statusline and Token Weather. |
| `st-model <agent> <value>...`, `st-model advisor [<key> <value>]...`, `st-model reviews <n>`, `st-model why [<word> [<n>]]` | Set an agent's model or effort for this project. Plain words work too: "make st-close use opus". With `advisor`: show or set the Codex advisor's mode, model and effort in `.stratum/advisor.json`. With `reviews`: show or set how many reviews one PR may get before `st-pr` asks, in `.stratum/review-limit`. With `why`: show or set when Stratum stops asking why you went against a recommendation, for you in all repos. |
| `st-handoff` | Write the session handoff. |
| `st-init` | Set up a project. |
| `st-update [folder]` | Audit the project's Stratum files in every checkout, then update the install, statusline and harness lines after one OK. |
| `st-constitution` | Amend the project rules. |
| `st-issues` | Turn tasks into GitHub issues. |
| `st-pr [base]` | Open a draft PR from git facts and the spec, fix CI, review and fix it, and watch it until you merge. |
| `st-sync` | Maintainers: port upstream changes into Stratum's forks. |
| `st-grill` | Grilling interview, one question at a time. |
| `st-ui-ux`, `st-impeccable`, `st-hallmark` | Design build rules for Flutter, design review, new-look engine. `st-ui-ux` is deprecated: `st-build` loads it only for Flutter screen tasks. |
| `st-emil-design-eng`, `st-mobile-native`, `st-break-ui`, `st-pick-ui-library`, `st-animate-expo` | Screen build rules for web and React Native: UI polish, phone fixes for web apps, worst-case data, a library list (read as a file), Expo motion. |
| `st-graphify` | Build or query the code graph. |
| `st-ponytail`, `st-ponytail-review`, `st-ponytail-audit`, `st-ponytail-debt`, `st-ponytail-help` | Minimal-code mode and its reviews. |

All skills are called as `/stratum:<name>`.

## Agents

| Agent | Model | Job |
|-------|-------|-----|
| `st-plan` | Opus | Plan, research, data model, contracts, quickstart, tasks |
| `st-inspect` | Opus | Spec, plan, and tasks agree; setup, test coverage, breaking changes, security |
| `st-build` | Opus | Builds tasks or a brief; loads design rules for screens |
| `st-test` | Sonnet | Writes each test and shows it fails first |
| `st-review` | Opus | Reviews each finished story |
| `st-design` | Opus | Design-lane build: one screen, its component tests and the engine's checks |
| `st-fast` | Sonnet | Fast-lane change plans |
| `st-quick` | Sonnet | Quick-lane edits (one file) |
| `st-close` | Sonnet | Drift fixes, gap report, lessons, shortcut list |
| `st-git` | Sonnet | Commits the given files on `/stratum:st-git`, exact paths only. In a lane the main session commits |
| `st-impeccable` | Opus | Background impeccable audit, read-only |
| `st-ponytail-audit` | Opus | Background ponytail audit, read-only |
| `st-ponytail-debt` | Sonnet | Background ponytail debt ledger, read-only |
| `st-triage` | Opus | Checks a GitHub issue against the code and git history, read-only |
| `st-research` | Opus | Answers numbered research questions with cites and writes one research file, read-only otherwise |
| `st-monitor` | Opus | Watches one pane worker and settles its routine events; sends the rest up |

The Model column is the plugin default, and an agent keeps it unless `.stratum/models.json` changes
it. See **Model overrides** under [Built in](../README.md#built-in).

Every agent finds files graph first, then search, then read. When ponytail mode is on, a hook gives the
ponytail rules to every agent except `st-git`, `st-monitor`, `st-close`, `st-triage` and `st-research`.
Code-writing agents add no comments except `ponytail:` markers.
