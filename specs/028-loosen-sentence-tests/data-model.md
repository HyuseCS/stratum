# Data Model: Loosen sentence tests

## Pin

One text (or computed property) that a test checks against one target file (census U1).

| Field | Meaning |
|---|---|
| test file | `tests/<name>` that holds the check |
| target | path relative to the plugin root. In scope: it starts with `skills/`, `agents/`, `procedures/` or `templates/` |
| text | the fixed string the check looks for |
| class | token, short prose (5 words or fewer), long prose (more than 5), negative, outcome (census C1 to C4) |
| kind | `pin`, `long` (a named exception of more than 5 words) or `item` (a rule 8 item check, read on its list line only) |

Rules (from FR-001 to FR-007 and `plan.md` "Rules for each pin"):

- Negative and outcome pins keep their text.
- A prose pin of a wired file matches exactly one line of its target: `grep -cF -- "<text>" "<target>"` prints `1`.
- A prose pin has 5 words or fewer (split on spaces), unless its kind is `long`.
- No prose pin (same target, same text) is in two test files. Token pins may be.
- A token by rule 5 only (backtick spans, 5 words or fewer) and an `item` row are on at least one line of their target.
- A prose `item` row has 5 words or fewer, unless its whole text is one backtick span (`FAIL <f> <t> item over 5 words: <x>`).

## Pin log row

Written only when `ST_PIN_LOG` is set. One line per `has` or `log` call:

```text
<test file name>\t<target relative to root>\t<text>\t<kind>
```

The two helpers, one line each, placed in each wired file after the lines that set `root` and `fail` and before the first check (in `tests/test_pr_skill.sh`, which has no `check()`, after the `skill=` line). `tests/test_lane_steps.sh` has `log` only:

```bash
log() { [ -z "${ST_PIN_LOG:-}" ] || printf '%s\t%s\t%s\t%s\n' "${0##*/}" "${1#"$root"/}" "$2" "${3:-pin}" >>"$ST_PIN_LOG"; }
has() { log "$1" "$2" "${3:-pin}"; grep -qF -- "$2" "$1"; }
```

- `$1` is the absolute target path, `$2` the text, `$3` the kind (`long` for an exception, `item` for a rule 8 item check, else left out).
- A rule 8 item check calls `log "$root/<file>" "<item>" item`, then `grep -F -- "<lead>" "$root/<file>" | grep -qF -- "<item>"`. Its lead goes through `has` or `log` as a normal pin. An `items()` helper wraps this in `tests/test_advisor_rules.sh:8`, `tests/test_design_lane.sh:20`, `tests/test_risk_rules.sh:8`, `tests/test_update_rules.sh:9` and `tests/test_worker_rules.sh:8`. The first four log the lead with `has`. The one in `tests/test_worker_rules.sh` logs the lead with `log`, then checks each item in the text from the lead to the end of its sentence. `tests/test_lane_steps.sh` (FR-027 row 32) and `tests/test_test_scope.sh` (the S2 token rows) write the loop inline.
- A table loop calls `has "$root/$file" "$phrase"` in place of `grep -qF -- "$phrase" "$root/$file"`. A `phrases()` or `rows()` helper calls `has "$f" "$phrase" || ok=0`. The `rows()` of `tests/test_lane_steps.sh` is the exception: it calls `log`, then `sed | grep -qF`.
- A scoped pin (section, step or line range, read through `awk`, `sed` or a variable) calls `log "$root/<file>" "<text>"` and keeps its own scoped grep.
- The checker skips every row whose logged target does not start with `skills/`, `agents/`, `procedures/` or `templates/`. That covers out-of-scope targets (`README.md`, `DESIGN.md`, `THIRD_PARTY_NOTICES.md`, `specs/`, `hooks/`, `scripts/`) and targets outside the plugin root (`$tmp/hook.out`, an `ST_INSPECT_*` override), which log an absolute path.

## Token rule

Coded in `tests/test_pin_unique.sh` (census C3 and C4). A logged text is a token when one of these holds:

