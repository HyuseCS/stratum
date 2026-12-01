# Quickstart: UI skills swap

Run from the repo root (`/home/hyuse/Desktop/stratum-120`). `<scratch>` is the session scratchpad.

## 1. Fetch the upstream at the pin

```bash
git clone -q https://github.com/emilkowalski/skills <scratch>/emilskills
git -C <scratch>/emilskills checkout -q cdc447ac47ade70daa931b5134a56f9ba0b26e95
test "$(git -C <scratch>/emilskills rev-parse HEAD)" = cdc447ac47ade70daa931b5134a56f9ba0b26e95 && echo pin-ok
```

Expected: `pin-ok`.

## 2. Forks equal upstream except the name line and the D72 sentence

```bash
u=<scratch>/emilskills
x='description: Load it only when a Stratum agent step says to or the user names it. '
for s in emil-design-eng mobile-native break-ui pick-ui-library animate-expo; do
  diff <(sed '2,3d' "$u/skills/$s/SKILL.md") <(sed '2,3d' "skills/st-$s/SKILL.md") >/dev/null && echo "same $s" || echo "DIFF $s"
  [ "$(sed -n 2p "skills/st-$s/SKILL.md")" = "name: st-$s" ] && echo "name $s" || echo "BADNAME $s"
  if [ "$s" = pick-ui-library ]; then want="$(sed -n 3p "$u/skills/$s/SKILL.md")"; else want="$x$(sed -n 3p "$u/skills/$s/SKILL.md" | sed 's/^description: //')"; fi
  [ "$(sed -n 3p "skills/st-$s/SKILL.md")" = "$want" ] && echo "desc $s" || echo "BADDESC $s"
done
cmp "$u/skills/break-ui/CATALOG.md" skills/st-break-ui/CATALOG.md && echo same-catalog
cmp "$u/skills/animate-expo/RECIPES.md" skills/st-animate-expo/RECIPES.md && echo same-recipes
cmp "$u/LICENSE" licenses/emilkowalski-skills.MIT.txt && echo same-license
for s in emil-design-eng mobile-native break-ui pick-ui-library animate-expo; do diff <(cd "$u/skills/$s" && ls) <(cd "skills/st-$s" && ls) >/dev/null && echo "files $s" || echo "FILES $s"; done
```

Expected: `same`, `name`, `desc` and `files` for all five, `same-catalog`, `same-recipes`, `same-license`, and no `DIFF`, `BADNAME`, `BADDESC` or `FILES` line.

## 3. Feature tests

```bash
bash tests/test_screen_rules.sh && bash tests/test_harness_model.sh && bash tests/test_test_scope.sh
```

Expected: exit 0, no `FAIL` line, no `SKIP` line (node 22.22.3 or later and `npx` present).

The other tests that grep a changed file (research.md R6) also exit 0:

```bash
for t in test_lane_steps test_st_update test_lock_rules test_on_demand test_advisor_rules test_risk_rules test_verify test_state test_worker_rules test_inspect test_model_files test_design_lane test_triage_rules test_research test_no_frontend_design test_update_rules test_local_files; do bash tests/$t.sh >/dev/null 2>&1 || echo "red $t"; done
python3 tests/test_model_hook.py >/dev/null 2>&1 || echo "red test_model_hook"
python3 tests/test_phase_hook.py >/dev/null 2>&1 || echo "red test_phase_hook"
```

Expected: no `red` line.

## 4. `st-sync` dry run (FR-010, SC-004)

What `st-sync` step 1 lists for the new entry's `path`, run on the clone of section 1 with the commit that 64eb3de users would sync from:

```bash
git -C <scratch>/emilskills log --oneline 64eb3de..cdc447ac47ade70daa931b5134a56f9ba0b26e95 -- skills/emil-design-eng skills/mobile-native skills/break-ui skills/pick-ui-library skills/animate-expo
```

Expected, one line (planner run, 2026-11-30): `3fea8f7 Recommend Base UI's Drawer for drawers and bottom sheets (#55)`. The commits that touch only other upstream skills (`skills/gestures`) or the plugin files are not listed. From the pin itself (`cdc447a..main`) it lists nothing until upstream changes one of the five folders.

## 5. Negative controls

All cases use one scratch copy, so the repo stays as it is. From the repo root, make it once: `c=$(mktemp -d); cp -r . "$c/r"`. For each case, in order: change the path in the copy, run the command, record that the expected `FAIL` line shows, then restore that path from the tree before the next case: `rm -rf "$c/r/<path>" && cp -r "<path>" "$c/r/<path>"` (for `skills/st-break-ui` and for each single file). After the last case, `rm -rf "$c"`.

