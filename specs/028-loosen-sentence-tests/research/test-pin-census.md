# Research: test pin census (checks in tests/ that read skills/, agents/, procedures/, templates/)
Written by: st-research

## Round 1

### Scope

Every check in `tests/` (all `.sh`, `.py`, `.mjs` files) that greps or reads text from a file under `skills/`, `agents/`, `procedures/` or `templates/`, in any form: TABLE rows, tab-separated rows, `check '... grep ...'` lines, Python or JS reads. Questions Q1 to Q4 from the brief. No plan file. No tests were run.

### Key facts

#### Q1. List each test file with its count of such checks.

28 test files hold 1296 pins. The table under Q2 gives the count per file in the Pins column.

Unit and exclusions:

- U1. One pin is one text (or one computed property) checked against one in-scope file. A table row is one pin. A loop makes one pin per pass: `tests/test_session_hooks.sh:53-56` is 17 pins (one per `agents/*.md`), `tests/test_model_files.sh:43` is 17, `tests/test_model_hook.py:266-269` is 26 (17 agents, 4 models, 5 efforts from `hooks/st-models.py`), `tests/test_lock_rules.sh:11-13` is 8.
- U2. Left out: `[ -f ]` and `[ -e ]` checks, folder listings that read no file text (`tests/test_inspect.sh:89`, `:112`, `tests/test_no_frontend_design.sh:12`, the `coverage-*` listings of `tests/test_harness_model.sh:129-136`), and rows whose target is outside the four folders (README.md, DESIGN.md, THIRD_PARTY_NOTICES.md, specs/, scripts/, hooks/, tests/).
- U3. Hook output: checks that grep the output of `hooks/st-session-start.sh` read no in-scope file and are not counted. These are the 12 `hook` rows of `tests/test_on_demand.sh:98-109`, its checks at lines 111-112, and the other checks of `tests/test_session_hooks.sh` (37 `check` calls besides line 55). Hook checks fed an in-scope file are counted in the outcome class: `tests/test_model_files.sh:20-21` run `hooks/st-models.py` on a copy of `templates/models.json`.
- U4. Source of the counts: table rows were parsed from each heredoc block (949 in-scope rows). Inline checks (347 pins) were read line by line and entered by hand. Variables were taken from the test file text (`tests/test_screen_rules.sh:7-43`, `tests/test_test_scope.sh:6-11`, `tests/test_lock_rules.sh:7-9`, the `read -r` heredocs of `tests/test_research.sh:22-39` and `tests/test_on_demand.sh:257-259`).

Pins and reported lines are not the same count:

- Files with grouped rows print one `ok`/`FAIL` line for all rows with the same name. The helpers are `phrases()` (`tests/test_on_demand.sh:9-23`, `tests/test_design_lane.sh:7-17`, `tests/test_inspect.sh:10-26`, `tests/test_research.sh:9-20`, `tests/test_triage_rules.sh:7-17`) and `rows()` (`tests/test_lane_steps.sh:6-22`).

| Test file | Rows (in scope) | Reported checks for those rows |
|---|---|---|
| `tests/test_on_demand.sh` | 239 | 143 |
| `tests/test_design_lane.sh` | 148 | 68 |
| `tests/test_inspect.sh` | 105 | 71 |
| `tests/test_research.sh` | 90 | 62 |
| `tests/test_lane_steps.sh` | 36 | 33 |
| `tests/test_triage_rules.sh` | 5 | 5 |

- Some single checks hold many pins: `tests/test_model_files.sh:43` (17), `tests/test_model_hook.py:266-269` (26), `tests/test_phase_hook.py:309-324` (19), and `check` lines with several greps (for example `tests/test_design_lane.sh:70`, `tests/test_on_demand.sh:28`, `:64`, `tests/test_research.sh:44-45`, `tests/test_advisor_config.sh:254`).