1. It has no space.
2. It starts with `name: `, `tools: `, `model: ` or `disable-model-invocation: `.
3. It starts with a command (`git `, `gh `, `bash `, `xargs `, `sha256sum `, `python3 `, `node `, `command `, `HERDR_ENV=`, `d=`, `p=`, `<plugin root>/scripts/`, or `st-<name>.sh `), and it has no `. ` or `: ` followed by a capital letter. When it starts with `` ` `` or `` run ` ``, the command is the whole backtick span: the text ends at the closing backtick, with an optional `.`.
4. It starts with `--`, or it is a capitalised name and `tool` (`Edit tool`, `Monitor tool`).
5. It is only backtick spans, joined by `, `, ` or `, ` and `, `, or ` or `, and ` (an optional end `.`), and has 5 words or fewer.

Anything else is prose: short at 5 words or fewer, long above.

Tokens skip the uniqueness and word checks. A token by rule 5 only (no other rule makes it a token) is still line-counted: on 0 lines of its target, the checker fails. Each build report lists every pin that moved from prose to token, with its old and new text.

Tried on the 742 positive in-scope table rows at base (scratch run, 2026-12-07): 54 token, 122 short, 566 long. Every token of more than 5 words is a command (`bash <plugin root>/scripts/st-worker.sh ...`, `gh issue view ...`, `git -C ...`). Census override rows (F-OV) that are not a command, a `--` flag or a `<Name> tool` now count as short prose: `live-server stop`, `ignores add-rule <id> --all-values --local`, `workspace: <workspace name>`, `tab: worker-<id>`, `subagent_type: "fork"`, ``Note `git status --porcelain` ``, and the two span lists of `tests/test_update_rules.sh:55` and `:67` that end with a comma. They stay as they are when they are on one line (FR-005), so no token pin is lost (FR-002).

## tests/test_pin_unique.sh

Output lines follow the other tests: `ok   <name>` or `FAIL <name>`, exit 1 on any `FAIL`.

| Mode | Runs | Checks |
|---|---|---|
| `bash tests/test_pin_unique.sh <file>...` | the named files (each must be in the list) | per file: the file exits 0 (else `FAIL <file> exits <rc>` and its output); at least one in-scope row; each prose row on one line; each prose row 5 words or fewer unless `long`; each rule-5-only token and each `item` row on at least one line; duplicate prose rows across the named files; the controls |
| `bash tests/test_pin_unique.sh` | all 19 listed files | the same, plus `agents/st-test.md` holds `shortest key words` on exactly one line (FR-008), plus a census line `ok   census: <n> pins, <t> token, <p> prose, <l> long, <i> item` and one line per `long` row. `<n>` counts the logged rows (positive pins and item rows), so it is not the 1296 pins of the base census |

The list (19): `test_advisor_config.sh`, `test_advisor_rules.sh`, `test_design_lane.sh`, `test_inspect.sh`, `test_lane_steps.sh`, `test_lock_rules.sh`, `test_model_files.sh`, `test_on_demand.sh`, `test_plan_rules.sh`, `test_pr_skill.sh`, `test_research.sh`, `test_risk_rules.sh`, `test_screen_rules.sh`, `test_shortcuts.sh`, `test_state.sh`, `test_test_scope.sh`, `test_triage_rules.sh`, `test_update_rules.sh`, `test_worker_rules.sh`.

Each run starts a file as `ST_PIN_LOG=<tmp log> bash "$root/tests/<file>" </dev/null >"$tmp/<file>.out" 2>&1`. In the file-argument mode, a non-zero exit of a named file gives `FAIL <file> exits <rc>`, prints that file's output, and makes `tests/test_pin_unique.sh` exit 1. So `bash tests/test_pin_unique.sh tests/<file>` is the one Test command of a wired file. In the no-argument mode the exit code is not used: each file reports its own result in the suite.

Controls (both modes), run on a synthetic root and log in `$tmp`:

- a prose row whose text is on two lines: the checker fails
- a 6-word prose row of kind `pin`: the checker fails
- one prose row logged by two test file names: the checker fails
- a rule-5-only token row on 0 lines: the checker fails
- a 3-word prose row on one line: the checker passes
