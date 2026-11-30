# Quickstart: advisor settings command

## 1. Prerequisites

- The worktree `/home/hyuse/Desktop/stratum-121` on branch `stratum-121`, with T001 to T006 done.
- bash 5, Python 3, git. No `codex` login is needed for sections 2 and 3. Section 2 also runs `npx` (the `validate` and `rebuild` checks of `tests/test_harness_model.sh`) when node 22.22.3 or later is on PATH, which needs the network unless the npx cache holds `likec4@1.60.0`. Section 3 needs no network.
- Section 4 needs Claude Code and a terminal you type in.

## 2. Automated checks

From `/home/hyuse/Desktop/stratum-121`:

The feature test command, the same as in tasks.md:

```bash
bash tests/test_advisor_config.sh && bash tests/test_model_files.sh && bash tests/test_advisor.sh && bash tests/test_on_demand.sh && bash tests/test_lane_steps.sh && bash tests/test_update_rules.sh && bash tests/test_inspect.sh && python3 tests/test_model_hook.py && python3 tests/test_phase_hook.py && bash tests/test_update_items.sh && bash tests/test_design_lane.sh && bash tests/test_st_update.sh && bash tests/test_risk_rules.sh && bash tests/test_advisor_rules.sh && bash tests/test_research.sh && bash tests/test_triage_rules.sh && bash tests/test_no_frontend_design.sh && bash tests/test_worker_rules.sh && bash tests/test_harness_model.sh
```

Expected: every line `ok`, exit 0. As root, the R-write row prints `skip R-write` instead. `test_advisor_config.sh` covers US1 to US4, the edge cases, the parity rows against `scripts/st-advisor.sh` (SC-002) and its negative control. The rows are in [contracts/advisor-config-cli.md](contracts/advisor-config-cli.md) and [contracts/skill-and-docs.md](contracts/skill-and-docs.md).

## 3. The script by hand

```bash
s=$(mktemp -d) && git -C "$s" init -q && mkdir "$s/.stratum" && cd "$s"
bash /home/hyuse/Desktop/stratum-121/scripts/st-advisor-config.sh
```

Expected: `advisor: mode not set, so the advisor is off. ...`, exit 0, no file made.

```bash
bash /home/hyuse/Desktop/stratum-121/scripts/st-advisor-config.sh effort high; echo "exit $?"
```

Expected: `ask: no advisor.json yet. ...`, `exit 3`, no file made.

```bash
bash /home/hyuse/Desktop/stratum-121/scripts/st-advisor-config.sh mode off effort high; cat .stratum/advisor.json
bash /home/hyuse/Desktop/stratum-121/scripts/st-advisor-config.sh effort High; echo "exit $?"; cat .stratum/advisor.json
```

Expected: the first writes `{"mode": "off", "effort": "high"}` and prints the three O-changed lines. The second prints one `refused: effort "High" ...` line, `exit 1`, and the file is the same.

## 4. Live check of the two questions (operator check)

Gate: this section gates the first release (the merge of the `stratum-121` PR). Run it after sections 2 and 3 pass. tasks.md T007 carries the same gate.

1. In a new terminal: `s=$(mktemp -d) && git -C "$s" init -q && mkdir "$s/.stratum" && cd "$s" && claude --plugin-dir /home/hyuse/Desktop/stratum-121`.
   If Stratum is also installed as a plugin, turn it off in `/plugin` for this test so only the worktree's copy runs.
2. Type `/stratum:st-model advisor effort high`. Expected: Claude asks the advisor mode question of `st-init` step 11 (auto, codex, both, off) before any file exists. Check with `ls .stratum` in another terminal: no `advisor.json` yet.
3. Answer `off`. Expected: `.stratum/advisor.json` is `{"mode": "off", "effort": "high"}`, and the reply has the tab line and `Commit .stratum/advisor.json to share it.` `git -C "$s" rev-list --all --count` prints `0` (no commit).
4. Type `/stratum:st-model advisor gpt-5`. Expected: Claude asks which key `gpt-5` is for, and the file is the same until you answer. Answer `model`. Expected: the file gains `"model": "gpt-5"`.
5. Type `set the advisor effort to High`. Expected: one `refused:` line, and the file is the same.
6. Type `/stratum:st-model st-close opus`, then `/stratum:st-model st-close default`. Expected: the agent form works as before (FR-016).
7. Exit Claude and delete `$s`.

Write the results of steps 2 to 6 in the PR.
