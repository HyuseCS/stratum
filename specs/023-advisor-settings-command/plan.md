# Implementation Plan: advisor settings command

**Branch**: `stratum-121` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/023-advisor-settings-command/spec.md`, grill decisions D50 to D58 in [decisions.md](decisions.md), GitHub issue #121

## Summary

`/stratum:st-model` gets the target `advisor`. A new section of `skills/st-model/SKILL.md` turns the user's words into key words (`mode`, `model`, `effort`, `default`), passes an unclear value through as it is, asks the question the script returns on exit 3 (which key a bare value is for, or the advisor mode when no file exists), and runs a new script, `scripts/st-advisor-config.sh`. The script finds `.stratum/advisor.json` by the rule of `scripts/st-advisor.sh`, checks the values and the existing file with the same rules, keeps the keys it does not change, writes the file safely, and prints the reply. It never commits. `scripts/st-advisor.sh` does not change. A parity test runs `st-advisor.sh` itself on each good and bad value, so the two copies of the rule cannot drift apart unseen. `skills/st-init/SKILL.md` step 11 and `README.md` name the command, and the harness model and atlas name the new script.

## Technical Context

**Language/Version**: Bash 5.3.20 with a `python3 -I` heredoc (Python 3.14.10), as `scripts/st-advisor.sh:140-156`. Markdown skill and doc files. LikeC4 1.60.0 model files.

**Primary Dependencies**: git 2.56.1 (`rev-parse --path-format=absolute --git-common-dir`). Python standard library only (`json`, `re`, `os`, `tempfile`). No new dependency.

**Storage**: One existing file, `.stratum/advisor.json` (committed). See [data-model.md](data-model.md).

**Testing**: A new bash test, `tests/test_advisor_config.sh`, with the groups `script`, `parity`, `skill`, `init` and `readme` (no argument runs all, as `tests/test_harness_model.sh:10`). Existing phrase and behavior tests that read the edited files (research.md R9). Live run in [quickstart.md](quickstart.md) section 4.

**Target Platform**: Linux and macOS, where the plugin runs.

**Project Type**: Claude Code plugin (skills, scripts, hooks).

**Performance Goals**: N/A. One small file.

**Constraints**: The script writes only a file that `scripts/st-advisor.sh:142-150` accepts (SC-002). Exit 1 and exit 3 leave the file byte for byte the same (SC-003). No commit (FR-011). No file outside the project (FR-013).

**Scale/Scope**: One new script (about 80 lines), one new test file, one skill section, two doc edits, one harness model and atlas edit.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- `.stratum/constitution.md` does not exist in this repo, and no `apps/*/ORDINANCE.md` exists. No constitution gate applies.
- Rules from the brief and the spec that act as gates here: test first (each FR has a failing row before its build, tasks.md), no commit by the command (FR-011), files changed only with Write or Edit by the build.
- Re-check after Phase 1: PASS. The design adds one script and changes no rule of `scripts/st-advisor.sh`.

## Project Structure

### Documentation (this feature)

```text
specs/023-advisor-settings-command/
├── spec.md
├── decisions.md
├── checklists/
├── plan.md              # this file
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── advisor-config-cli.md
│   └── skill-and-docs.md
└── tasks.md
```

### Source Code (repository root)

```text
scripts/st-advisor-config.sh          # new: find, check, merge and write advisor.json, print the reply
skills/st-model/SKILL.md              # new section: Target `advisor`
skills/st-init/SKILL.md               # step 11: name the command in place of "edit the file"
README.md                             # st-model row, Advisor bullet, Tests block
docs/harness/model/scripts.c4         # new element and its two links
docs/harness/model/skills-tools.c4    # st-model summary and its runs link
docs/harness/README.md                # export of the model, made again
docs/harness/atlas/data.mjs           # the new id in the advisor structure (X)
docs/harness/atlas/atlas.html         # built again from data.mjs
docs/harness/atlas/SYSTEM.md          # built again from data.mjs
tests/test_advisor_config.sh          # new test
```

**Structure Decision**: The plugin's existing layout. The script goes in `scripts/` next to `st-advisor.sh`, whose rule it copies.

## Design

### D-1. The script (FR-002 to FR-012, SC-002, SC-003)

[contracts/advisor-config-cli.md](contracts/advisor-config-cli.md) is the whole interface: the file rule, the order of the checks, the word table, the value rules and every output line with its exit code. The accept/refuse expression is copied word for word from `scripts/st-advisor.sh:142-150` and run on the existing file and on the new object before the write (research.md R2). The write is a temp file in the same folder and `os.replace` (research.md R7). Exit 3 means "needs an answer"; nothing is written (research.md R6).

### D-2. The skill (FR-001, FR-004, FR-009, FR-013, FR-016)

A route line before step 1 of `skills/st-model/SKILL.md` and a section `## Target \`advisor\`` at the end of the file ([contracts/skill-and-docs.md](contracts/skill-and-docs.md) K2, K3). The route line sends `advisor` away from step 1 ("Unknown agent"), and steps 1 to 6 stay as they are, so the agent forms keep working as today. The script decides when a question is needed (exit 3); the skill only turns explicit wording into key words, passes an unclear value through as it is, and asks the question the script returns. The frontmatter `description:` names the advisor, so plain words reach the skill (K1).

### D-3. Docs (FR-014, FR-015)

`skills/st-init/SKILL.md` step 11 and `README.md` as in contracts/skill-and-docs.md D1 to D4. `DESIGN.md` (D5) and `skills/st-status/SKILL.md` (D6) do not change. The step 11 sentences that `tests/test_on_demand.sh` and `tests/test_lane_steps.sh` pin stay word for word.

### D-4. Harness model

`tests/test_harness_model.sh` needs an element for every `scripts/*.sh` file (research.md R8). Add `scripts.st-advisor-config-sh` with `path 'scripts/st-advisor-config.sh'` and a summary of at most 200 characters and 2 sentences, the links `scripts.st-advisor-config-sh -[reads]-> stratum.advisor-json` and `-[writes]-> stratum.advisor-json`, the link `skills.st-model -[runs]-> scripts.st-advisor-config-sh`, and a new `st-model` summary that names `.stratum/advisor.json`, with no backticks in any label or summary. Then `npx -y likec4@1.60.0 export markdown docs/harness`. In `docs/harness/atlas/data.mjs`, add `<code>scripts.st-advisor-config-sh</code>` to the LikeC4 ids of structure `X` (`:156`) and one sentence on the script to its `how`, then build `atlas.html` and `SYSTEM.md` with the build line of `README.md:217`. research.md R8 has the probe that shows each of these is needed.

### D-5. Tests

`tests/test_advisor_config.sh` builds a temp git repo with a linked worktree, sets `GIT_CONFIG_GLOBAL=/dev/null`, `HOME` and `XDG_CONFIG_HOME` to empty temp folders, and runs the script from `${ST_ROOT:-<repo>}/scripts/`. Each refusal row compares sha256 before and after. The `parity` group runs `scripts/st-advisor.sh decisions` with `{"risk": "none"}`, which never reaches `codex` (research.md R3), and has an automated negative control: one known disagreeing pair of verdicts, passed through the same compare function, must be reported as a mismatch. The `skill`, `init` and `readme` groups grep the lines of contracts/skill-and-docs.md.

## Security notes

- **External service (OpenAI through Codex).** The `mode` key decides whether code goes to OpenAI. A file with no `mode` means `auto`, which can send code. So the command never writes a first file with no `mode`: it asks the `st-init` step 11 question first (FR-009, D55, exit 3 A-mode). It never removes `mode` (`advisor default` and `mode default`, FR-003, D56). No file and a change that only removes keys writes nothing. Tasks T001 (rows) and T002 (build) carry this.
- **Values that reach a command line.** `model` and `effort` reach the `codex` argv as `-m <model>` and `-c model_reasoning_effort="<effort>"` (`scripts/st-advisor.sh:177-178`). The model rule (first character not `-`) blocks an option in the `-m` slot, and the effort rule (`[a-z]` only) blocks a quote in the TOML value. The script holds the same rules before it writes, and `st-advisor.sh` keeps its own check as the second guard. Tasks T001 and T002.
- **Data model and contracts.** `.stratum/advisor.json` is a committed, shared file. The command writes it but does not commit (FR-011): the user commits it. It holds no secret. A refused value is printed with `json.dumps`, so a control character cannot reach the terminal raw. Tasks T001, T002, T003.
- **Claude Code settings.** The script opens only the advisor file. It does not touch the Claude Code `/advisor` model or any file under `HOME` (FR-013); a test row checks an empty temp `HOME` stays empty. Task T001.
- No sign-in, no access rules, no personal or minors' data, no secret.

## Shortcuts

- The accept/refuse rule lives in two files, `scripts/st-advisor.sh` and `scripts/st-advisor-config.sh`. The parity group of the test guards it. The script carries a `ponytail:` line that says so and when to move the rule into one shared file (the next time the rule changes). `skills/st-advisor/SKILL.md:23` already holds the same rule as prose; it does not change.

## Complexity Tracking

No constitution violation to justify.
