# Data Model: advisor settings command

No new file or field. The command reads and writes one existing file.

## Advisor settings file (`.stratum/advisor.json`)

A JSON object. Committed (`skills/st-init/SKILL.md` step 11).

| Key | Type | Rule (same as `scripts/st-advisor.sh:146-149`) | Missing means |
|-----|------|-----------------------------------------------|---------------|
| `mode` | string | one of `auto`, `codex`, `both`, `off` | `auto` |
| `model` | string | whole value matches `[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}` | Codex's own default model |
| `effort` | string | whole value matches `[a-z]{1,16}` | Codex's own default effort |

The file "fails the rules" (FR-006, D58) when any of these hold. The script gives the first one as its reason:

1. It cannot be read, or it is not valid JSON (`json.loads` of the bytes raises `ValueError` or `RecursionError`, or the read raises `OSError`).
2. It is not a JSON object.
3. It has a key other than `mode`, `model`, `effort`.
4. A value is not a string.
5. A value breaks its rule in the table.

Where the file is: see research.md R4 and [contracts/advisor-config-cli.md](contracts/advisor-config-cli.md) "File".

## Change (the words after `advisor`)

| Words | Change to the object |
|-------|----------------------|
| none | none (show) |
| `default` | remove `model` and `effort`, keep `mode` (D56) |
| `mode <m>` | set `mode` |
| `model <name>` | set `model` |
| `effort <level>` | set `effort` |
| `model default`, `effort default` | remove that key |

Pairs can be combined, each key at most once. `mode default` is refused: the command never removes `mode` (FR-003).

State rules:

- Keys the change does not name keep their value and their place (FR-007).
- A new key goes at the end, in the order `mode`, `model`, `effort`.
- No file and a change that sets no `mode`: no write until the user answers the mode question (FR-009, D55).
- No file and a change that only removes keys: nothing to write.
- New object equal to the old one: no write, the bytes stay.
- The new object passes the rules before it is written (SC-002).
