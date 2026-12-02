# 001 ci-workflow

What: Add a GitHub Actions workflow that runs on every pull request (any base) and on pushes to
main. It runs every test in `tests/`, validates the plugin manifest, and lints every tracked `.sh`
file with shellcheck at severity warning. It fixes the 11 shellcheck findings that are real, so
the lint is green on day one.
FRs: None. No FR covers CI. Nearest: FR-005 ("every test suite") and `skills/st-pr/SKILL.md:89`,
which skips the CI wait when no PR workflow exists. The st-pr skill is not changed.
Impact area: core runtime (project tooling)

## Files

Workflow (draft from the parallel agent is the starting point, untracked today):

- `.github/workflows/ci.yml` - keep the draft (`contents: read`, one ubuntu-latest job with
  `timeout-minutes: 30` (st-review: a hang must not hold a runner for the 6 h default), the test
  loop, plugin validate). Changes:
  1. Triggers: `pull_request:` with no branch filter (PRs into any branch run CI). `push` stays
     `branches: [main]`.
     ```yaml
     on:
       pull_request:
       push:
         branches: [main]
     ```
     The st-pr rule at `skills/st-pr/SKILL.md:89` ("a PR workflow exists") then holds for every
     base, so the skill needs no change.
  2. Pin the CLI: `npm install -g @anthropic-ai/claude-code@2.1.332` (the version proven in T5.
     `npm view` confirms it is published).
  3. Add `if: ${{ !cancelled() }}` to `Validate plugin` so it reports even when a test fails.
  4. Add a last step `Lint shell` with `if: ${{ !cancelled() }}`:
     ```yaml
     - name: Lint shell
       if: ${{ !cancelled() }}
       run: |
         pip install shellcheck-py==0.11.0.1
         shellcheck --version
         git ls-files -z '*.sh' | xargs -0 shellcheck -S warning
     ```
     The pip pin gives CI the same shellcheck (0.11.0) as the local count. The runner's own
     shellcheck is shadowed because setup-python puts its bin dir first in PATH.

shellcheck config, by rule (470 findings at warning+ on 60 tracked `.sh` files today).
shellcheck uses only the nearest `.shellcheckrc` from the file's folder upward. It does not merge
them (measured: a `tests/.shellcheckrc` hides the root rc for `tests/`). So the tests rc repeats
the root rules.

- `.shellcheckrc` (new, repo root), one line: `disable=SC1007,SC1010`
- `tests/.shellcheckrc` (new), one line: `disable=SC1007,SC1010,SC2034`
  - SC2034 (243, 242 in `tests/`): the tests use variables only inside the single-quoted
    `check '<expr>'` strings that `check` evals. shellcheck cannot see that. Off for `tests/` only.
  - SC1010 (157, 153 in `tests/test_st_worker.sh`): `done` is a herdr agent state passed as an
    argument (`--until done`, `echo done`). A real missing separator before the `done` keyword is
    a bash syntax error, and the test run catches it.
  - SC1007 (39, 25 in `scripts/`): all 39 source lines were read. Each one is an empty assignment
    (`label= machine=`, `WS= TAB= PANE=`) or an empty env prefix (`CLAUDE_CONFIG_DIR= COLUMNS=80`,
    `HWS= run ...`). This is house style. No line is an `x= value` slip.
- `scripts/common.sh:3` - add `# shellcheck disable=SC2034` as a new line above the `PLUGIN_ROOT=`
  line. `PLUGIN_ROOT` is used by the scripts that source this file. Because this is the first
  command in the file, shellcheck applies the directive to all of `common.sh` (47 lines), not one
  line. This was measured on a scratch copy: an unused variable later in the file was also hidden.
  A trailing directive on the same line is an error (SC1126). SC2034 stays on for every other
  file outside `tests/`.
- File-level `# shellcheck disable=SC2088` as the new line 2 (after the shebang, before
  `set -u`) in 3 files. The 20 SC2088 hits are literal `'~/proj x'` arguments on purpose: the tests
  check that the scripts expand the tilde themselves. A file directive keeps SC2088 on for
  `scripts/`, where a quoted tilde is a real bug. The directive form was checked on a scratch file:
  exit 0 with it, SC2088 without it.
  - `tests/test_herdr_workspace.sh` (10 hits)
  - `tests/test_st_worker.sh` (9 hits)
  - `tests/test_screen_rules.sh` (1 hit)
- Severity in CI: `-S warning` on the command line (`.shellcheckrc` has no severity key). It
  includes warnings and errors. Info and style are out: SC2016 alone is 1655 info hits from the
  same `check '...'` strings.

Code fixes, 11 edits in 6 files, behavior-preserving on the success path. Line numbers are from
before the build. In `tests/test_st_worker.sh` the line-2 directive and the :203 split move later
lines, so edit each file bottom-up.

