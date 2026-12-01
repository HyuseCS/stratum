# Research: UI skills swap

## Sources

- [research/upstream-ui-skills.md](research/upstream-ui-skills.md) (st-research, Round 1): license, file list, frontmatter, accessibility rules, Flutter, commits after 64eb3de, Expo dependence.
- A planner clone of `https://github.com/emilkowalski/skills` at `cdc447ac47ade70daa931b5134a56f9ba0b26e95`, in the session scratchpad (read 2026-11-30).
- The repo at `d71bd2a`: the files named below.

## Decisions

### R1. Fork names, lock key and license file

- Decision: `skills/st-emil-design-eng`, `skills/st-mobile-native`, `skills/st-break-ui`, `skills/st-pick-ui-library`, `skills/st-animate-expo`. Lock key `emilkowalski-skills`, license `licenses/emilkowalski-skills.MIT.txt`.
- Rationale: every vendored skill is `st-` plus its upstream name (`st-hallmark`, `st-impeccable`, `st-grill`). License files are `<source>.<license>.txt` and the lock key of a repo with many skills is `<owner>-skills` (`mattpocock-skills`, `vendor.lock:5`).
- Alternatives considered: shorter names such as `st-design-eng` (break the name match that `st-sync` and a reader rely on).

### R2. Files to vendor

- Decision: seven files. `skills/emil-design-eng/SKILL.md`, `skills/mobile-native/SKILL.md`, `skills/break-ui/SKILL.md`, `skills/break-ui/CATALOG.md`, `skills/pick-ui-library/SKILL.md`, `skills/animate-expo/SKILL.md`, `skills/animate-expo/RECIPES.md`, plus `LICENSE` as `licenses/emilkowalski-skills.MIT.txt`.
- Rationale: `ls` of the five folders at the pin lists only these files, as research/upstream-ui-skills.md Q2 found at 64eb3de. None is a script (CHK014). The license facts are in research/upstream-ui-skills.md Q1.
- Alternatives considered: none.

### R3. What Stratum changes in the forks

CHANGED by D72: the four model-invocable forks also get one sentence at the start of `description:` (contracts/phrases.md V8). The decision below holds for everything else.

- Decision: only the `name:` line (line 2 of each `SKILL.md`), to `name: st-<upstream name>`. `st-pick-ui-library` keeps `disable-model-invocation: true`. The descriptions and the cross-references to upstream names (`animate`, `review-animations`, `prototype`, `emil-design-eng`) stay as upstream wrote them.
- Rationale: spec Assumptions. A text change in the body makes every `st-sync` port harder. A cross-reference to a skill that is not installed only names it; nothing loads it.
- Alternatives considered: rewrite the cross-references to `st-*` names (a change on every sync, and three of the targets are not vendored).

### R4. How the forks behave when `st-build` loads them

Facts from the clone at the pin:
- All five `SKILL.md` files have `## Initial Response`: "When this skill is first invoked without a specific question, respond only with: ... Do not provide any other information until the user asks a question." (`emil-design-eng:8-14`, `mobile-native:8-14`, `break-ui:8-14`, `pick-ui-library:9-15`, `animate-expo:8-14`).
- `break-ui` is a workflow, not a rule list. It builds a worst-case fixture next to the demo data (`:62`), wires a dev-only "Demo data / Worst case" toggle (`:72-81`), reports, and stops: "Fix only when asked" (`:35`, `:131-133`).
- `pick-ui-library:23`: "install/wire it up if that's part of the request".
- `animate-expo:84`, `RECIPES.md:10`: install with `npx expo install`.
- `emil-design-eng:38` has a required review format; `mobile-native:302` an output section.

Conflicts with `agents/st-build.md`: it never adds a feature the plan does not ask for (`:75`), stops on a new dependency or a file the plan does not name (`:57-63`), and has no user to wait for.

- Decision: load each skill with the task text as the Skill tool input, so the Initial Response does not fire. The Skill tool takes an input: `hooks/st-phase.py:155` reads `tool_input.args` of a Skill call. D69: `st-build` uses the skills as build rules for the task's files. It adds no switch, fixture or package the task does not name, does not wait for the user, fixes each break in the task's files and lists the rest as findings (contracts/phrases.md UI3).
- Rationale: the input settles the greeting under every option. The toggle is product code the plan does not name.
- Alternatives considered: edit the forks to drop the Initial Response and the toggle (a body change on every sync, against R3).

### R5. `st-sync` needs no text change

