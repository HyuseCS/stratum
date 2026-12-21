# 004 statusline-keep-keys

What: `fix statusline` sets only `type` and `command` inside `statusLine` and keeps every other
key and value of that object (for example `padding`, `refreshInterval`). When `statusLine` is
missing or is not an object, it writes `{"type": "command", "command": ...}` as today. The
forced `ask` path follows the same rule.
FRs: FR-012 (keep every other key), FR-013 (change only Stratum's own keys)
Impact area: core runtime

## Files
- `scripts/st-update.sh:473-474` - read the old value first. Use it only when it is a dict, else
  `{}`. Then set `type` and `command` on top of it:
  `old = data.get("statusLine")` and
  `data["statusLine"] = {**(old if isinstance(old, dict) else {}), "type": "command", "command": slcmd(t)}`.
  The type check is necessary because a string, list or `null` `statusLine` reaches this line
  through `ask` with `--force`, and `{**"x"}` raises `TypeError`. Existing keys keep their order.
  Do not add a comment.
- `specs/012-st-update/contracts/st-update.md:109` - change "Set `statusLine` ... to
  `{"type": ..., "command": ...}`" to "Set `type` to `command` and `command` to `bash
  <installPath>/statusline/st-statusline.sh` inside `statusLine`, and keep its other keys. A
  missing `statusLine` or one that is not an object becomes `{"type": "command", "command": ...}`".
- `specs/012-st-update/contracts/st-update.md:192` - row U16: add "with `--force`: other
  `statusLine` keys kept. A `statusLine` that is not an object becomes `{type, command}`".
- `specs/012-st-update/contracts/st-update.md:188` - row U12: add "`statusLine` keeps its other
  keys".

## Tests (written first, must fail before the build)
All in `tests/test_st_update.sh`. Command: `bash tests/test_st_update.sh`.
The `$u3/.claude/settings.local.json` fixture is read only at lines 382, 383, 384, 390, 393, 396,
397 and 401, so the extra keys break no later check.
- T1. Line 348 fixture: add `"padding": 2, "refreshInterval": 7` to the 0.1.22 `statusLine`. New
  check after line 383, "U12 statusLine keeps its other keys":
  `pyq ... '{k: v for k, v in d["statusLine"].items() if k != "command"} == {"type": "command", "padding": 2, "refreshInterval": 7}'`
  = `true`. Line 383 still checks `command`. Red at base edda795: `padding` and `refreshInterval` are gone.
- T2. Line 389 fixture: add the same `"padding": 2, "refreshInterval": 7` to the
  `/opt/mine/statusline.sh` `statusLine`, and set its `type` to `"static"`. New check after line
  396, "U16 --force keeps the other statusLine keys and sets type": the same expression = `true`,
  so a merge that keeps the old `type` fails (R1). Line 396 still checks `command`. Red at base edda795.
- T3. After T2, "U16 --force on a statusLine that is not an object writes type and command":
  write `{"statusLine": "x"}`, run `fix "$u3" statusline statusLine --force`, check `exits 0`
  and `pyq ... 'd["statusLine"] == {"type": "command", "command": "bash '"$cache7"'/statusline/st-statusline.sh"}'`
  = `true` (or compare `sorted(d["statusLine"])` and `command` in the line 396 style). Green
  at base edda795, must stay green. With U11 and U17 (a missing `statusLine`), it catches a missing
  `isinstance` check. The build made it two checks: line 400 (exit 0) and line 401 (the comparison).

## Risks
- R1. A user `type` other than `command` is set to `command`. This is necessary because the
  Stratum statusline is a command.
- R2. Scope is the `statusline` branch only. The `plugins-off`, `figcraft` and `allow` fixes
  already change only their own entries (U12) and stay as they are.