Files with no in-scope read: `test_advisor.sh`, `test_advisor_matrix.sh`, `test_advisor_waive.sh`, `test_approve_hook.py`, `test_codex_agent.sh`, `test_design_check.sh`, `test_figcraft.sh`, `test_herdr_workspace.sh`, `test_lock.sh`, `test_shell_writes.sh`, `test_statusline.sh`, `test_st_worktree.sh`, `test_token_weather.mjs`, `test_pr_workflow.mjs` (reads `workflows/pr.js`, `tests/test_pr_workflow.mjs:5-9`). Three files name the folders but read no real in-scope text: `test_prereq.sh` (compares a printed path, `:46`, `:76`), `test_st_update.sh` (writes fixture copies under `$tmp/mkt`, `:52-56`, `:675`, `:705`), `test_st_worker.sh` (`:268` is fixture text).

Rows in counted files that were dropped as out of scope (U2): `test_worker_rules.sh` 32 (23 specs/, 6 README, 2 hooks/, 1 scripts/), `test_inspect.sh` 18, `test_on_demand.sh` 14 plus 12 hook rows, `test_update_rules.sh` 8, `test_lane_steps.sh` 3, `test_research.sh` 3, `test_advisor_rules.sh` 2, `test_risk_rules.sh` 2, `test_design_lane.sh` 1. Inline: `test_screen_rules.sh` 16 (4 README, 4 DESIGN, 5 specs/010, 3 THIRD_PARTY_NOTICES), `test_advisor_config.sh` 3 (README D2 to D4).

#### Q2. Class each check. Counts per class per file.

Class rules, applied in this order:

- C1. negative: the check passes only when the text is absent (a `gone` table, `! grep`, `assertNotIn`).
- C2. outcome/hook: the check passes on a computed result, not on a literal text. This is a count, a line order, a set compare, a Python parse, or a script or hook run on the file's text.
- C3. token: one of these:
  - no space in the text (a lone plain word like `money` is short)
  - a single backtick span with no space inside
  - a frontmatter line `name:`, `tools:`, `model:`, `disable-model-invocation:`
  - a text that starts with a command word (`git`, `gh`, `bash`, `<plugin root>/scripts/...`, `st-*.sh`, `xargs`, `sha256sum`, and others) and holds no `. X` or `: X` sentence break
  - overrides on table rows the word rule called short: a list of backtick spans only, `<Name> tool`, a fragment with `--flag`, a `key: value` format line, `command -v codex`, `live-server stop` (18 rows, listed in F-OV)
- C4. short: 5 words or fewer (split on spaces). long: more than 5 words.
- C5. For the 949 table rows, C1 to C4 were applied by script, so their long count follows from the word rule. The token or short line is a judgment at the edges. Rows left as short include script output lines (`no advisor: mode off`, `Not reviewed (uncommitted)`) and short command mentions inside words (`Run \`git fetch\`.`, `tests/test_on_demand.sh:359`).
- C6. The 347 inline pins were classed by hand. These depart from C3 and C4:
  - `tests/test_research.sh:143-148`: six command pins classed token. Two start with `d=` and `p=`, which C3 does not list.
  - `tests/test_worker_rules.sh:168-169`: 13 report format lines classed token. By C4, some are long (`<the exact dialog, question or request text>`, `- <question> -> <answer>. advisor: <one line>. Codex: <verdict line>.`).
  - `tests/test_advisor_config.sh:266`: `run \`bash <plugin root>/scripts/st-advisor-config.sh <words>\`` classed token.
  - `tests/test_model_files.sh:42`: `grep -qw model`, `grep -qw effort` classed token (one-word greps).
  - `tests/test_model_files.sh:52`: the step heading `4. **Tools:**` classed short.

