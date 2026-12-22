# Stratum audit for Claude Opus 5.6

- Date: 2026-12-22
- Repo: `~/Desktop/stratum`, `main` at `b6312d5`, version 0.27.21
- Method: 3 parallel auditors, then 1 adversarial verifier. The main findings were checked again against the source.
- State: read-only phase finished. The tracked files are unchanged (file hashes compared before and after). Nothing is approved yet.

## Result

Stratum has no Opus 5.6 API breaks. It never calls the API directly, pins no model ID and edits no message history. The two breaks below are places where Stratum misreads Claude Code output.

The verifier confirmed 17 of 18 findings, most with corrections. All approved together remove about 900 lines.

## 1. Hard breaks

| Item | Where | Problem | Net lines |
|---|---|---|---|
| **H1** | `hooks/st-phase.py:122-125, 241-261`; `skills/st/SKILL.md:36-38` | The hook reads the `Lane: x, risk y` line only from normal text. Newer models often return it reworded in a thinking block. The old risk then stays, and the advisor choice can be wrong. | +18, with tests |
| **H2** | `scripts/st-worker.sh:227`; `tests/test_st_worker.sh:3234, 3237` | The stall check no longer recognizes the spinner line, so a frozen worker looks alive. The test passes only because it uses the old format. | 0 |

Evidence:
- **H1:** 16 lane lines lost and 18 kept in this laptop's logs, from Opus 5.5 and Fable 5.2. The migration guide says 5.6 does the same, but no 5.6 lane start is in the logs yet.
- **H2:** reproduced. Two screens that differ only in the spinner line give two digests with the old filter and one digest with the new filter. Not tested on a live frozen worker.

### H1 fix
1. In `turn_text()`, for a lane Skill call, or an Agent call with type `stratum:st-build` or `stratum:st-quick`, also emit the `RISK` matches found in `input.args` or `input.prompt`. Put them before the START marker.
2. In `main()`, on PreToolUse, append the same matches from the current `tool_input`. Append only the matched prefix, never the full prompt.
3. For `define_before`, test `RISK.sub('', desc).strip()`, so a redo that carries only the Lane line does not count as a description.
4. In `skills/st/SKILL.md:38`, replace the first sentence with: "Also put `Lane: <lane>, risk <level>` on its own line in the args of the lane skill, or in the prompt of the agent: the Stratum hook writes the risk from it."
5. Add test cases: the line only in the tool input; an older text line plus a newer input line, then Stop; an agent of another type that quotes a Lane line.

- Also touches: `tests/test_phase_hook.py`, `DESIGN.md:291-295`, `docs/harness/model/hooks.c4`, `docs/harness/model/skills-core.c4`
- Risk: this hook also controls run grants, so the grant tests must stay green. Needs one live `/stratum:st` run on Opus 5.6.

### H2 fix
- Line 227: `LC_ALL=C.UTF-8 grep -avE 'esc to interrupt|^[[:space:]]*[^[:space:]] [^(]*… \(([^)]* )?[0-9]+[hms]'`
- Change the two SP4 fixture lines to real 2.1.354 spinner lines. Check that SP4 fails on the old filter.
- Risk: a worker that thinks for about 27 minutes with no change now shows as `stalled`. The skill only tells the user and never stops the worker.

## 2. Delete / collapse

| Item | Where | Why | Net lines | Reverses |
|---|---|---|---|---|
| **D1** | `sr-opus-5.md:1-152`; line 8 of all 16 `agents/st-*.md` | Every agent reads chat rules written for the user. They conflict with the agents' own report format. | -199 | D16 and part of D8, `DESIGN.md:252, 78` |
| **D2** | `procedures/checklist.md:1-309`; `templates/checklist.md:1-44`; `skills/st-define/SKILL.md:52-53` | No later step reads this checklist, and it can ask 5 more questions. | -370 | D22, `specs/010-workflow-overhaul/decisions.md:31` |
| **D3** | `procedures/analyze.md:1-186`; `agents/st-inspect.md:33-34`; `skills/st-inspect/SKILL.md:20` | `st-inspect` already has its own copy of these checks. | -195 | none |
| **D4** | `agents/st-build.md:13-15`; `agents/st-design.md:13`; `agents/st-quick.md:13-15`; `agents/st-test.md:14-16` | This old Ponytail text conflicts with the text that the hook adds. | -6 | part of D8, `DESIGN.md:78-80` |
| **D5** | `hooks/st-handoff-facts.sh:9-29, 34` | The phase, lane and feature facts are often wrong. The current handoff contradicts itself. | -26 | part of D18, `DESIGN.md:269-270` |
| **D6** | See the fix below | Each commit starts a separate agent: 872 runs in the logs. The orchestrator can commit directly under the same guard. | -10 | D7 in `DESIGN.md` |
| **D7** | `scripts/st-shell-writes.sh:1-29`; `skills/st/SKILL.md:92`; `skills/st-build/SKILL.md:28`; `skills/st-quick/goal.md:18-19` | This scan runs after every code agent. The logs show no catch. | -110 | issue #103 |

