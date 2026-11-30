# Research: advisor settings command

No `research/` folder and no st-research file exist for this feature. Every item below was checked against the code on branch `stratum-121` (bash 5.3.20, Python 3.14.10, git 2.56.1).

## R1. A small script does the file work, the skill does the talking

- Decision: add `scripts/st-advisor-config.sh` (bash with a `python3 -I` heredoc, the form of `scripts/st-advisor.sh:140-156`). It parses the key words, checks the values, finds the file, checks the file, merges and writes. The `advisor` section of `skills/st-model/SKILL.md` turns plain words into key words, asks the two questions (FR-004, FR-009), runs the script, and shows its output.
- Rationale: FR-005, FR-006, FR-007 and SC-002, SC-003 are byte and rule claims. A script makes them testable by behavior (`tests/test_advisor_config.sh`), and the model cannot write a file the rules refuse. A skill can ask a question; a script cannot. So each does the part only it can do.
- Alternatives considered: instructions only, as `st-model` steps 1 to 6 are today (the checks and the merge left to the model, the test only greps text: SC-002 and SC-003 cannot be shown). A check-only script (the merge and the write still left to the model).

## R2. `scripts/st-advisor.sh` does not change; a parity test keeps the two copies of the rule equal

- Decision: the new script copies the accept/refuse tests of `scripts/st-advisor.sh:142-150` in the same order, as the function `ok` (`scripts/st-advisor-config.sh:16-20`). It also runs `ok` on the new object before it writes. The rule now lives in two files. `tests/test_advisor_config.sh` holds them equal by running `scripts/st-advisor.sh` itself on every good and bad value and file (R3), and a negative control shows that check can fail.
- Rationale: the plan keeps `st-advisor.sh` unchanged, and it has 665 lines of tests (`tests/test_advisor.sh`) and four more test files. A refactor to share one function would touch the lane points for no user gain.
- Alternatives considered: a `config` subcommand in `st-advisor.sh` or a shared checker file that both call (one rule, but a change to the `usage` line at `scripts/st-advisor.sh:5`, the case list at `:68`, and the run path of every lane point).

## R3. The parity probe needs no Codex and no network

- Decision: the parity rows run `bash scripts/st-advisor.sh decisions <dir> <file>` in a temp git repo whose `.stratum/state.json` is `{"risk": "none"}`. Checked live on this machine:
  - `mode off`, any good model and effort: exit 0, `no advisor: mode off` (`:160`).
  - `mode auto` with risk none: exit 0, `advisors: none (decisions, risk none)` (`:166`, `:171`).
  - `mode codex`: exit 0, `advisors: /advisor (mode codex)`, and `mode both`: exit 0, `advisors: /advisor (mode both)` (`:173`), before the `command -v codex` check at `:179`.
  - A bad file (`"effort": "High"`, `"model": "-x"`, an unknown key, `"mode": "Auto"`): exit 1, `BLOCKED: bad advisor.json` (`:211`), before the `timeout` check at `:212`.
- Rationale: the probe calls the real rule, not a copy, and never reaches `codex`. So it runs on a machine with or without Codex, and it sends nothing to OpenAI.
- Alternatives considered: the `plan` point (works for `mode off` only: with another mode it goes on to `codex`).

## R4. Which file: the same rule as the advisor script

- Decision: `main` is `dirname "$(git rev-parse --path-format=absolute --git-common-dir)"`, or `.` when git fails (`scripts/st-advisor.sh:130`). The file is `.stratum/advisor.json` relative to the folder the script runs in when `[ -e ]` is true, else `<main>/.stratum/advisor.json` (`:136-137`). The script reads and writes that one path. With no file in either place, it writes `<main>/.stratum/advisor.json` (FR-008, and README.md:265 "writes it to the main checkout"). The skill runs the script from the root of the current checkout, as a lane runs `st-advisor.sh`.
- Rationale: D53. The file the command writes is then always the file the next point reads.
- Note: `advisor.json` is committed, so a worktree made from a commit that has it holds its own copy. The fallback to the main checkout's file applies when the worktree's branch has no file.

## R5. A word with no key word, and an unknown key word

- Decision: the script reads the words left to right in key position.
  - `mode`, `model` or `effort`: the next word is its value.
  - `default` as the only word: remove `model` and `effort`. `default` with other words: a form refusal.
  - Any other word: exit 3 with `ask: which key is "<w>" for: model, effort or mode? Nothing changed.` and the forms line, nothing written. This covers a value with no key word (`gpt-5`, `high`, `codex high`) and a mistyped or unknown key word (`modle gpt-5`, `temperature 1`) the same way.
  The skill turns only explicit wording into key words and passes an unclear value through as it is. So the script's exit 3 is the one path to a question, for command syntax and plain words alike.
- Rationale: FR-004 says a value with no key word must not fail and must get a question. The edge case says an unknown key word changes nothing and shows the forms. One answer meets both: it changes nothing, shows the forms and asks. No rule on the shape of a word can tell `codex high` (two bare values) from `modle gpt-5` (a typo and a value), and D52 rejected a guess from a list of Codex values (O6).
- Alternatives considered: a shape rule (a lowercase word followed by another bare word is an unknown key, exit 1). Rejected: it refuses `advisor codex high`, which FR-004 says must not fail.

