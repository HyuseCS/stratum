# 153 main and PR round

Main and PR round for worker 153, branch stratum-153. PR #156 of issue #140 is merged, and main holds it. Your branch started from 5516a03, before that merge.

Owns: `agents/st-monitor.md` `docs/harness/model/hooks.c4` `docs/harness/model/skills-tools.c4` `docs/harness/README.md` `hooks/st-approve.py` `hooks/st-git-guard.py` `README.md` `scripts/st-worker.sh` `skills/st-autonomous/SKILL.md` `skills/st-build/advisor.md` `skills/st-research/SKILL.md` `skills/st-worker/SKILL.md` `specs/022-worker-monitors/contracts/monitor-agent.md` `specs/032-worker-adopt-push/contracts/interfaces.md` `specs/032-worker-adopt-push/data-model.md` `specs/032-worker-adopt-push/decisions.md` `specs/032-worker-adopt-push/quickstart.md` `specs/032-worker-adopt-push/spec.md` `specs/032-worker-adopt-push/tasks.md` `tests/test_approve_hook.py` `tests/test_git_guard.py` `tests/test_on_demand.sh` `tests/test_research.sh` `tests/test_st_worker.sh` `tests/test_worker_rules.sh`

## First, take main

Run `git merge origin/main` in your worktree, with no other option. Use `origin/main`, not the local `main`: the local `main` can hold task list commits that are not on GitHub yet, and your PR must not carry them. Fix a conflict only in a file of your Owns list or of your spec folder. A conflict in another file: stop, and name the file on the Open line of result.md, as R1 says.

Main now has a new check in `tests/test_harness_model.sh`: it compares each count typed in the atlas with the real count in the repo, and it reads the model files. If that check fails after the merge because of a change of your branch, do not change `tests/test_harness_model.sh` or a file under `docs/harness/atlas/`: stop, and name the failure line on the Open line of result.md.

Main also has version 0.27.9 in `.claude-plugin/plugin.json`. Change no version.

Then run the test command and see exit 0. Commit the merge and each fix with exact paths only.

## Then the PR

Rule R3 of round 1 does not apply in this round.

Run /stratum:st-pr main. At step 1.4, take the Recommended answer. At the gate, Approve. The dialog for the push asks for one key: wait for it, the user gives it. The PR body says `Part of #153`, never `Closes #153`: part P2 of the issue is not built.

In the PR body, name the live check that is still open: after the merge, a worker in autonomous build mode sends its own branch to the remote with the user present, and the guard must not ask (W4). Also list the known limits of your `spec.md` in the PR body, one line each, and name the fix of the comment hole: it also closes a hole of the guard on main.

Then write result.md again, with the PR URL on the Open line.

Test command: f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f

The round ends when the PR is open and result.md has its URL. Rules R1, R2 and R4 to R6 of round 1 still apply. Ask the user nothing but the key for the push. Do not put the words for a push in a Bash command of your own: only /stratum:st-pr runs the push.
