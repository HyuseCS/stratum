---
name: st-init
description: "Set up Stratum in a project: .stratum data files, specs folder, AGENTS.md and CLAUDE.md pointers, the constitution (grilled), statusline, graphify hook, and a tool check."
---

# /stratum:st-init

Plugin root is two levels up from this skill's base directory. Run in the project root. Never
overwrite an existing file; report it and move on. Before step 1, note the output of
`git status --porcelain --untracked-files=all -- .stratum .claude/settings.json .gitignore AGENTS.md CLAUDE.md`:
step 13 needs it.

1. **Data files.** Create `.stratum/` and `specs/`. Write `.stratum/state.json` as
   `{"feature_directory": null, "phase": null, "lane": null}`.
   From now on in this session, read and follow `<plugin root>/skills/st/record.md`: the start text names it only in a session that starts with `.stratum/`.
   If `.stratum/commit-standard` is missing, ask one question: "Turn on the commit subject check (optional, default no)? The git guard then denies a commit subject that is not `type(scope): what`, like `fix(019): handle empty list`."
   Yes: write the empty file `.stratum/commit-standard`. It is committed. No: write nothing. Say how to change it later: add or delete the file.
2. **Git ignore.** Run `bash <plugin root>/scripts/st-update.sh items`. For each row with the
   first field ignore, ensure `.gitignore` has the second field as a line.
3. **Git guard.** Two parts.
   **Commit setting.** If `.stratum/git-guard.json` is missing, ask the user in one question: a
   commit setting for this repo (recommended) or the global plugin option? Per repo: write
   `.stratum/git-guard.json` as `{"commit": "ask"}`, and tell the user to change it to `auto` or
   `deny`. Global: write nothing; the setting comes from `/plugin config`.
   **Git rules.** Run `python3 <plugin root>/scripts/st-rules.py show '<project root>'`. It fails:
   write no rules, and say in the report that the check failed. No `deny`
   and no `ask` line comes out: the rules are complete, ask nothing. Else show the `deny` and `ask`
   lists of `<plugin root>/templates/git-rules.json` in plain words: what is refused, such as
   `git add -A`, and what asks first, such as a push to main. Show each rule of the output that is
   not in the two lists too: those for another remote or another default branch. A rule with
   `git -* ` is the same as the one with `git `. The project file gets each rule that it lacks, also
   one that only the local or user settings have now: so name each remote of `git remote` other than
   `origin`, and the default branch when it is not `main` or `master`. Then ask one question, where the rules go: the project file
   (`.claude/settings.json`, recommended: the whole team, through git),
   only this machine (`.claude/settings.local.json`: all worktrees, and sessions that start in a
   subfolder), or no? No: write nothing. When `git check-ignore .claude/settings.json` prints the
   file, git does not take the project file: say so, and recommend this machine in its place.
   Project file: `python3 <plugin root>/scripts/st-rules.py add '<project root>' project`.
   This machine: `python3 <plugin root>/scripts/st-rules.py add '<project root>' local`.
   Exit 3 prints `skip: <reason>` and writes nothing: name the reason in the report.
   An `old` line comes out: tell the user that `/stratum:st-update` asks about it.
   In a git submodule and in a worktree of a bare repo `/stratum:st-update` refuses to run: there,
   ask the question on the old values of its step 3 yourself (keep them as built-in rules, or the
   short list), and for "keep" put `keep` at the end of the `add`, also when no rule is missing
   (then ask first where the rules go), and after a project file run `add '<project root>' local keep` too:
   say so in the question. In a worktree of a bare repo, the local file is for this worktree only: say that too.
   Then take the old keys out of `.stratum/git-guard.json` as its step 6 says, for "keep" only when
   an `add` ran and each one printed `changed` or `same`.
4. **Models.** If `.stratum/models.json` exists, skip this step and change nothing. Else ask one
   question: "Change the model or effort for any agent?" (default no).
   No: write no `.stratum/models.json`; every agent keeps the model and effort of its agent file.
   Yes: ask for the changes, apply them to `<plugin root>/templates/models.json` with the rules of
   `/stratum:st-model` (allowed values, `model default`, `effort default`, `default`), then
   write the result to `.stratum/models.json`. Show a table of the 16 agents:
   the default model from the `model:` line in `<plugin root>/agents/*.md`, and the model and
   effort from the file where set. Effort shows `default` where the file does not set it. Say how
   to change it later: `/stratum:st-model`, plain words such as "make st-close use opus", or edit
   the file.
5. **Constitution.** If `.stratum/constitution.md` is missing, run `/stratum:st-constitution`: it
   starts from the plugin's constitution template and grills the user for the rules, one question
   at a time.

   Rules live in three files. st-init makes only the first. Close proposes the target for each
   kept lesson.

   | File | Holds | Loads |
   | --- | --- | --- |
   | `.stratum/constitution.md` | Rules for the whole repo | Every session |
   | `.stratum/<app>-constitution.md` | How we work on one app: git, branches, staging, lanes, proof, PRs, releases | Every session in that app's worktrees |
   | `apps/<app>/ORDINANCE.md` (loaded by a one-line `apps/<app>/CLAUDE.md` with `@ORDINANCE.md`) | Rules about the app's code and specs | Only when work touches `apps/<app>/` |

   Must the rule apply before any file of the app is opened (a branch, merge or lane decision)?
   Then a constitution. Otherwise the ordinance. With no `apps/` folder, `.stratum/constitution.md`
   is the only target.