## R6. Exit codes and order of the checks

- Decision: exit 0 shown, changed or nothing to change; exit 1 refused; exit 3 needs an answer. Order: the words (forms, then a word with no key), the values (every bad value gets its own line), the file (D58), then the change. A bad value is refused before the mode question, so the user is not asked a question for a command that cannot run.
- Rationale: exit 2 is what bash and the `usage()` of the other scripts give; exit 3 cannot be read as a crash. The skill reads both the code and the `ask:` start of the line.

## R7. The write keeps the file safe

- Decision: when the new object equals the old one, write nothing (the bytes stay, `Nothing changed.`). Else write `json.dumps(obj) + "\n"` to a temp file in the same folder and `os.replace` it on the target. Keys the command does not change keep their place and value. A new key goes at the end in the order `mode`, `model`, `effort`, so `{"mode": "codex"}` with `model gpt-5 effort high` gives `{"mode": "codex", "model": "gpt-5", "effort": "high"}` (US1-1). An `OSError` gives one refusal line, exit 1.
- Rationale: a crash mid-write cannot leave half a file that blocks a lane. `json.dumps` with its default separators gives the form `st-init` step 11 writes.
- Note: `os.replace` replaces a symlink at the target with a regular file. No Stratum script makes `advisor.json` a symlink (`scripts/st-worktree.sh:17-18` links only `.claude/settings.local.json`).

## R8. The harness model must name the new script

- Decision: add the element `scripts.st-advisor-config-sh` to `docs/harness/model/scripts.c4`, its read and write links to `stratum.advisor-json`, the link `skills.st-model -[runs]-> scripts.st-advisor-config-sh`, a new `st-model` summary in `docs/harness/model/skills-tools.c4`, export `docs/harness/README.md` again with `npx -y likec4@1.60.0 export markdown docs/harness`, name `scripts.st-advisor-config-sh` in the LikeC4 ids of the advisor structure (code `X`, `docs/harness/atlas/data.mjs:156`), and build `atlas.html` and `SYSTEM.md` again with the build line of `README.md:217`.
- Rationale: probed on a copy of the repo with a stub script (`ST_ROOT=<copy> bash tests/test_harness_model.sh <check>`): the stub alone gives `FAIL coverage-scripts: scripts/st-advisor-config.sh has no element` and `FAIL atlas: scripts.st-advisor-config-sh is in 0 structures, expected 1`. With the element, the two links and the atlas id, every check but `rebuild` passes, `validate` included; `rebuild` fails with `page is not rebuilt` until the export runs (it adds the node and the link). Labels and summaries in `.c4` files must hold no backticks (`views-common`). Node is v24.14.1 here (the gate needs 22.22.3 or later), and `~/.claude/skills/system-atlas/assets/` holds `build.mjs` and `template.html`. The export needs the network for `npx`.

## R9. Which tests read the files this feature edits

- Decision, from `grep -l` over `tests/`:
  - `skills/st-model/SKILL.md`: `tests/test_model_files.sh`, `tests/test_inspect.sh`, `tests/test_model_hook.py` (`test_st_model_skill_matches_hook`: every agent, model and effort of `hooks/st-models.py` in backticks).
  - `skills/st-init/SKILL.md`: `tests/test_on_demand.sh` (rows `#18 FR-015 init` and `#18 FR-014 init` pin step 11 phrases), `tests/test_lane_steps.sh` (row 20), `tests/test_update_rules.sh`, `tests/test_update_items.sh`, `tests/test_model_files.sh`, `tests/test_design_lane.sh`, `tests/test_inspect.sh`.
  - `README.md`: `tests/test_inspect.sh` ("README tests" needs every `tests/test_*` file named; "README paths" needs every named `scripts/...` path to exist), `tests/test_on_demand.sh`, `tests/test_lane_steps.sh`, `tests/test_risk_rules.sh`, `tests/test_advisor_rules.sh`, `tests/test_update_rules.sh`, `tests/test_research.sh`, `tests/test_triage_rules.sh`, `tests/test_no_frontend_design.sh`, `tests/test_worker_rules.sh`, `tests/test_harness_model.sh` (`readme`), `python3 tests/test_model_hook.py`, `python3 tests/test_phase_hook.py`.
  - `DESIGN.md`: `tests/test_inspect.sh`, `tests/test_on_demand.sh`, `tests/test_worker_rules.sh`, `tests/test_triage_rules.sh`, `tests/test_local_files.sh`, `python3 tests/test_model_hook.py`.
  - `skills/st-status/SKILL.md` has no `advisor` word today, so the FR-015 row can fail if one is added.
- Rationale: the brief's command (`test_model_files`, `test_advisor`, `test_on_demand`, `test_lane_steps`, `test_update_rules`) misses `test_inspect`, `test_model_hook.py`, `test_update_items` and `test_design_lane`, which also read these files.

## R10. The Claude Code `/advisor` model is out of reach

- Decision: the script opens one file, the advisor file. The test runs it with `HOME` and `XDG_CONFIG_HOME` set to empty temp folders. After every script row it checks that the `HOME` folder stays empty (`tests/test_advisor_config.sh:22`, `:216`), and one row checks that the project tree changes only in `.stratum/advisor.json` (`:109`) (FR-013). No row checks `XDG_CONFIG_HOME`.
