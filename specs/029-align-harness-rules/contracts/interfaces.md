# Contracts: Align harness rules (029)

## C1. Phase hook reply label (`hooks/st-phase.py`, UserPromptSubmit)

Output on a prompt, when a label applies (one JSON line):

```json
{"hookSpecificOutput": {"hookEventName": "UserPromptSubmit", "additionalContext": "Start your reply with [Design lane]."}}
```

| Saved state | Prompt | `additionalContext` starts with |
|-------------|--------|---------------------------------|
| `phase` `plan`, `lane` `full` | `/stratum:st-design a page` | `Start your reply with [Design lane].` |
| `phase` `design`, `lane` `design` | any | `Start your reply with [Design lane].` |
| `phase` `build`, `lane` `full` | `/stratum:st-design a page` (typed by the user) | `Start your reply with [Design lane].` |
| `phase` `build`, `lane` `full` | any (st-design started by Build through the Skill tool, no `Lane: design` line in the turn) | `Start your reply with [Full lane \| Build].` |
| `lane` `none`, `skill` `st-build`, this session | any (st-design started by Build through the Skill tool, no `Lane: design` line in the turn) | `Start your reply with [st-build].` |
| `phase` `build`, `lane` `full` | any (the router says `Lane: design, …` and starts st-design through the Skill tool) | `Start your reply with [Design lane].` |
| `lane` `none`, `skill` `st-build`, this session | `/stratum:st-design a page` (typed by the user) | `Start your reply with [Design lane].` |
| `phase` `design`, `lane` `design`, `feature_directory` saved | `/stratum:st-build x` | `Start your reply with [Full lane \| Build].` (`phase` `build`, `lane` `full`, plus the out-of-order note) |
| `phase` `design`, `lane` `design`, no `feature_directory` | `/stratum:st-build x` | `Start your reply with [st-build].` (`phase` becomes null, `skill` `st-build`) |

A Skill-tool event prints no label (unchanged).

## C2. `stratum:pr` workflow args (`workflows/pr.js`)

New optional key in the `args` object that `skills/st-pr/SKILL.md` passes:

| Key | Type | Meaning |
|-----|------|---------|
| `ci` | boolean | `true` when st-pr step 1 found CI on pull requests (`CI: yes`) |

- `ci` true: no agent starts for `facts:tests`. Its slot holds the fixed string `CI is the check: the PR path runs no tests.`, and `refute:commands` gets that string as its `facts:tests result:`. The run starts one agent fewer.
- `ci` false or missing: the `facts:tests` agent runs the project's full test suite once, with `PYTHONDONTWRITEBYTECODE=1` set.
- The `facts:tests` job keeps its slot (index 0). The two non-blocked results gain `tests`, the `facts:tests` result, so the fallback does not run the suite again when `tests` lists at least one command. The other keys of the result object `{title, bodyPath, warnings, blocked}` do not change.
- `ci` false or missing and a `facts:tests` result with an empty `commands` list: the warning `unverified: facts:tests`, as for a dead agent.
- An agent that throws counts as a dead agent: a dead `draft` or `fix:<lens>` adds its `unverified:` warning, and the run still returns its result.

## C3. st-pr check wait (`skills/st-pr/SKILL.md` step 6.3)

With `CI: no`, st-pr first looks for a check for about 2 minutes (`seq 7`: 6 polls and one last look, D2).

| CI | First look (`CI: no` only) | Checks after the full wait (`seq 45`) | Action |
|----|----------------------------|---------------------------------------|--------|
| no | no check | (no full wait) | `gh pr ready <n>` |
| no | a check | all `pass` | `gh pr ready <n>` |
| yes | (no first look) | all `pass` | `gh pr ready <n>` |
| yes | (no first look) | none | keep the draft |
| any | | any `skipping`, `fail`, `cancel` or `pending` | keep the draft |

Update and reopen keep the PR's draft state, as today.