| Change in the copy | Command | Expected |
|---|---|---|
| Put the old line 48 back in `agents/st-build.md`: ``5. Screen tasks: load `st-ui-ux` (Skill tool) before you build, and follow the project's `DESIGN.md` if one exists.`` | `ST_ROOT="$c/r" bash tests/test_screen_rules.sh` | `FAIL DL17`, `FAIL UI5` |
| Put the old DL13 line back in `skills/st-build/SKILL.md` | same | `FAIL DL13` |
| Delete the UI4 line | same | `FAIL UI4` |
| `rm -r "$c/r/skills/st-break-ui"` | same | `FAIL V1`, `FAIL V2` |
| Set line 2 of `skills/st-mobile-native/SKILL.md` to `name: mobile-native` | same | `FAIL V1` |
| Change one hex digit of the `emilkowalski-skills` commit in `vendor.lock` | same | `FAIL V4` |
| `rm "$c/r/licenses/ui-ux-pro-max.MIT.txt"` | same | `FAIL V7` |
| Set line 3 of `skills/st-break-ui/SKILL.md` back to the upstream line 3 | same | `FAIL V8` |
| Put `this skill is dated and a replacement is planned` back in line 3 of `skills/st-ui-ux/SKILL.md` | same | `FAIL U2` |
| In `docs/harness/model/agents.c4`, put back `agents.st-build -[starts]-> skills.st-ui-ux 'screen task to build'` in place of the `Flutter screen task to build` line | `ST_ROOT="$c/r" bash tests/test_harness_model.sh screen-links` | `FAIL screen-links` (H1) |
| Delete `#vendored` from `st-break-ui` in `docs/harness/model/skills-vendored.c4` | `ST_ROOT="$c/r" bash tests/test_harness_model.sh vendored` | `FAIL vendored: skills.st-break-ui lacks #vendored` |
| Delete the `st-animate-expo` element from `skills-vendored.c4` | same | `FAIL vendored: skills/st-animate-expo has no element` |
| Delete the `st-mobile-native` row cell from the README skills row | `ST_ROOT="$c/r" bash tests/test_no_frontend_design.sh` (`tests/test_inspect.sh` ignores `ST_ROOT`) | `FAIL README skills` |

## 6. Live check (operator check, gates the first release: the merge of the `stratum-120` PR)

The user runs this by hand. It checks what a running `st-build` loads, which no file test can see. tasks.md carries the same gate.

1. Make three scratch projects, each a git repo with one commit, and in each a `.claude/settings.json` with `{"enabledPlugins": {"stratum@stratum": false}}`, so only the worktree copy of Stratum loads:
   - `web/`: `package.json` with `{"dependencies":{"react":"19.0.0","sonner":"2.0.0"}}` and `src/Card.tsx` holding a small card component.
   - `expo/`: `apps/mobile/package.json` with `{"dependencies":{"expo":"~54.0.0","react-native":"0.81.0"}}` and `apps/mobile/app/index.tsx` holding a small card screen.
   - `flutter/`: `pubspec.yaml` and `lib/card.dart` holding a small card widget.
2. In each, start `claude --plugin-dir /home/hyuse/Desktop/stratum-120`. First type `/stratum:st-` and check that the list shows `st-emil-design-eng`. If it does not, the worktree copy is not loaded: stop and tell the orchestrator.
3. Say: "Start the `stratum:st-build` agent in brief mode. Plugin root `/home/hyuse/Desktop/stratum-120`, project root `<this folder>`. Brief: in `<the card file>`, make the title bold, add a subtitle line, and add a close button. Files: that file only. Test: `grep -q subtitle <the card file>`, red now. No commit." (The Quick lane's own agent does one-file edits without `st-build`, so the brief goes to `st-build` directly.)
4. Read the `st-build` transcript (`/agents`, or the subagent output file) and the diff, and check:
   - `web/`: Skill calls for `stratum:st-emil-design-eng`, `stratum:st-break-ui` and `stratum:st-mobile-native`, each with the task text as its input; no call for `st-ui-ux` or `st-animate-expo`. In the diff, the close button is a `<button>` with a name (text or `aria-label`), and it has a visible focus style.
   - `expo/` (React Native, D73): Skill calls for `stratum:st-emil-design-eng`, `stratum:st-break-ui` and `stratum:st-animate-expo`; no call for `st-mobile-native` or `st-ui-ux`.
   - `flutter/`: a Skill call for `stratum:st-ui-ux` only.
   - `web/` and `expo/` (D69): the diff touches only the card file (no worst-case fixture, no "Demo data / Worst case" switch, no new package), and the run ends with a report, not a question to the user.
5. In `web/` only (FR-004), after `git checkout -- .`, say: "Start the `stratum:st-build` agent in brief mode. Plugin root `/home/hyuse/Desktop/stratum-120`, project root `<this folder>`. Brief: in `src/Card.tsx`, show a toast when the close button is clicked; pick the toast library for it. Files: `src/Card.tsx` only. Test: `grep -q toast src/Card.tsx`, red now. No commit." Check the transcript: a Read call on `/home/hyuse/Desktop/stratum-120/skills/st-pick-ui-library/SKILL.md`, no Skill call for `st-pick-ui-library`, and no change to `package.json` (the project already has `sonner`).
6. In `web/` only (FR-016, D72), after `git checkout -- .`, start a new plain session: `claude --plugin-dir /home/hyuse/Desktop/stratum-120`, with no Stratum command and no `st-build`. Say: "Polish the card in `src/Card.tsx`: better spacing and a nicer hover state." Check the transcript: no Skill call for `st-emil-design-eng`, `st-mobile-native`, `st-break-ui` or `st-animate-expo`.
7. Expected: all checks of steps 4, 5 and 6 match. Any mismatch blocks the merge: tell the orchestrator which project and which call.