| Test file | Pins | token | short (5 words or fewer) | long (more than 5) | negative | outcome/hook |
|---|---|---|---|---|---|---|
| `tests/test_advisor_config.sh` | 17 | 2 | 1 | 10 | 2 | 2 |
| `tests/test_advisor_rules.sh` | 31 | 1 | 0 | 25 | 5 | 0 |
| `tests/test_design_lane.sh` | 164 | 15 | 26 | 113 | 3 | 7 |
| `tests/test_git_guard.py` | 1 | 0 | 0 | 0 | 0 | 1 |
| `tests/test_harness_model.sh` | 2 | 0 | 0 | 0 | 0 | 2 |
| `tests/test_inspect.sh` | 117 | 9 | 34 | 67 | 5 | 2 |
| `tests/test_lane_steps.sh` | 36 | 0 | 0 | 17 | 19 | 0 |
| `tests/test_local_files.sh` | 1 | 0 | 0 | 0 | 0 | 1 |
| `tests/test_lock_rules.sh` | 8 | 0 | 0 | 8 | 0 | 0 |
| `tests/test_model_files.sh` | 45 | 30 | 8 | 3 | 0 | 4 |
| `tests/test_model_hook.py` | 26 | 26 | 0 | 0 | 0 | 0 |
| `tests/test_no_frontend_design.sh` | 1 | 0 | 0 | 0 | 1 | 0 |
| `tests/test_on_demand.sh` | 304 | 80 | 64 | 134 | 16 | 10 |
| `tests/test_phase_hook.py` | 19 | 0 | 0 | 3 | 16 | 0 |
| `tests/test_plan_rules.sh` | 33 | 0 | 0 | 29 | 4 | 0 |
| `tests/test_pr_skill.sh` | 18 | 2 | 5 | 11 | 0 | 0 |
| `tests/test_research.sh` | 104 | 12 | 8 | 81 | 2 | 1 |
| `tests/test_risk_rules.sh` | 13 | 0 | 0 | 12 | 1 | 0 |
| `tests/test_screen_rules.sh` | 32 | 7 | 1 | 17 | 7 | 0 |
| `tests/test_session_hooks.sh` | 17 | 0 | 0 | 17 | 0 | 0 |
| `tests/test_shortcuts.sh` | 6 | 4 | 1 | 0 | 0 | 1 |
| `tests/test_state.sh` | 9 | 0 | 0 | 7 | 2 | 0 |
| `tests/test_test_scope.sh` | 9 | 0 | 0 | 8 | 1 | 0 |
| `tests/test_triage_rules.sh` | 10 | 0 | 1 | 4 | 5 | 0 |
| `tests/test_update_items.sh` | 5 | 1 | 0 | 0 | 0 | 4 |
| `tests/test_update_rules.sh` | 82 | 9 | 11 | 60 | 2 | 0 |
| `tests/test_verify.sh` | 6 | 4 | 0 | 0 | 2 | 0 |
| `tests/test_worker_rules.sh` | 180 | 21 | 1 | 125 | 28 | 5 |
| Total | 1296 | 223 | 161 | 751 | 121 | 40 |

Notes per class:

- F1. long: 751 pins, 58 percent. Six files hold 580 of them: `test_on_demand.sh` 134, `test_worker_rules.sh` 125, `test_design_lane.sh` 113, `test_research.sh` 81, `test_inspect.sh` 67, `test_update_rules.sh` 60.
- F2. Some long pins hold a hook token inside a sentence. Examples: S1 to S6 of `tests/test_state.sh:10-15` (`Phase: done`, `Build done.`, `Lane:`), `tests/test_phase_hook.py:320-324` (`say \`Phase: done\` on its own line`), and the 17 report-tag pins of `tests/test_session_hooks.sh:55` (`Start your report with \`[<agent>]\` on its own line.`).
- F3. Scoped long pins: the text must sit inside one part of the file. `tests/test_update_rules.sh:81-109` (SCOPED rows, between two regex lines), `tests/test_worker_rules.sh:124-164` (a `## <section>` of `agents/st-monitor.md`, or step 4 of `## Big decisions`), `tests/test_update_rules.sh:72-74`, `tests/test_model_files.sh:23`, `:26-27`, `tests/test_worker_rules.sh:219`, `:221`, `:225-226` (a numbered step).
- F4. negative: 121 pins. `test_worker_rules.sh` 28 (24 rows of the `gone` table at `:178-218`, plus `:171`, `:223`, `:224`, `:229`). `test_lane_steps.sh` 19 (`gone` mode rows). `test_phase_hook.py` 16 (`:310-313` stale `Write \`lane\``, `Set \`lane\``, `Set \`phase\`` in 5 skills, plus `:318-319`). `test_on_demand.sh` 16. Seven negatives scan many files:
  - `tests/test_state.sh:20`: `st-state.sh` in skills, procedures, agents, hooks, scripts
  - `tests/test_inspect.sh:165`: `docs/lessons.md` in agents, skills, DESIGN.md, README.md
  - `tests/test_triage_rules.sh:27` and `tests/test_lane_steps.sh:35`: `skills/*/SKILL.md`
  - `tests/test_on_demand.sh:54`: the pattern `` `st-x` (`stratum: `` in `skills/*/SKILL.md`
  - `tests/test_test_scope.sh:28`: every `full (test )?suite` line in all four folders must hold an allowed sentence
  - `tests/test_worker_rules.sh:223`: a regex over README.md, DESIGN.md and seven folders
  - Two more are `git grep` over the whole repo (Q4).
- F5. outcome/hook: 40 pins.
  - Counts: `tests/test_on_demand.sh:27` (5 skills), `tests/test_inspect.sh:84`, `tests/test_design_lane.sh:71-72`, `tests/test_research.sh:43`, `tests/test_worker_rules.sh:171`, `:173`, `tests/test_on_demand.sh:260`.
  - Order: `tests/test_advisor_config.sh:260`, `:264`, `tests/test_on_demand.sh:256`, `tests/test_worker_rules.sh:174-176`.
  - Parse or set: `tests/test_design_lane.sh:26-37`, `:47-53`, `:67`, `:76`, `:77`, `tests/test_on_demand.sh:197`, `:310`, `:311`, `tests/test_worker_rules.sh:172` (agent file equals a fenced block of a spec), `:222`, `tests/test_update_items.sh:11-30`, `tests/test_inspect.sh:115-119`, `tests/test_harness_model.sh:219-225`, `tests/test_local_files.sh:7-10`, `tests/test_model_files.sh:14`, `:53`.
  - Run on extracted text: `tests/test_shortcuts.sh:69-72` (a command taken from `skills/st-close/SKILL.md` and run), `tests/test_git_guard.py:561-567` (the commit subject taken from `skills/st-init/SKILL.md` and passed to the guard).
  - Hook fed a template: `tests/test_model_files.sh:20-21`. Negative controls: `tests/test_update_items.sh:34-58`.
- F6. token: 223 pins. 57 are frontmatter or heading lines (`name:`, `tools:`, `model:`, `disable-model-invocation:`, `# /stratum:<skill>`). 45 are loop pins over names (`tests/test_model_files.sh:43`, `tests/test_model_hook.py:266-269`, `tests/test_on_demand.sh:386`). The rest are commands, script names, paths and the 18 override rows.
- F-OV. The 18 override rows (token, not short): `tests/test_design_lane.sh:123`, `:124`, `:125`, `:234`, `tests/test_advisor_rules.sh:35`, `tests/test_update_rules.sh:20`, `:55`, `:67`, `:97`, `tests/test_inspect.sh:71`, `:92`, `tests/test_on_demand.sh:116`, `:128`, `:339`, `:367`, `:369`, `tests/test_worker_rules.sh:75`, `:76`.

#### Q3. Which checks pin the same text in more than one test file?

The scan used the literal text of every pin, also of count, order, extract and loop pins.

D1. Same text, same target file, in two or more test files: 46 groups.

| # | Target | Class | Text (start) | Pins |
|---|---|---|---|---|
| D1.1 | `skills/st-close/SKILL.md` | long | After the commit lands, say `Phase: done` on its own line ... | `tests/test_state.sh:10` S1, `tests/test_inspect.sh:184` H2 |
| D1.2 | `skills/st/SKILL.md` | long | Put the `Lane:` line at the start of its own line ... | `tests/test_state.sh:12` S3, `tests/test_risk_rules.sh:12` R3 |
| D1.3 | `skills/st/SKILL.md` | long | Before the first lane skill or agent starts, Quick too ... | `tests/test_risk_rules.sh:10` R1, `tests/test_lane_steps.sh:38` row 15 |
| D1.4 | `skills/st/SKILL.md` | long | When the task names GitHub issue numbers ... | `tests/test_triage_rules.sh:20` TP1, `tests/test_lane_steps.sh:41` row 18 |
| D1.5 | `skills/st/SKILL.md` | negative | or at the `st-plan` question | `tests/test_triage_rules.sh:28`, `tests/test_lane_steps.sh:40` row 17 |
| D1.6 | `skills/st-build/SKILL.md` | long | A test marked `[lock]` runs only through the test lock ... | `tests/test_lock_rules.sh:11` L1, `tests/test_lane_steps.sh:32` row 10 |
| D1.7 | `agents/st-test.md` | long | same L1 text | `tests/test_lock_rules.sh:11` L1, `tests/test_lane_steps.sh:48` row 24 |
| D1.8 | `skills/st-build/SKILL.md` | long | When the user said "build with workers" ... | `tests/test_worker_rules.sh:19` W10, `tests/test_on_demand.sh:260` (w10) |
| D1.9 | `skills/st-build/SKILL.md` | negative | merge it into `main` | `tests/test_screen_rules.sh:68`, `tests/test_lane_steps.sh:26` row 4 |
| D1.10 | `agents/st-build.md` | negative | design brief | `tests/test_screen_rules.sh:67`, `tests/test_lane_steps.sh:46` row 22 |
| D1.11 | `skills/st-build/advisor.md` | long | Two rounds at most per point per gate pass ... | `tests/test_advisor_rules.sh:13` A4, `tests/test_on_demand.sh:269` |
| D1.12 | `skills/st-build/advisor.md` | long | `WAIVED sha256 <hash>`: the plan changed only by fixes ... | `tests/test_advisor_rules.sh:16` A7, `tests/test_lane_steps.sh:31` row 9 |
| D1.13 | `skills/st-build/advisor.md` | negative | Then run the same point once more on the changed input. | `tests/test_advisor_rules.sh:43` G1, `tests/test_lane_steps.sh:29` row 7 |
| D1.14 | `skills/st-build/advisor.md` | negative | consult the advisor if one is set (`/advisor`) on the feature's full | `tests/test_advisor_rules.sh:44` G2, `tests/test_lane_steps.sh:27` row 5 |
| D1.15 | `skills/st-inspect/SKILL.md` | long | If the plan changed at Inspect only by fixes of findings ... | `tests/test_advisor_rules.sh:14` A5, `tests/test_lane_steps.sh:33` row 11 |
| D1.16 | `skills/st-init/SKILL.md` | long | advisor mode `auto` (recommended: ... | `tests/test_on_demand.sh:284`, `tests/test_lane_steps.sh:43` row 20 |
| D1.17 | `skills/st-init/SKILL.md` | token | st-update.sh items | `tests/test_model_files.sh:23`, `tests/test_update_items.sh:12` |
| D1.18 | `skills/st-model/SKILL.md` | token | .stratum/models.json | `tests/test_model_files.sh:40`, `tests/test_advisor_config.sh:254` |
| D1.19 | `skills/st-plan/SKILL.md` | long | that every task names its exact test command (`Test:`) ... | `tests/test_plan_rules.sh:18` DL9, `tests/test_lane_steps.sh:36` row 13 |
| D1.20 | `skills/st-plan/SKILL.md` | short | Next phase: `/stratum:st-inspect`. | `tests/test_inspect.sh:94`, `tests/test_triage_rules.sh:24` |
| D1.21 | `skills/st-plan/SKILL.md` | negative | then offer GitHub issues | `tests/test_triage_rules.sh:29`, `tests/test_lane_steps.sh:34` row 12 |
| D1.22 | `skills/*/SKILL.md` | negative | Make GitHub issues from the tasks? | `tests/test_triage_rules.sh:27`, `tests/test_lane_steps.sh:35` row 12 |
| D1.23 | `skills/st-full/SKILL.md` | negative | (asks: make GitHub issues?) | `tests/test_triage_rules.sh:30`, `tests/test_lane_steps.sh:37` row 14 |
| D1.24 | `skills/st-worker/SKILL.md` | negative | a tool permission for the task's own command | `tests/test_worker_rules.sh:181` G2, `tests/test_lane_steps.sh:24` row 2 |
| D1.25 | `skills/st-worker/SKILL.md` | negative | The build loop (/stratum:st-build) does not use workers. | `tests/test_worker_rules.sh:182` G3, `tests/test_lane_steps.sh:25` row 3 |
| D1.26 | `agents/st-plan.md` | negative | Mark tasks that touch no common file `[P]`. | `tests/test_plan_rules.sh:44`, `tests/test_lane_steps.sh:49` row 25 |
| D1.27 | `procedures/tasks.md` | negative | **[P] marker**: Include ONLY if task is parallelizable | `tests/test_plan_rules.sh:45`, `tests/test_lane_steps.sh:50` row 26 |
| D1.28 | `templates/tasks.md` | negative | - [P] tasks = different files, no dependencies | `tests/test_plan_rules.sh:46`, `tests/test_lane_steps.sh:51` row 27 |
| D1.29 | `templates/tasks.md` | negative | Can run in parallel (different files, no dependencies) | `tests/test_plan_rules.sh:47`, `tests/test_lane_steps.sh:52` row 27 |
| D1.30 to D1.46 | `skills/st-model/SKILL.md` | token | `` `<agent>` `` for each of the 17 agents | `tests/test_model_files.sh:43`, `tests/test_model_hook.py:268` |

For D1.30 to D1.46: the `AGENTS` list of `hooks/st-models.py` equals the 17 names of `agents/*.md` (checked by import). `tests/test_model_files.sh:44` (`` `st-worker` ``) is not in this group, because there is no `agents/st-worker.md`.

`tests/test_lane_steps.sh` is in 22 of the 46 groups. Its rows also pin README.md (`:53`) and scripts/ (`:54`, `:62`), which are out of scope.

D2. One pin's text is inside a longer pin on the same file, in another test file (an edit to the shared part breaks both):

- D2.1 `skills/st-close/SKILL.md`: `say \`Phase: done\` on its own line` (`tests/test_phase_hook.py:322`) is inside S1 (`tests/test_state.sh:10`) and H2 (`tests/test_inspect.sh:184`). The same text on `skills/st-fast/SKILL.md` (`tests/test_phase_hook.py:324`) is inside S2 (`tests/test_state.sh:11`).
- D2.2 `agents/st-close.md`: the negative `set \`phase\` to \`done\`` (`tests/test_inspect.sh:189`) is inside the negative of `tests/test_phase_hook.py:319`.
- D2.3 `skills/st/SKILL.md`: two FR-002 rows of `tests/test_design_lane.sh:102-103` are inside R1 (`tests/test_risk_rules.sh:10`) and row 15 (`tests/test_lane_steps.sh:38`).
- D2.4 `skills/st-build/advisor.md`: row 33 (`tests/test_lane_steps.sh:58`) is inside A15 (`tests/test_advisor_rules.sh:24`). `tests/test_on_demand.sh:267` is inside A17 (`tests/test_advisor_rules.sh:26`). `tests/test_on_demand.sh:282` is inside R7 (`tests/test_risk_rules.sh:15`).
- D2.5 `skills/st-plan/SKILL.md`: S5 (`tests/test_inspect.sh:79`) is inside `tests/test_on_demand.sh:295`.
- D2.6 `skills/st-worker/SKILL.md`:
  - `tests/test_on_demand.sh:214` is inside W42 (`tests/test_worker_rules.sh:45`).
  - `tests/test_on_demand.sh:222` is inside W36 (`tests/test_worker_rules.sh:42`).
  - `tests/test_on_demand.sh:240` (must be present) is inside K18 (present, `tests/test_worker_rules.sh:101`) and inside G28 (must be absent, `tests/test_worker_rules.sh:198`).
  - `git merge --no-ff` of the order check `tests/test_on_demand.sh:256` is inside G20 (must be absent, `tests/test_worker_rules.sh:194`).
  - The token `stratum:st-monitor` (`tests/test_on_demand.sh:50`, `:52`) is inside M1, K1, K29, K30 (`tests/test_worker_rules.sh:70`, `:83`, `:117`, `:118`).
- D2.7 `skills/st-handoff/SKILL.md`: `The user said they are done or is ending the session`, the anchor of the order check `tests/test_worker_rules.sh:175`, is inside `tests/test_on_demand.sh:115`.
- D2.8 `skills/st-init/SKILL.md`: the regex anchor `the commit subject is \`` of `tests/test_git_guard.py:566` is inside CS3 (`tests/test_update_rules.sh:74`).
- D2.9 `skills/st-build/SKILL.md`: `/stratum:st-worker`, counted once by `tests/test_on_demand.sh:260`, is inside W10 (`tests/test_worker_rules.sh:19`).
- D2.10 `skills/st-model/SKILL.md`: `make st-close use opus` (`tests/test_model_files.sh:41`) is inside the examples pin of `tests/test_advisor_config.sh:254`.
- D2.11 `agents/st-build.md`: `schema or migration` (`tests/test_on_demand.sh:188`) is inside S2 (`tests/test_test_scope.sh:22`).

D3. Same text on different files, in more than one test file (not one pin, but the same edit pattern):

- `Read \`<plugin root>/sr-opus-5.md\` first` in 5 agents (`tests/test_on_demand.sh:71`, `:74`, `:77`, `:158`, `tests/test_research.sh:84`).
- `git status --porcelain --untracked-files=all` in 4 skills (`tests/test_pr_skill.sh:21`, `tests/test_on_demand.sh:39`, `:336`, `tests/test_research.sh:75`).
- `model: opus` in 7 agents (`tests/test_inspect.sh:28`, `tests/test_on_demand.sh:64` for 3 agents, `tests/test_research.sh:45`, `tests/test_worker_rules.sh:166`, `tests/test_design_lane.sh:70`).
- `disable-model-invocation: true` in 3 skills (`tests/test_design_lane.sh:59`, `tests/test_screen_rules.sh:74`, `tests/test_worker_rules.sh:220`).

#### Q4. Which tests need a git repo to run?

Direct git calls on the plugin root:

| Test | Line | Call | In a folder with no repo |
|---|---|---|---|
| `tests/test_no_frontend_design.sh` | 7 | `git -C "$root" grep -n frontend-design -- ":!specs" ...; [ $? = 1 ]` | git exits 128, the check fails. In the census. |
| `tests/test_inspect.sh` | 87-88 | `(cd "$root" && git grep -qwE 'st-(check|validate)' -- . ':!specs')`, then `[ "$old_rc" = 1 ]` | exits 128, the check fails. In the census. |
| `tests/test_advisor.sh` | 514 | `git -C "$root" check-ignore -q .stratum/advisor/x.md` | exits 128, the check fails. Not in the census (reads `.gitignore`). |
| `tests/test_st_update.sh` | 550-551 | `git -C "$root" check-ignore -v --no-index -- skills/st-hallmark/.hallmark/salt` | exits 128, U33 fails. Not in the census. |
| `tests/test_design_check.sh` | 8, 106-107 | `git -C "$root" status --porcelain` before and after | both outputs are empty, so K11 passes and proves nothing. |
| `tests/test_figcraft.sh` | 8, 183 | same before/after compare | F10 passes with an empty compare. |

Facts for a mutation run:

- The exit 128 results were seen in an empty scratch folder outside any repo: `git check-ignore -q --no-index`, `git grep` and `git status` each exited 128 with git 2.56.1. The tests themselves were not run.
- `git grep` searches "the tracked files in the work tree" (`man git-grep`, git 2.56.1, line 30). A git worktree sees an edit to a tracked file. A new untracked file is not searched.
- Git looks for a repository by moving up into parent folders (`man git`, git 2.56.1, `GIT_CEILING_DIRECTORIES`, lines 1022-1025). A plain copy put inside another repo's tree makes these calls find that outer repo. This was not tried.
- `tests/test_research.sh:151-267`, `tests/test_shortcuts.sh` and other tests make their own repos with `git init` in `$tmp`. They need the git binary, not a repo at the root.
- Each test finds its root from its own path (`$(dirname "$0")/..`, or `__file__` in Python). Most shell tests also accept `ST_ROOT`. These do not: `test_verify.sh`, `test_model_files.sh`, `test_inspect.sh` (it has `ST_INSPECT_AGENT`, `ST_INSPECT_SKILL`, `ST_INSPECT_README`), `test_lock_rules.sh`, `test_session_hooks.sh`, `test_pr_skill.sh` (it has `ST_PR_SKILL`), `test_statusline.sh`, `test_st_worktree.sh`, `test_herdr_workspace.sh`, `test_st_update.sh`, `test_st_worker.sh`.
- No Python test runs with `cwd=ROOT` (a grep for `cwd=ROOT` and `chdir(ROOT` found none).
- Not traced: git calls inside the scripts and hooks that the tests run. These files call git: `hooks/st-approve.py`, `hooks/st-models.py`, `hooks/st-session-start.sh`, `hooks/st-git-guard.py`, `hooks/st-handoff-facts.sh`, `hooks/st-phase.py`, `scripts/common.sh`, `scripts/st-advisor.sh`, `scripts/st-advisor-config.sh`, `scripts/st-codex-agent.sh`, `scripts/st-herdr-workspace.sh`, `scripts/st-lock.sh`, `scripts/st-shortcuts.sh`, `scripts/st-update.sh`, `scripts/st-verify.sh`, `scripts/st-worker.sh`, `scripts/st-worktree.sh`.

### Open questions

- [planner] The token or short line is a judgment at the edges (C3, C5, C6). A different rule for script output lines and command parts changes those two columns, not the long or negative counts.
- [planner] Q4 behavior was seen on git calls in an empty folder, not by running the tests in a plain copy. The brief allowed no test run.
- [planner] The git calls inside the 17 scripts and hooks listed under Q4 were not traced.
- [planner] The census leaves out hook-output checks (U3). `tests/test_on_demand.sh:98-112` and `tests/test_session_hooks.sh` pin text that `hooks/st-session-start.sh` prints. That text also names `agents/st-git.md` (`hooks/st-session-start.sh:29`).

### Commands

- `cat sr-opus-5.md procedures/research.md`, `ls tests/`, `wc -l tests/*`
- `grep -c -E '(skills|agents|procedures|templates)/' tests/*`
- `grep -n` over each test file for in-scope paths, `.md` reads, `readFileSync`, `open(`
- `cat -n tests/<file>` for test_state, test_lock_rules, test_no_frontend_design, test_local_files, test_risk_rules, test_triage_rules, test_test_scope, test_pr_skill, test_advisor_rules, test_plan_rules, test_lane_steps, test_on_demand, test_design_lane, test_worker_rules, test_inspect, test_research, test_update_rules, test_screen_rules, test_model_files, test_update_items
- `sed -n` on test_advisor_config.sh 245-307, test_st_worker.sh 260-272, test_session_hooks.sh 40-60, test_model_hook.py 14-18 and 250-290, test_git_guard.py 558-605, test_phase_hook.py 262-330, test_shortcuts.sh 64-80, test_harness_model.sh 60-75, 115-140, 185-200, 272-290, 470-500, 563-576, test_design_lane.sh 70, test_design_check.sh 104-108, test_verify.sh 120-126, test_worker_rules.sh 168, 173-175
- `grep -n` on `hooks/st-session-start.sh` for in-scope reads
- `python3 -I -c` import of `hooks/st-models.py`: counts AGENTS, MODELS, EFFORTS (17, 4, 5) and compares AGENTS with `agents/*.md` (equal)
- `grep -oE 're\.fullmatch\(r"[^"]+"' scripts/st-advisor.sh`
- `ls agents/` (17 files)
- `grep -L ST_ROOT tests/test_*.sh`
- `grep -n` over tests for `git grep`, `git ls-files`, `git -C "$root"`, `cd "$root"`, `cwd=ROOT`
- `grep -lE '\bgit\b' hooks/* scripts/*`
- `git --version`, `man git-grep`, `man git` (GIT_CEILING_DIRECTORIES)
- `git check-ignore -q --no-index -- x`, `git grep -n foo`, `git status --porcelain` in an empty scratch folder (each exit 128)
- Census scripts, all in the session scratchpad outside the project root: `blocks.py`, `tables.py`, `inline.py`, `census.py` (written with the Write tool). `python3 tables.py` wrote `rows.json`. `python3 inline.py > inline.txt` wrote `inline.txt`. `python3 census.py` wrote `census.json`. One `python3 -` heredoc rewrote the class rule in `census.py`. The final counts and the Q3 scan ran in memory with `python3 -`.
