# Quickstart: Align harness rules (029)

Run every command from the repo root (`/home/hyuse/Desktop/stratum-139` on the worker's machine). No operator gate: every check is a command.

## Prerequisites

- `bash`, `python3`, `node` (22.22.3 or later for the LikeC4 checks), `npx`.
- `~/.claude/skills/system-atlas` only to rebuild the atlas (T023), not to read it.

## US1. Plans follow one test rule

```bash
bash tests/test_plan_rules.sh
bash tests/test_inspect.sh
grep -rniF "tests are optional" skills agents procedures templates   # expect no output
```

Expected: both tests print no `FAIL` line and exit 0. Every `✅ CORRECT:` line in `procedures/tasks.md` has `Test:`. README, `docs/harness/atlas/data.mjs` and `skills/st-status/SKILL.md` name four gates.

## US2. Setup "no" keeps the documented models

```bash
bash tests/test_model_files.sh
python3 tests/test_model_hook.py
sed -n '/^4\. /,/^5\. /p' skills/st-init/SKILL.md   # read: "No: write no `.stratum/models.json`"
```

Expected: both tests exit 0. The README agent table row of each agent matches its `model:` line.

## US3. Quick lane state matches the work

```bash
python3 tests/test_phase_hook.py PhaseHookTest.test_agents_write_done
grep -n "phase" agents/st-quick.md   # expect no "set `phase` to `done`"
```

Expected: the test exits 0. In `skills/st-quick/SKILL.md`, the `Phase: done` step comes after the st-verify.sh step and the commit step, and says not to say it when either fails.

## US4. Both PR paths use one test rule

```bash
bash tests/test_pr_skill.sh
node tests/test_pr_workflow.mjs
bash tests/test_test_scope.sh
bash tests/test_inspect.sh
```

Expected: all exit 0. `skills/st-pr/SKILL.md` step 1 says `CI: yes` or `CI: no`. Step 2 runs no tests with CI and the full suite once without. With `CI: no`, step 6.3 first looks for an app check for about 2 minutes (`seq 6`): none means `gh pr ready`, and a check gets the full CI wait. The README test-scope line says "CI is the check".

## US5. Standalone Design has its own label

```bash
python3 tests/test_phase_hook.py
bash tests/test_design_lane.sh
```

Manual check of the hook (uses a temp folder only):

```bash
d=$(mktemp -d); mkdir -p "$d/.stratum" "$d/.git"
python3 -c 'import json,sys; json.dump({"feature_directory":"specs/001-x","phase":"plan","lane":"full"}, open(sys.argv[1],"w"))' "$d/.stratum/state.json"
python3 -c 'import json,sys; print(json.dumps({"hook_event_name":"UserPromptSubmit","prompt":"/stratum:st-design a page","session_id":"s1","cwd":sys.argv[1]}))' "$d" | python3 hooks/st-phase.py
cat "$d/.stratum/state.json"; rm -rf "$d"
```

Expected: the hook prints `Start your reply with [Design lane].`, and the state has `"phase": "design"` and `"lane": "design"`. At base it printed `[Full lane | Plan]`.

## Harness docs (D1)

```bash
grep -rniF "tests are optional" docs/harness skills agents procedures templates   # expect no output
grep -rnE "Q-R1|Q-S1" docs/harness/atlas                                         # expect no output
grep -nF "11 open questions" docs/harness/atlas/SYSTEM.md                         # expect one line
grep -rnF "agents.st-quick -> stratum.state-json" docs/harness/views              # expect no output
```

Expected: as the comments say. Open `docs/harness/atlas/atlas.html`, pick the Quick lane flow: the `phase done` hop goes from `/st-quick` to the state files, after the commit.

## All stories

```bash
bash tests/test_pin_unique.sh
bash tests/test_harness_model.sh
```

Expected: both exit 0. Every new pin has 5 words or fewer, is on one line and has one owner. The harness model validates, `docs/harness/README.md` is what `export markdown` makes, and the atlas renders its 11 questions. `test_harness_model.sh` runs `npx -y likec4@1.60.0`, so it needs the npm cache or the network.