- `scripts/st-herdr-workspace.sh:47` - `WS= rep=()` becomes `WS= rep=() t=` (SC2154 at :89. `t`
  is set via `printf -v` in `get()` at :67, so shellcheck cannot see it.)
- `specs/003-session-mods/spikes/check.sh:30` - `"$letter[1-3]"` becomes `"${letter}[1-3]"`
  (SC1087, error level. The expansion is the same.)
- `tests/test_advisor_config.sh:161,166,172,216,222` - each bare `cd <dir>;` becomes
  `cd <dir> || exit 1;` (SC2164, 5 edits)
- `tests/test_lock.sh:19` - `cd "$repo"` becomes `cd "$repo" || exit 1` (SC2164)
- `tests/test_inspect.sh:89` - `count=$(ls "$root/agents" | grep -c '\.md$')` becomes
  `agents=("$root"/agents/*.md); count=${#agents[@]}` (SC2010. Same names as `ls`: no dotfiles.)
- `tests/test_st_worker.sh:203` - split
  `export STUB_T="$tmp" STUB_REAL_GIT="$(command -v git)"` into
  `STUB_REAL_GIT=$(command -v git)` and `export STUB_T="$tmp" STUB_REAL_GIT` (SC2155)
- `tests/test_st_worker.sh:1446` - drop the trailing `"$@"` from `apv()` (SC2120). Every caller
  passes stdin only, with no arguments (grep).

Total: 1 workflow file, 2 new rc files, 4 directive lines, 11 code edits in 6 files. No split
needed.

Before the build, `shellcheck -S warning -e SC1007,SC1010,SC2034,SC2088` on all tracked `.sh`
lists exactly these 11 findings. The replacement lines are not linted yet. T1 after the build is
the proof.

## Tests (written first, must fail before the build)

No new file in `tests/`. The CI loop runs every `tests/*.sh|py|mjs`, so a helper there would run in
CI and would need PyYAML, shellcheck or actionlint, which the runner does not have. The checks are
commands. Tools come from a scratch venv: `python3 -m venv <scratch>/venv &&
<scratch>/venv/bin/pip install shellcheck-py==0.11.0.1 actionlint-py==1.7.12.25 pyyaml`, then
`export PATH=<scratch>/venv/bin:$PATH`. The yaml checks (T1-neg, T2, T3-trig) use the venv's
`python3`, so `yaml` does not depend on this machine's system Python.

Scratch checkout (T1-neg and T4). Never `cp -a` the worktree: it is a linked worktree, so its
`.git` is a pointer file, and a copy would stage into the real worktree's index. Instead:
`git clone -q /home/hyuse/Desktop/stratum-ci <scratch>/clone`, then copy the uncommitted edits in
without `.git`: `rsync -a --exclude=.git /home/hyuse/Desktop/stratum-ci/ <scratch>/clone/`. The
clone is independent: its own `.git` folder and its own index. After the commit, the clone alone
is enough.

- T1 lint, all tracked `.sh` - zero warning+ findings -
  `git ls-files -z '*.sh' | xargs -0 shellcheck -S warning`. Before the build: 470 findings,
  non-zero exit (measured). After: exit 0, no output.
- T1-neg lint goes red through the workflow's own step - in the scratch clone, add
  `scripts/zz-neg.sh` with `#!/usr/bin/env bash` and `cd /x`, then `git add scripts/zz-neg.sh` in
  the clone only. Take the `Lint shell` text from `ci.yml`:
  `LINT=$(python3 -c 'import yaml,sys; print(next(s["run"] for s in yaml.safe_load(open(sys.argv[1]))["jobs"]["test"]["steps"] if s.get("name")=="Lint shell"))' .github/workflows/ci.yml)`,
  then `bash --noprofile --norc -eo pipefail -c "$LINT"`. It must exit non-zero, with exit 123
  (xargs gives 123 when shellcheck fails, as measured). It must print SC2164 for
  `scripts/zz-neg.sh` and no finding for any other file.
  - Then add a line `x=1` (never used) to that file and run again. It must also print SC2034 for
    it. That proves SC2034 is still on outside `tests/`.
  - Then, in the real tree, `git ls-files -z '*.sh' | xargs -0 shellcheck -S warning --norc` must
    go red with SC1010, SC1007 and SC2034. That proves the rc files are read.
