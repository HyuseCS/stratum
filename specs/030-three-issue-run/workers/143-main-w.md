# 143 main and waiting parts

Round for worker 143, branch stratum-143 (head df0aea5). PR #157 of issue #153 is merged into main, so the files of the #153 branch are free now. This round takes main and builds the four parts that waited for that merge. It is not the PR round: the orchestrator runs the confirming review first, and the PR round comes after it.

Owns: `README.md` `docs/commands.md` `docs/harness/model/scripts.c4` `docs/harness/README.md` `skills/st-pr/SKILL.md` `tests/test_pr_skill.sh` `tests/test_advisor_config.sh` `tests/test_advisor_rules.sh` `tests/test_no_frontend_design.sh` `tests/test_harness_model.sh` `tests/test_inspect.sh` `tests/test_phase_hook.py` `tests/test_model_hook.py` `tests/test_lane_steps.sh` `tests/test_screen_rules.sh` `tests/test_research.sh` `tests/test_model_files.sh` `tests/test_triage_rules.sh` `tests/test_risk_rules.sh` `tests/test_on_demand.sh` `tests/test_worker_rules.sh` `tests/test_update_rules.sh` `specs/033-audit-decisions/spec.md` `specs/033-audit-decisions/plan.md` `specs/033-audit-decisions/tasks.md` `specs/033-audit-decisions/decisions.md`

## First, take main

Run `git merge origin/main` in your worktree, with no other option. Use `origin/main`, not the local `main`: the local `main` holds task list commits that are not on GitHub, and your PR must not carry them. Fix a conflict only in a file of your Owns list or of your spec folder. A conflict in another file: stop, and name the file on the Open line of result.md, as R1 says. Run the test command and see exit 0. Commit the merge.

The plugin that your pane loads now has the guard of #153. It asks on a git command with a shell comment line, or with a quote inside a `"$(...)"` part. Write each git command in a plain form.

## Then build these four parts

Each part is a decision of the user in `specs/030-three-issue-run/decisions.md` on main. Each design is decided. Do not grill it again.

1. W5, D159 (#143 item 1): the README front door. Change the README only, and add the one new doc `docs/commands.md`.
   - Put install, the first task and the next step together at the top of `README.md`. Today install, the by-hand update and the requirements table (`## Install`, `### Requirements`) come before the first example (`## Use`).
   - Move the full command tables (`### Skills` and `### Agents`) to `docs/commands.md`, and put one link to it in the README where the tables were.
   - Remove each description that the README repeats. Remove or hide no command: each skill and each agent of the tables is still named, in `docs/commands.md`.
   - 16 test files read `README.md` (each is in your Owns list). For each pin whose text moves to `docs/commands.md`, change only the file the pin reads, and keep the pinned text. Remove no pin. Add one check that each skill folder under `skills/` and each agent file under `agents/` is named in `docs/commands.md`.
2. W6, D167 (#143 item 8): one line in the README requirements: Stratum is tested on Linux only.
3. W8, D164 (#143 item 5): the label at `docs/harness/model/scripts.c4:121` says "risk level of the main checkout". Since your round 1, the advisor script reads the risk of its own checkout. Change the label to match. Then make `docs/harness/README.md` again with `npx -y likec4@1.60.0 export markdown docs/harness` (that package is in the npx cache of this machine; `tests/test_harness_model.sh:39` runs the same command). If the command asks for a key, do not wait: leave both files as they are and name them on the Open line.
4. W9: `skills/st-pr/SKILL.md` step 6.1 says to push, then fetch and compare the hashes. A model joins these in one Bash command with `&&`. The no-key push of #153 passes only when the push is the whole Bash command, so a joined command still asks. Fix: step 6.1 says to run `git push -u origin <branch>` as a Bash command of its own, with nothing before or after it, and the fetch and the compare in the next command. Pin it in `tests/test_pr_skill.sh`.

## How to work

Do not start a lane again. For each part: a failing check first where a check is possible, then the change. Commit with the st-git agent, with exact paths only. Add a short line for this round to the tasks.md of your spec folder, and make the spec and plan say what was built. Then run the test command, and write result.md again.

Test command: f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f

The round ends when this command exits 0 and the work is committed. Rules R1 to R6 of round 1 still apply. Ask the user nothing and wait for no one. Do not push.
