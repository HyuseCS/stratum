# Implementation Plan: Atlas count check

**Branch**: `stratum-140_140` (feature `031-atlas-count-check`) | **Date**: 2026-12-11 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/031-atlas-count-check/spec.md`

## Summary

C1: add a typed-count check to `c_atlas` in `tests/test_harness_model.sh`. One table of 18 rows (regex with one number group, real-count key, atlas files) and one loop. Real counts come from the repo: `listing()` per harness folder, `len(nodes)`, and open/resolved question counts that the inline node script adds to its JSON. Each phrase must be found in each listed file and each number must equal the real count.

Q-N1: add `r` to Q-N1 in `docs/harness/atlas/data.mjs`, see the new check go red on the question counts, then hand-edit the counts and the Q-N1 lines in `data.mjs`, `SYSTEM.md` and `atlas.html` in the form the system-atlas builder writes. No rebuild.

## Technical Context

**Language/Version**: bash, Python 3 (heredoc inside the test), Node 24.14.1 (inline ES module in the test)

**Primary Dependencies**: none new. Python stdlib `re`, `json`, `os`. Node `node:fs`, `node:url`, `node:vm`.

**Storage**: N/A. Reads three atlas files and lists six harness folders.

**Testing**: `bash tests/test_harness_model.sh atlas`, `python3 specs/031-atlas-count-check/mutate.py`, and the full test command in the last task.

**Target Platform**: Linux and macOS shells where the plugin tests run (PC and laptop).

**Project Type**: Claude Code plugin (docs and test change only).

**Performance Goals**: N/A. The check runs 34 regex scans (18 rows, each over its listed files) of three small files.

**Constraints**: R1 file list (only the three atlas files, `tests/test_harness_model.sh` and the feature dir). No rebuild run. No version bump. No shell file writes: edits with the Edit or Write tool.

**Scale/Scope**: 18 table rows, 34 typed numbers, 1 question closed.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

No `.stratum/constitution.md` exists in this repo (base repo, no constitution by choice). No app ordinances. The spec has no `Program:` line, so no program decisions apply.

Brief rules checked instead:

- R1: every task touches only `docs/harness/atlas/data.mjs`, `docs/harness/atlas/SYSTEM.md`, `docs/harness/atlas/atlas.html`, `tests/test_harness_model.sh` or files in `specs/031-atlas-count-check/`. Pass.
- R2: no change to `.claude-plugin/plugin.json`. Pass.
- R6: no new file under `scripts/`, `hooks/`, `skills/`, `agents/`, `procedures/` or `statusline/`. `mutate.py` is in the feature dir. Pass.
- No rebuild run (FR-007). Pass.

Re-check after Phase 1: pass, no change.

## Security note

No task touches access rules, sign-in, the data model of a product, contracts with outside systems, secrets, personal or minors' data, or an external service. The test reads repo files only. `mutate.py` writes only in its own temp folder. None.

## Design

1. Node script in `atlas()` (`tests/test_harness_model.sh:55`): add `open` and `resolved` to the JSON it writes. Builder rule: a `cond` item with `r` or `to` is resolved.
2. `c_atlas()` (`:492`): replace the `files = ...` line (`:513` to `:514`) with a per-folder dict of listings and `files` as their join. Build `real` ([data-model.md](data-model.md)). Add the `COUNTS` table and one loop with two `fail(...)` forms ([contracts/count-check.md](contracts/count-check.md)). Add `, {K} typed counts match the repo` to the `done(...)` line.
3. `specs/031-atlas-count-check/mutate.py` ([contracts/mutation.md](contracts/mutation.md)): 34 number changes, 1 removed phrase, 1 control, each on a temp copy.
4. Q-N1 ([contracts/q-n1.md](contracts/q-n1.md)): `r` in data.mjs:189, then data.mjs:9 and SYSTEM.md:9 to `Its 9 open questions`, SYSTEM.md:5, :318, :440 to the lines in [contracts/system-md-lines.txt](contracts/system-md-lines.txt), and the `"r"` field in atlas.html:161. Review fix (commit 2f5d216): drop the typed `10 ` from `lists the 10 gaps by ID.` in the chapter story at data.mjs:313 and atlas.html:163.

## Project Structure

### Documentation (this feature)

```text
specs/031-atlas-count-check/
├── spec.md
├── decisions.md
├── advisor.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── count-check.md
│   ├── mutation.md
│   ├── q-n1.md
│   ├── r-text.txt
│   └── system-md-lines.txt
├── mutate.py            # written in the build (T001)
├── checklists/
└── tasks.md
```

### Source Code (repository root)

```text
tests/test_harness_model.sh     # atlas() node script, c_atlas()
docs/harness/atlas/data.mjs     # :9 count, :189 Q-N1, :313 chapter story
docs/harness/atlas/SYSTEM.md    # :5, :9, :318, :440
docs/harness/atlas/atlas.html   # :161 NODES (Q-N1 item), :163 CH (chapter story)
```

**Structure Decision**: no new folders. The check lives in the existing test file. The mutation script lives in the feature dir.

## Complexity Tracking

No violations.

## Validate

Date: 2026-12-11. Verdict: CONDITIONAL

| Check | Verdict | Findings |
|-------|---------|----------|
| 1. Setup and dependencies | PASS | node v24.14.1 (the plan says 24.14.1), Python 3.14.10, GNU bash 5.3.20. Only stdlib and node built-ins. Nothing to install. The builder `~/.claude/skills/system-atlas/assets/build.mjs` exists and was only read. |
| 2. Test coverage per requirement | CONCERN | F1, F2. Runner `tests/test_harness_model.sh atlas` exists and is green at HEAD e6da790. The full test command exits 0 at HEAD e6da790 (381 s), and it adds no untracked file. The mutate.py copy set (contracts/mutation.md:8) gives a green control on a temp copy. All 18 regexes match once per listed file, K = 34, before and after the Q-N1 edits (checked in memory). The 3 contract lines equal the builder `md()` output. The post-edit NODES/STATS compare prints `same`. |
| 3. Breaking changes | PASS | None. The `done(...)` line only gets a suffix. Its one reader, `specs/013-harness-diagram/quickstart.md:173`, matches the prefix `ok   atlas:` only. `tests/test_inspect.sh:267` reads data.mjs gate phrases that do not change. No stored data and no migration. As of this run, branch stratum-153 changes no harness folder. |
| 4. Security and privacy | PASS | None. No secrets, no sign-in, no personal data. mutate.py copies only tracked repo folders, with no `.git`, into a temp folder. |

F1. tasks.md:51 (FR-007, spec.md:61) No task has a check that can fail when lines of the atlas files change outside the planned 7. No check can see a rebuild that writes the same bytes, so FR-007 stays a process rule. -> st-plan: add to the T005 test `test "$(git diff --numstat e6da790 -- docs/harness/atlas | cut -f1,2 | tr '\t\n' ' ,')" = "4 4,1 1,2 2,"` (SYSTEM.md 4 lines, atlas.html 1, data.mjs 2).

F2. contracts/mutation.md:15 and :46 (FR-004, spec.md:58) The caught rule checks the file and both numbers, but not the count name. The removed-phrase rule checks only `no `. A failure line that drops the regex or the key still counts as caught. -> st-plan: add a key column to the mutation table and require `real <key> count is <old>` for a wrong number and `(skills count)` for the removed phrase.