### D1 fix
- Delete `sr-opus-5.md` and line 8 in the 16 agents. Delete D16 and "Read `sr-opus-5.md` first." in D8.
- Also touches: `docs/commands.md:63`, `docs/harness/model/agents.c4`, `docs/harness/model/data.c4:414-419`, `tests/test_session_hooks.sh:33, 57`, `tests/test_on_demand.sh:75, 78, 81, 171`, `tests/test_research.sh:109`
- Risk: users without a similar `CLAUDE.md` lose the style rules (banned phrases, flattery, emoji) in agent reports.

### D2 fix
- Delete step 4 and "run the checklist" in the `st-define` description. Delete both checklist files. In `procedures/specify.md:81`, drop "using the checklist template structure".
- Keep `checklists/` in `README.md:157`, because `requirements.md` stays there.
- Also touches: `README.md:70`, `DESIGN.md:133`, the harness model files, `tests/test_harness_model.sh`. Rebuild the generated docs.
- Risk: a requirement question that the grill, the spec step and Inspect all miss. It is not known if other projects tick these lists.

### D3 fix
- Move the four severity definitions (`procedures/analyze.md:120-123`) into the Report section of `agents/st-inspect.md`. Then delete the file and its two pointers.
- Also touches: the harness model files, `docs/harness/views/1-full.c4:67`, `tests/test_harness_model.sh`, `tests/test_inspect.sh`. Rebuild the generated docs.
- Risk: the 50-finding cap and the stop on a missing spec, plan or tasks file go away.

### D4 fix
- Delete the `[PONYTAIL]` paragraph in the four files. In `st-build`, `st-quick` and `st-test`, change the existing line to: "Add no comments except `ponytail:` markers. The why goes in the commit message." Add that line to `st-design`.
- Risk: when Ponytail is off, or `node` is missing, code agents get no minimal-code rule. The T1 matcher must keep these four agents.

### D5 fix
- Delete the python block and the `${state}` line. Keep the branch, the commits and the uncommitted files.
- Also touches: `tests/test_session_hooks.sh:13-14, 24-25`, `README.md:305-306`, `docs/harness/model/hooks.c4:64, 207-209`, `docs/harness/atlas/data.mjs:180-181`. Rebuild the generated docs.
- Risk: a Build session that ends with no handoff loses its task count in the next session's first message. The count is still in `tasks.md`.

### D6 fix
- In the lane skills, the orchestrator runs `git status --short`, then one Bash call `git add <paths> && git commit -m '<subject>' -m '<body>'`, then `git log -1 --stat`. It checks that only the listed files are in the commit.
- Keep exactly that commit form, because the worker approval accepts only `git add` and `git commit` parts.
- Change `AGENT_DENY` in `hooks/st-git-guard.py:40-41` to say that the orchestrator commits the files. Keep the `st-git` agent for `/stratum:st-git`, and keep the deny for other agents.
- Places: `skills/st-build/SKILL.md:35, 41, 87`; `skills/st-fast/SKILL.md:29, 38`; `skills/st-quick/SKILL.md:13, 15`; `skills/st-quick/goal.md:20`; `skills/st-close/SKILL.md:56-57, 61`; `skills/st-define/SKILL.md:61`; `skills/st-inspect/SKILL.md:27, 36`; `skills/st-worker/SKILL.md:64, 70`
- Also touches: `skills/st/SKILL.md:46-48, 80`, `skills/st-design/SKILL.md`, `skills/st-constitution/SKILL.md`, `skills/st-plan/SKILL.md`, `skills/st-build/advisor.md`, `DESIGN.md`, `README.md`, `docs/commands.md`, `docs/harness/`, and 9 test files: `test_git_guard.py`, `test_on_demand.sh`, `test_inspect.sh`, `test_phase_hook.py`, `test_lane_steps.sh`, `test_model_files.sh`, `test_update_rules.sh`, `test_goal_check.sh`, `test_st_worker.sh`
- Risk: the widest change. The guard does not compare the staged files with the task's list, so a file that was already staged can slip in unless the log check is done.

### D7 fix
- Remove the scan and its re-check text from the three skill files. Delete the script and `tests/test_shell_writes.sh`. Keep the "Never write a file through Bash" lines.
- Also touches: `tests/test_lane_steps.sh:60-75`, `tests/test_phase_hook.py:408`, `docs/harness/model/scripts.c4:69`, `docs/harness/atlas/data.mjs:144`. Rebuild the generated docs.
- Risk: nothing checks the "no shell writes" rule after this.

