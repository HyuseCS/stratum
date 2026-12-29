# Third-Party Notices

Stratum is MIT licensed (see `LICENSE`). It contains modified copies of the works below. Each
keeps its original license. Full license texts are in `licenses/`. Pinned upstream commits are in
`vendor.lock`.

| Work | Copyright | License | Stratum location | License text |
|------|-----------|---------|------------------|--------------|
| GitHub Spec Kit | Copyright GitHub, Inc. | MIT | `templates/`, `procedures/`, `scripts/`, phase skills | `licenses/spec-kit.MIT.txt` |
| vibecode-pro-max-kit | Copyright (c) 2026 vibecode | MIT | `agents/st-*.md` | `licenses/vibecode-pro-max-kit.MIT.txt` |
| ponytail | Copyright (c) 2026 DietrichGebert | MIT | `skills/st-ponytail*`, `hooks/ponytail/` | `licenses/ponytail.MIT.txt` |
| mattpocock/skills (grilling, grill-me) | Copyright (c) 2026 Matt Pocock | MIT | `skills/st-grill` | `licenses/mattpocock-skills.MIT.txt` |
| ui-ux-pro-max | Copyright (c) 2024 Next Level Builder | MIT | `skills/st-ui-ux` | `licenses/ui-ux-pro-max.MIT.txt` |
| impeccable | Copyright 2025 Paul Bakaus | Apache-2.0 | `skills/st-impeccable` | `licenses/impeccable.Apache-2.0.txt`, `licenses/impeccable.NOTICE.md` |
| graphify skill | Copyright 2026 Safi Shamsi and the Graphify contributors | Apache-2.0 (earlier parts MIT) | `skills/st-graphify` (`graphify/skill.md` -> `skills/st-graphify/SKILL.md` and `skills/st-graphify/references/build.md` (Steps 0 to 9); `graphify/skills/claude/references/*.md` -> `skills/st-graphify/references/`) | `licenses/graphify.Apache-2.0.txt`, `licenses/graphify.NOTICE.txt`, `licenses/graphify.MIT.txt` |
| Token Weather | anthropics/claude-code-playground authors | Apache-2.0 | `hooks/token-weather.mjs`, `statusline/st-statusline.sh` (third line) | `licenses/claude-code-playground.Apache-2.0.txt` |
| claude-powerline theme colors | Copyright (c) 2025 Owloops | MIT | `statusline/themes.json` | `licenses/claude-powerline.MIT.txt` |
| hallmark | Copyright (c) 2026 Hallmark contributors | MIT | `skills/st-hallmark` | `licenses/hallmark.MIT.txt` |
| emilkowalski/skills (emil-design-eng, mobile-native, break-ui, pick-ui-library, animate-expo) | Copyright (c) 2026 Emil Kowalski | MIT | `skills/st-emil-design-eng`, `skills/st-mobile-native`, `skills/st-break-ui`, `skills/st-pick-ui-library`, `skills/st-animate-expo` | `licenses/emilkowalski-skills.MIT.txt` |
| system-atlas skill (NousResearch/hermes-agent `optional-skills/creative/system-atlas`) | Copyright (c) 2026 Harshyt Goel | MIT | `docs/harness/atlas/atlas.html` (built from the skill's `template.html`) | `licenses/system-atlas.MIT.txt` |

## Changes made by Stratum (Apache-2.0 section 4(b))

- **impeccable, ui-ux-pro-max, graphify skill:** renamed to `st-*` skill names and
  given Stratum's navigation and reporting rules. The design guidance itself is unchanged.
- **ui-ux-pro-max:** the upstream catalog manifests (`data/*.json`), `validate_data.py` and
  `scripts/tests/` are not shipped. The skill description marks it as deprecated and has no catalog counts.
  `SKILL.md` leaves out the HTML preview and token export steps.
- **impeccable:** the `designer --wait` step of `reference/live.md` and the `FOUNDATIONS_CONNECT` closing
  line of `reference/new-work.md` are not shipped. `SKILL.md` says what to do when an `impeccable-*` agent
  does not exist. One sentence differs in each of `reference/live-setup.md` (`cspChecked`),
  `reference/new-work.md` (portrait comp) and `reference/degraded/finish-reviewer.md` (raster-only gap).
  `scripts/live-browser.js` clears its init flag after an exit and takes no clicks while its bar is hidden.
- **graphify skill:** Steps 0 to 9 moved from SKILL.md to `references/build.md`. The "Graphify Cloud"
  section is not shipped. The coverage check of Step B3.5 counts a PDF or an image as one unit (1 for
  read in full, 0 for not), and `references/update.md` sets the scan root before an update: the given
  path, else the current folder. It stops when the last scan was outside that folder and no path is given.
  `references/add-watch.md` updates with no path after an `add`.
- **hallmark:** renamed to `st-hallmark` and given `disable-model-invocation: true`.
  `scripts/install.mjs`, `install-hook.mjs` and `lint-hook.mjs` are not shipped.
- **emilkowalski/skills:** upstream `skills/<name>` is `skills/st-<name>` here. The `name:` line of each `SKILL.md` changes to `st-<name>`, and the `description:` of every fork except `st-pick-ui-library` starts with "Load it only when a Stratum agent step says to or the user names it." The rest of the text is unchanged.
- **Token Weather:** the mod no longer draws. It writes the auto-compact threshold and mean growth
  to `.stratum/weather.json`, and the statusline draws the forecast as its third line, in the
  statusline theme, with a fill bar instead of the turn chart and an estimate of turns left.
- **Spec Kit:** paths changed from `.specify/` to `.stratum/` and the plugin folder; commands merged
  into Stratum's phase skills.
- **vibecode-pro-max-kit agents:** rewritten to read Spec Kit-style `specs/` files instead of the
  `process/` tree; renamed to `st-*`.
- **ponytail:** renamed to `st-ponytail*` (`/st-ponytail...` triggers, hooks under `hooks/ponytail/`); the
  shortcut comment marker stays `ponytail:` (upstream uses `shortcut:` since #1068); the gain card
  (`ponytail-gain`), `ponytail-task-to-pr` and the upstream band/board mod are not shipped; the codebase
  map lists tracked files only (no directory walk when `git ls-files` is empty or fails) and reads at
  most 64 KiB of each file; the statusline hook ships and uses only `ponytail-statusline.sh` (the
  upstream `.ps1` script and its Windows branch are dropped); a default mode that cannot be saved is
  always reported.