- Decision: no edit to `skills/st-sync/SKILL.md`.
- Rationale: step 1 loops over every `vendor.lock` entry and lists commits that touch `path` (`skills/st-sync/SKILL.md:11-13`); graphify already uses a `path` list (`vendor.lock:9`). Step 3 maps upstream files to forks from `THIRD_PARTY_NOTICES.md` and keeps `st-*` renames (`:16-19`). The new entry has `"path"` set to the five upstream folders, so commits to the other 15 upstream skills are not listed, and the notices change line names the mapping `skills/<name>` to `skills/st-<name>`. Step 7 runs the tests that grep each ported path; `tests/test_screen_rules.sh` names the fork paths, so it runs after a port.
- Alternatives considered: add a sentence about this source to `st-sync` (repeats what the lock entry and notices already say).

### R6. Tests that grep the changed files

All 22 test files named below are green at `d71bd2a` (planner run, 2026-11-30). No test greps `specs/010-workflow-overhaul/spec.md` or `specs/013-harness-diagram/data-model.md`: `tests/test_advisor_waive.sh:152` and `tests/test_codex_agent.sh:132` use the fixture names `specs/010-hash` and `specs/010-demo`.

| Changed file | Tests that grep it |
|---|---|
| `agents/st-build.md` | `test_lane_steps`, `test_test_scope`, `test_st_update`, `test_screen_rules`, `test_lock_rules`, `test_on_demand` |
| `skills/st-build/SKILL.md` | `test_lane_steps`, `test_advisor_rules`, `test_lock_rules`, `test_screen_rules`, `test_risk_rules`, `test_verify`, `test_on_demand`, `test_state`, `test_worker_rules` |
| `skills/st-status/SKILL.md` | `test_inspect`, `test_model_files`, `test_design_lane`, `test_triage_rules`, `test_on_demand` |
| `README.md` | `test_advisor_rules`, `test_lane_steps`, `test_risk_rules`, `test_inspect`, `test_harness_model`, `test_model_hook.py`, `test_research`, `test_no_frontend_design`, `test_triage_rules`, `test_phase_hook.py`, `test_on_demand`, `test_worker_rules`, `test_update_rules` |
| `DESIGN.md` | `test_inspect`, `test_local_files`, `test_design_lane`, `test_model_hook.py`, `test_screen_rules`, `test_triage_rules`, `test_on_demand`, `test_worker_rules` |
| `vendor.lock` | `test_design_lane`, `test_no_frontend_design` |
| `THIRD_PARTY_NOTICES.md` | `test_design_lane` |
| new `skills/st-*/SKILL.md` folders | `test_inspect` and `test_no_frontend_design` ("README skills": each folder must be in the first cell of a README skills row), `test_harness_model` (`coverage-skills`, `atlas`, `rebuild`), `test_test_scope`, `test_triage_rules`, `test_lane_steps`, `test_on_demand` (scan `skills/*/SKILL.md`) |

No test uses a shared fixed path or port, so no task needs `[lock]`.

### R7. `tests/test_test_scope.sh:13` exclusion

- Fact: `grep -rniE 'full (test )?suite'` on the five upstream folders at the pin finds nothing.
- Decision: no new exclusion is needed for the text at the pin. D71: no change to the file; it stays in the test command as a guard.
- Alternatives considered: add the five forks to the exclusion now, for a future upstream line.

### R8. A red test for the `VENDORED` list

- Fact: `c_vendored` (`tests/test_harness_model.sh:278-286`) loops over elements only. A name in `VENDORED` with no element passes.
- Decision: add one loop that fails for each `VENDORED` path with no element. Then the `VENDORED` edit is red until the model has the five elements. Also update `specs/013-harness-diagram/data-model.md:170`, as the comment at `tests/test_harness_model.sh:127` asks.
- Alternatives considered: rely on `coverage-skills` (it goes red only once the folders exist, not from the list).

### R9. Step 5 as separate lines

- Fact: `grep -qF "$pattern"` with a newline in `$pattern` matches a file when any one of its lines matches.
- Decision: step 5 is one numbered line plus four sub-lines, each pinned on its own (contracts/phrases.md).
- Alternatives considered: one long line (hard to read in the agent file).

### R10. Upstream also ships as a plugin

- Fact: at the pin, `.claude-plugin/plugin.json` names the plugin `emil` and `.claude-plugin/marketplace.json` the marketplace `emilkowalski` (commit cdc447a "Package skills as a Claude Code plugin"). Its skills would load as `emil:<name>` next to the `stratum:st-*` forks.
- Decision (D70): `st-status` step 5 also names the plugin `emil@emilkowalski` as a possible duplicate (contracts/phrases.md S2).