6. **Pointers.** If `AGENTS.md` is missing, create it:
   ```markdown
   # <project name>

   Before any work, read and follow `.stratum/constitution.md`. It holds the project rules and
   overrides tool defaults. Specs live in `specs/`.
   ```
   If `CLAUDE.md` is missing, create it with two lines: `@AGENTS.md` and
   `@.stratum/constitution.md`. If either exists, show the user the lines to add and ask.
7. **Statusline.** The statusline needs this machine's plugin path, so it goes in
   `.claude/settings.local.json` (not committed). Merge in
   `"statusLine": {"type": "command", "command": "bash <plugin root>/statusline/st-statusline.sh"}`
   with the absolute plugin root. Keep every other key. If `.stratum/powerline.json` is missing,
   ask the user in one question for a theme (`rose-pine` default, `nord`, `tokyo-night`,
   `gruvbox`, `dark`, `light`) and a shape (`arrow` default, `rounded`, `slanted`, `blocks`,
   `flat`; the first three need a Nerd Font), and whether to show the Token Weather line (`yes`
   default, `no` writes `"weather": false`). The Token Weather line follows the theme. Write
   `.stratum/powerline.json` with the keys the user changed from the defaults, or `{}` if none.
8. **Duplicate plugins.** Stratum ships its own ponytail and Token Weather hooks. For each plugin
   in `~/.claude/settings.json` `enabledPlugins` that is `ponytail@ponytail` or has `token-weather`
   in its name and is `true`, merge `"<key>": false` into `enabledPlugins` in the project's
   `.claude/settings.json`. Keep every other key. Never change global files.
9. **Graphify.** If `graphify --version` is older than 0.9.74 or missing, ask the user, then run
   `uv tool install --force graphifyy` (or `pip install -U graphifyy` if `uv` is missing) and check
   the version again. When it is 0.9.74 or later, run `graphify hook install` and confirm with
   `graphify hook status`. If the user says no, list it under what they still need to do.
10. **Tool check.** Run the checks from `/stratum:st-status` steps 4 and 5 and report missing tools
   and duplicate installs.
   Then, when `bash <plugin root>/scripts/st-figcraft.sh check` prints a line, ask one question:
   install FigCraft for the custom design mode (optional, default no)? Yes: print the install
   command for this machine from the Install line of `<plugin root>/skills/st-design/design-tool.md`,
   with `<arch>`, `<rel>`, `<pkg>` and `<install>` filled in. Never run it. List it under what the user still needs to do.
   On yes, also merge each tool name on the Tools line of `<plugin root>/skills/st-design/design-tool.md`
   into `permissions.allow` in the project's `.claude/settings.json`. Keep every other key. Those
   tools then run without a prompt. Other FigCraft tools still ask.
   When `check` prints nothing, ask instead: "FigCraft is installed. Allow its 11 tools in this project (default yes)?" On yes, do the same merge.
   For both merges, add no server-wide `mcp__plugin_stratum_figcraft` entry and do not add a name that is already there.
11. **Advisor.** If `.stratum/advisor.json` is missing, ask the user in one question: advisor mode `auto` (recommended: the risk level picks Codex, `/advisor` or both at each point; needs `codex` logged in for Codex), `codex` (Codex reviews the plan and a test red after 2 tries), `both` (Codex, then `/advisor` if set), or `off` (no Codex, nothing sent to OpenAI)?
   Write `.stratum/advisor.json` as `{"mode": "<answer>"}`. It is committed. New projects get the file here; without it the advisor is off. Say how to change it later: run `/stratum:st-model advisor`, for example `/stratum:st-model advisor model <name> effort <level>`. Optional `model` and `effort` keys pick the Codex model and reasoning effort; without them Codex uses its own default model and effort.
   Then, if `.stratum/review-limit` is missing, ask a second question: how many reviews may one PR get before the st-pr loop asks (default 5)? Run `bash <plugin root>/scripts/st-pr-loop.sh limit <answer>`. The file is committed. Say how to change it later: `/stratum:st-model reviews <n>`.
12. **Git instructions.** Claude Code's built-in git instructions teach commit messages in a heredoc, which the git guard denies. If `.stratum/git-instructions-kept` exists, or the setting is already set at any level (`CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS` is set, or `includeGitInstructions` is in `.claude/settings.json`, `.claude/settings.local.json` or `<config folder>/settings.json`, where the config folder is `$CLAUDE_CONFIG_DIR`, else `~/.claude`), skip this step. Else ask one question: turn them off in the project (`.claude/settings.json`, recommended: all machines), for the user (`<config folder>/settings.json`: all projects on this machine), only locally (`.claude/settings.local.json`: this repo on this machine), or not at all? Merge `"includeGitInstructions": false` with jq into only that file. Keep every other key. A missing file is made as `{"includeGitInstructions": false}`. A file that is not valid JSON: write nothing, and name the file in the report. Not at all: write no settings file, and write the empty file `.stratum/git-instructions-kept` so the question is not asked again. The user answer is the only time st-init writes a global file.
13. **Report** in one block: files created, files skipped because they existed, what the user
   still needs to do. Commit only the created or changed project files (`.stratum/state.json`,
   `.stratum/constitution.md`, `.stratum/review-limit`, `.stratum/advisor.json`, `.stratum/git-instructions-kept`, `.stratum/commit-standard`, `.gitignore`, `AGENTS.md`, `CLAUDE.md`, `.claude/settings.json`), minus each file that `git check-ignore` prints,
   through the commit guard. One of these files that the `git status` from before step 1 names, or
   that holds a change st-init did not make when you look right before the commit, is not committed: name it in the report, and say that the user commits it, because the team does not get its rules and lines before that. End the commit with `-- <paths>`, so files the user staged before stay out of it. When `.stratum/commit-standard` exists, the commit subject is `chore(stratum): set up Stratum`.