## 3. Prompt / config fixes

| Item | Where | Fix | Net lines |
|---|---|---|---|
| **T1** | `hooks/commands.json:71-81` | Do not send the coding rules to 5 agents that write no code. | +1 |
| **T2** | `agents/st-review.md:41-45, 76` | Stop the second full review. Use only the skill's Lean part. | -3 |
| **T3** | `agents/st-ponytail-audit.md:3, 11, 21, 30-31`; `agents/st-ponytail-debt.md:21, 30` | Match the report format to the current skills. | -3 |
| **T4** | `procedures/plan.md:45-46, 50-55` | Remove the unlimited "best practices" research. Small gain. | -9 |
| **T5** | `skills/st-define/SKILL.md:35-37`; `procedures/specify.md:35` | Always make the feature folder before the grill, so decisions cannot go into the previous feature. | 0 |
| **T6** | `skills/st-worker/SKILL.md:36, 47` | Do not stop the user every 9 minutes for a healthy worker. Needs H2. | 0 |
| **T7** | `.stratum/state.json` (committed version) | Reset it. New worktrees start with the false state "009, inspect". | 0 |
| **T8** | GitHub repo setting | The user turns on "Automatically delete head branches" and deletes the four old merged branches once. | 0 |

### Details
- **T1:** add `"matcher": "^(?!stratum:st-(git|monitor|close|triage|research)$)"` to the SubagentStart entry. Live check: `st-git` gets no Ponytail text and `st-build` does. Also touches `docs/harness/model/hooks.c4` and the generated docs.
- **T2:** replace steps 5 and 6 with: "5. Load the `st-ponytail-review` skill (Skill tool) and use only its Lean item on the same diff. Report those findings as `simplify`, in the format below." Delete line 76.
- **T3:** in the audit agent, change "over-engineering audit" to "quality audit" and delete step 3. Set its report to: "Line 1: the skill's `Verdict:` line. Then its findings, `Lean:` and `Not checked:`." In the debt agent, delete step 3 and use `No shortcut debt. Clean ledger.` Also touches `DESIGN.md:72`.
- **T4:** delete the two bullets and the example code block under step 2. Keep steps 1, 2 and 3 and their numbers, because tests pin line 41.
- **T5:** in `st-define` line 35, start with "Before the first grill question, make the feature folder first". Line 37 becomes "The grill writes its decisions to `<folder>/decisions.md`." In `specify.md:35`, delete "for research during the grill".
- **T6:** line 36: add `--beat <scratchpad file>` to the `wait` command. Line 47: "`working` (the bound ran out): run it again. `stalled` (exit 8): tell the user with the pane id, and ask whether to wait more or stop it." This changes `specs/008-herdr-workers/spec.md:165-166`. Needs one live worker run.
- **T7:** on `main`, save the local file, run `git update-index --no-skip-worktree .stratum/state.json`, commit `{"feature_directory": null, "phase": null, "lane": null}`, then put the local values and the flag back. Do the same save and restore on the PC around the pull.

## 4. Rejected or not real

- **R1. Remove the `st-quick` agent:** rejected. The saving is not proven, and the edit would move to the more expensive main session.
- **R2. Duplicate SessionStart rules:** already fixed in `de11e50`. Only the agents' copy is left (D1).
- **R3. Two-line handoff summary:** not worth it. The handoff costs about 1,500 tokens, and sessions use it: 17 of 21 recent sessions did not open the file again. D5 removes the wrong part.
- **R4. `branch_delete` conflict:** not real. That option covers local branches only (`.claude-plugin/plugin.json:49-60`). Remote deletion is always blocked (`hooks/st-git-guard.py:454-456`).
- **R5. Replace lanes or workers with native workflows:** no. Workflows cannot hold the user's gates or reach another machine.
- **R6. New Opus 5.6 prompt lines:** none. The migration guide says Claude Code does not need them.
- **R7. Shorter `st-worker` read for monitors** (`agents/st-monitor.md:19`): the problem is real, but the fix adds 3 lines, so it breaks the net-zero rule.

## 5. PR sequence

1. **Delete:** D1
2. **Delete:** D2, D3
3. **Delete:** D4, D5, and D7 if approved
4. **Delete:** D6 alone, because it has the widest reach
5. **Fix breaks:** H1, H2
6. **Tune:** T1 to T6

T7 is one commit on `main`. T8 is a GitHub setting for the user.

**Recommendation:** everything except D7. Without that scan, nothing checks the "no shell writes" rule.

## Not checked

- The repo tests did not run.
- The logs come from the laptop only, not from the PC.
- The auditors did not read most of the forked design skills in full.
- The `figcraft` MCP server did not connect, so it was not tested.
- H1, T1 and T6 each need one live test.
