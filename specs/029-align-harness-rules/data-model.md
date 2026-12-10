# Data model: Align harness rules (029)

## `.stratum/state.json` (written by `hooks/st-phase.py`)

New values only. Other keys and values do not change.

| Key | New value | Set when |
|-----|-----------|----------|
| `phase` | `"design"` | `st-design` starts and the start is standalone: a typed `/stratum:st-design` prompt, or a Skill-tool start when the last `Lane:` line of the turn names `design`, or a Skill-tool start that is not inside Build |
| `lane` | `"design"` | same moment as `phase` |

"Inside Build", for a Skill-tool start: `phase` is `"build"`, or `lane` is `"none"`, `skill` is non-empty (a held `st-build` or `st-worker`) and `skill_session` is the current session id. Inside Build, a Skill-tool `st-design` start with no `Lane: design` line in the turn changes no key. A typed `/stratum:st-design` prompt is always standalone and sets `phase` and `lane` to `"design"`. A `Lane: design` line in the turn (the `/stratum:st` router picked Design) also makes the start standalone.

Transitions out of `design`:

| Start | `phase` after | `lane` after | Label on next prompt |
|-------|---------------|--------------|----------------------|
| `st-fast` | `fast` | `fast` | `[Fast lane]` |
| `st-quick` | `quick` | `quick` | `[Quick lane]` |
| `st-full` | `null` | `full` | none |
| `st-define` | `define` | `full` | `[Full lane \| Define]` |
| `st-plan` to `st-close` (needs `feature_directory`) | that phase | `full` | `[Full lane \| <Phase>]`, plus one out-of-order warning |
| `st-build` with a saved `feature_directory` (PHASES branch, review fix c955823) | `build` | `full` | `[Full lane \| Build]`, plus one out-of-order warning |
| `st-build` with no `feature_directory`, or `st-worker` (held skill, no lane) | `null` | `none`, and `skill`, `skill_session` set | `[st-build]` or `[st-worker]` |
| The router's few-file Quick route (`Lane: quick` line, then an Agent call, no Skill call) | `null` | `quick` | none |

Quick lane: the st-quick agent no longer writes `phase`. The hook sets `phase` to `done` from the parent's `Phase: done` line, after `st-verify.sh` and the commit pass. A `Phase: done` line counts only when no lane or phase skill starts after it in the same turn.

## `.stratum/models.json`

- st-init, answer "no": the file is not written. With no file, `hooks/st-models.py` changes no Agent call, so each agent runs on its frontmatter `model:`.
- st-init, answer "yes", and `/stratum:st-model` with no file: no change. Both still start from `templates/models.json`.
- An existing file is never changed by st-init.
