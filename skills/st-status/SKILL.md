---
name: st-status
description: "Show where Stratum work stands: feature, phase, lane, tasks done, git guard options, next gate, missing tools, duplicate installs, days since the last upstream sync, and model overrides."
---

# /stratum:st-status

Plugin root is two levels up from this skill's base directory. Gather, then report in one short
block. Change nothing.

1. **Work:** from `<project>/.stratum/state.json`: feature dir, phase, lane. Tasks done and total
   from `<feature dir>/tasks.md` (lines `- [x]`/`- [X]` against all `- [ ]`/`- [x]` task lines).
2. **Next gate:** Define → "you agree the spec"; Plan → "you answer its open decisions";
   Inspect → "you OK the build"; Build → "none unless blocked"; Close → "push on your word";
   Fast lane → "you OK the change plan"; Design lane → "you OK the reference screen" in the new
   look mode, "you OK the screen" in the custom mode, "you OK the commit" in the autonomous mode.
   The saved state does not hold the mode, so when this session did not run the Design lane,
   show all three gates, each with its mode.
3. **Git guard:** the commit setting: the value of `commit` in `<project>/.stratum/git-guard.json`,
   else the option under the `stratum@...` key of `pluginConfigs` in `~/.claude/settings.json`,
   else `ask`. Show it and where it comes from (repo file, global option, default).
   Change the repo file by hand, the global one in `/config` or `/plugin config`.
   Then the git rules: run `python3 <plugin root>/scripts/st-rules.py show '<folder>'`, with the folder where
   this session started: a session in a subfolder does not load the project file of the top. Each `deny`
   or `ask` line is a missing rule: show how many. Each `old` line is a stricter old value with no
   effect now: show it. It fails: say that the check failed. No line: say the rules are complete.
4. **Tools:** check each and name any missing or too old: `git`, `python3`, `node`, `bunx`
   (statusline), `herdr` and `jq` (optional, for `st-herdr-workspace` and `st-worker`), `graphify --version` (needs 0.9.74 or later for Dart), and whether the graphify
   post-commit hook is installed (`graphify hook status`). For graphify too old or missing, give
   `uv tool install --force graphifyy`; for no hook, give `graphify hook install`.
   Design lane: run `bash <plugin root>/scripts/st-design-check.sh` from the project root and print its lines word for word: node 18 or later, `puppeteer-core`, and Chrome or Chromium, each missing one with its install command.
   FigCraft is optional, for the custom mode: run `bash <plugin root>/scripts/st-figcraft.sh check` and print its lines word for word under `FigCraft (optional, for the custom mode):`, or `FigCraft (optional, for the custom mode): ok` when it prints none.
5. **Duplicates:** list Stratum skills that also exist outside the plugin and could run twice or
   clash: `~/.claude/skills/{grill-me,grilling,impeccable,graphify,ui-ux-pro-max,hallmark,emil-design-eng,mobile-native,break-ui,pick-ui-library,animate-expo}`, the ponytail
   plugin and the `emil@emilkowalski` plugin in `~/.claude/settings.json` `enabledPlugins`, a token-weather plugin. Name them and say
   which to turn off for this project. For each global `ponytail@ponytail`, `emil@emilkowalski` or token-weather plugin
   that is on and not set to `false` in the project's `.claude/settings.json` `enabledPlugins`,
   give the line to add: `"<key>": false`. Never change global files.
6. **Upstream sync:** days since `synced` in `<plugin root>/vendor.lock`. Over 30 days: say so.
7. **Model overrides:** from `<project>/.stratum/models.json`, list each agent in the file with its
   model and effort. For a key the entry does not set, show the default: the model from the
   `model:` line in `<plugin root>/agents/<agent>.md`, effort `default`. `st-worker` has no agents
   file: its default model is the user's claude default, and its `effort` has no effect (the script
   passes only `model`). Say the values come from
   `.stratum/models.json` and change with `/stratum:st-model` or by editing the file. No file or no
   entries: say every agent uses the plugin defaults. A bad file: say so and quote the problem.
   To find the problem, run from the project root `echo '{"tool_input":{"subagent_type":"stratum:st-inspect"}}' | python3 <plugin root>/hooks/st-models.py`
   (read-only) and quote the deny reason and the `systemMessage` warning it prints. Bad JSON or a top level that is not an
   object stops every Stratum agent start. A bad entry stops only its own agent's start; for any other agent it shows a warning.