- T2 loop, one failing test fails the job and the rest still run - take the `Run tests` text from
  `ci.yml` itself:
  `LOOP=$(python3 -c 'import yaml,sys; print(next(s["run"] for s in yaml.safe_load(open(sys.argv[1]))["jobs"]["test"]["steps"] if s.get("name")=="Run tests"))' .github/workflows/ci.yml)`.
  Run it in a scratch dir whose `tests/` has `test_a_fail.sh` (`exit 1`), `test_b.sh`, `test_c.py`
  and `test_d.mjs` (each prints one line):
  `bash --noprofile --norc -eo pipefail -c "$LOOP"` must exit 1, print
  `FAILED: tests/test_a_fail.sh`, and show the b, c and d output. Without `test_a_fail.sh` it
  must exit 0. Measured on the draft: exit 1 and exit 0. Use a fresh scratch dir, not the parallel
  agent's `ci-run`.
- T3 workflow YAML is valid without a push - `actionlint .github/workflows/ci.yml` (shellcheck on
  PATH, so it also lints the `run:` blocks) must exit 0. Negative:
  `sed 's/runs-on/run-on/' .github/workflows/ci.yml | actionlint -` must exit 1. Measured on the
  draft: 0 and 1. actionlint also accepts the bare `pull_request:` form (measured). Action tags
  `actions/checkout@v7`, `setup-node@v7` and `setup-python@v7` exist (`git ls-remote --tags`).
- T3-trig triggers - push on main only, pull_request with no branch filter:
  `python3 -c 'import sys,yaml; d=yaml.safe_load(open(sys.argv[1])); on=d.get("on", d.get(True)); assert on["push"]["branches"]==["main"], "push"; assert "pull_request" in on, "pull_request missing"; pr=on["pull_request"] or {}; assert "branches" not in pr and "branches-ignore" not in pr, "pull_request filter"; print("trigger ok")' .github/workflows/ci.yml`
  must print `trigger ok` and exit 0. (PyYAML reads the key `on` as `True`, so the check reads
  both.) Negative: the same command on a copy without the `push` stanza
  (`<(sed '/^  push:/,/branches: \[main\]/d' .github/workflows/ci.yml)`) must exit 1. Measured on
  a scratch file with the planned triggers: exit 0. Without `push`: exit 1. Before the build, the
  current draft (`pull_request: branches: [main]`) fails with "pull_request filter", exit 1.
- T4 the edited files still pass - the full suite in a second, fresh scratch clone made the same way (not the T1-neg clone, whose tracked `scripts/zz-neg.sh` would fail `tests/test_harness_model.sh`), in a clean env
  (empty HOME, `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1`, no codex/herdr/claude on
  PATH), run with the T2 loop. Coverage: `scripts/st-herdr-workspace.sh` by
  `tests/test_herdr_workspace.sh` and `tests/test_on_demand.sh`. `scripts/common.sh` by every
  test that sources it. The 6 edited test files run themselves. Before the build: all pass, rc 0,
  366 s (the parallel agent's clean run). After: the same.
- T5 manifest - `claude plugin validate .claude-plugin/plugin.json` must exit 0. Measured with
  CLI 2.1.332, `env -i PATH=/usr/bin:/bin HOME=<empty dir>`: "Validation passed", exit 0, no login
  needed. Its 2 directory warnings (no icon, a localhost URL in README) do not fail it.
- T6 the PR's own run - the first PR run must show 3 green steps: tests, validate, lint. Record
  the job time, and check that the `shellcheck --version` line says 0.11.0. This is the only proof
  on the real Ubuntu image.
- A1 st-pr on the PR for this change (acceptance) - the workflow runs on it from the PR's own
  branch. st-pr must create it with `--draft`, run step 3 (the CI wait), and run `gh pr ready`
  only when every check is `pass` or `skipping`.

## Risks

- R1 With a PR workflow present, `/stratum:st-pr` step 6 opens every PR as a draft and waits up to
  15 min (45 x 20 s) for checks (`skills/st-pr/SKILL.md:89-99`). Job time on the runner is unknown
  until T6 (366 s of tests on this machine). If the job goes over 15 min, st-pr keeps the PR as a
  draft.
- R2 The clean run used this machine's tools (Arch bash, awk, git, python), not Ubuntu's.
  Version differences can make a test fail only in CI. T6 is the real proof before merge.
- R3 `specs/003-session-mods/spikes/check.sh` has no test. Its fix is quoting only.
  `bash -n` is the only check.
- R4 Pinned shellcheck and CLI versions do not update by themselves. A newer version can bring new
  findings or validation rules, and that needs a manual bump.
- R5 SC1010 and SC1007 are off for the whole repo, so those rule classes are also hidden in
  `scripts/`. SC2034 is off for `tests/` and for all of `scripts/common.sh`.
- R6 The two rc files must stay in sync for SC1007/SC1010. A rule added to the root rc does not
  reach `tests/` unless it is also added to `tests/.shellcheckrc`.
- R7 CI runs on PRs into every base, including stacked branches. Each such PR costs one runner job.
