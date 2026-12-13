# Research: Quick goal check

## Sources

- `docs/audit/sp1-design.md` (v5, untracked) and `docs/audit/synthesis.md` (D1 to D5, untracked). Where they differ from [spec.md](spec.md), the spec wins.
- `specs/027-worker-goal-check/research.md` R0.1 and R0.2: what the `/goal` judge sees, and the start-step label.
- Code read at `41d9108`: `scripts/st-verify.sh`, `tests/test_verify.sh`, `skills/st-quick/SKILL.md`, `agents/st-quick.md`, `skills/st/SKILL.md:76-80`, `hooks/st-git-guard.py:80-135,263-287,486-530`, `hooks/st-phase.py:120-140`, `tests/test_phase_hook.py:314-341`, `tests/test_harness_model.sh`, `tests/test_pin_unique.sh`, `tests/test_herdr_workspace.sh:157-159`, `docs/harness/model/scripts.c4`, `docs/harness/atlas/data.mjs`, `.github/workflows/ci.yml`.
- Probes run in the session scratchpad on 2026-12-12 with git 2.56.1, bash 5.3, node 24.14.1. The repo was not changed.

## Decisions

### R1. The copy is a local clone at the exact SHA

- Decision: `git clone -q --no-checkout "$root" "$copy"`, then `git -C "$copy" checkout -q --detach "$sha"`, with `copy=$(mktemp -d)`.
- Rationale: probe: the clone and checkout exit 0, the copy's tracked status is empty, its HEAD is the SHA, the base commit object is present (`cat-file -e` exit 0), and `git worktree list` of the source is unchanged. The clone's hooks folder holds only `.sample` files, so no hook of `<root>` runs. Cloning a linked worktree path also works (probe: clone and checkout exit 0 from a `git worktree add` folder), which the live probe needs. A clone into the empty `mktemp -d` folder is allowed by git.
- Alternatives considered: a registered worktree (its removal needs the user's OK under the git guard, G3), a run in the user's checkout (untracked files can make it pass, G3). Turning off a global `core.hooksPath` with `-c core.hooksPath=/dev/null` inside the script: rejected. The git guard reads only Claude's Bash command text, so the script could turn hooks off without a deny. The plan keeps them on to respect the guard's policy that hooks must run (`hooks/st-git-guard.py:339-341`, `README.md:247`), and the hook is the user's own. Listed as a limit in plan.md.

### R2. Renames are split

- Decision: `git -c core.quotePath=false --literal-pathspecs diff --no-renames --name-only -z "$base" "$sha"`.
- Rationale: with default rename detection, a rename `other.txt` to the pinned path lists only the pinned path. `--no-renames` lists both (design fact, G4). The fixture sets `GIT_CONFIG_GLOBAL=/dev/null` so a user's `diff.renames=false` cannot hide the negative control.
- Alternatives considered: `--name-status` parsing (more code, same result).

### R3. Branch name check

- Decision: a branch is valid when both `git check-ref-format "refs/heads/$b"` and `git check-ref-format --branch "$b"` exit 0.
- Rationale: probe: `refs/heads/-bad` passes the first form, `--branch -bad` fails. `--branch HEAD` fails. `--branch` expands `@{-1}` in a repo with a branch history, and the first form refuses every name with `@{`. `a..b` fails the first form.
- Alternatives considered: a regex (misses git's own rules).

### R4. A failing `git diff` in the verifier

- Decision: check each diff's exit in the comment scan. A tracked `git diff` that does not exit 0, or a `--no-index` diff above 1, prints `FAIL git diff failed: <file>` and exits 1.
- Rationale: probe: delete the loose blob of the base version of a tracked file. `git diff -U0 <base> -- a.py` exits 128, while `git rev-parse -q --verify <base>^{commit}` still exits 0. Today the pipe at `scripts/st-verify.sh:22-24` drops that exit and prints `ok`. The same fixture is the test (`tests/test_verify.sh`). `git diff --no-index -U0 /dev/null a.py` exits 1 for a normal new file, so 1 is not an error there.
- Alternatives considered: `set -o pipefail` (awk's exit hides nothing, the loop's exit is lost inside `$( )` either way).

### R5. Interrupt cleanup

- Decision: `trap cleanup EXIT` and `trap 'drop_copy; exit 130' INT TERM HUP`. The test starts the checker with `setsid` in the background and stops it with `kill -TERM -- -<pid>` (the whole process group).
- Rationale: probe: a TERM to the group ends the check at once, the trap runs, the folder is gone, exit 130, under 1 s. A TERM to the script's PID alone waits until the check's child ends (30 s with `sleep 30`). A real Ctrl-C reaches the whole foreground group, so the group kill is the right model. In a non-interactive shell a background child is not a group leader, so `setsid` does not fork and `$!` is the new group id.
- Alternatives considered: `timeout` in the test (signals only the script).

### R6. Quoting in the goal line

- Decision: every command argument in the goal line is printed with `printf %q`. The edit text stays plain.
- Rationale: probe: `printf %q "it's a b"` gives `it\'s\ a\ b`, and `dir with space/f.py` gives `dir\ with\ space/f.py`. The git guard reads Bash text with `shlex` (`hooks/st-git-guard.py:80-105`). It cannot read `$'...'` together with `\'`. `printf %q` makes `$'...'` for any control character: a newline is refused by FR-005, but a tab is not. A check that holds both a tab and a `'` gives a pass command the guard cannot parse, so it asks the user instead of passing it. That is a prompt, not a wrong receipt; accepted for the attended pilot. A quoted check is one word, so a `git` word inside it is not read as a git call.
- Alternatives considered: single-quote wrapping by hand (more code, same result).

### R7. What the check inherits

- Decision: `ST_VERIFY_BASE` is read and unset by `st-verify.sh` before the check runs. The checker passes it only through `env` on the one `st-verify.sh` call and exports nothing.
- Rationale: `scripts/st-verify.sh:9` runs the check before `:15` exports `GIT_LITERAL_PATHSPECS`, so a check keeps git patterns (`tests/test_verify.sh:120`). The checker must keep that order and must not export `GIT_LITERAL_PATHSPECS` itself, so its own git calls use `git --literal-pathspecs`.
- Alternatives considered: a second copy of the comment rule in the checker (rejected, G6).

### R8. Harness model and atlas

- Decision: one script element, three relations, one atlas structure entry, four count changes, then the two rebuilds (plan.md Part 4).
- Rationale: `bash tests/test_harness_model.sh` passes at base (24 checks ok). A new `scripts/*.sh` with no element fails `coverage-scripts`, an element whose path does not exist fails `missing`, and every harness file must be named in exactly one atlas structure (`c_atlas`). The typed counts read 111 files and 16 scripts today (`docs/harness/atlas/data.mjs:7`, `SYSTEM.md:447,457`). A file under `skills/st-quick/` does not change a count: the skills listing counts folders. The atlas build needs `~/.claude/skills/system-atlas/assets/build.mjs` and `template.html` (present). `c_data` needs a data element for each `.stratum/` name in harness code, so the new files name only `.stratum/state.json`, which has one.
- Alternatives considered: a new step in the Quick view (`docs/harness/views/3-quick.c4`): not asked by FR-017, and it would change the view checks.

### R9. Test fixtures

- Decision: `tests/test_goal_check.sh` exports `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`, makes each fixture with `git init -q -b main`, commits with `git -c user.name=t -c user.email=t@t commit`, and runs every checker call with `TMPDIR` set to an empty folder of its own.
- Rationale: CI has no git identity and no default branch name. The user's global git settings must not change a result. An empty `TMPDIR` makes "the copy is gone" a plain `ls -A` check.
- Alternatives considered: `git config` in the fixture (the git guard blocks `git config` writes in this session; `-c` works).

### R10. Shell lint

- Decision: script and shell test tasks run `uvx --from shellcheck-py==0.11.0.1 shellcheck -S warning <files>`.
- Rationale: CI runs `shellcheck -S warning` on every tracked `*.sh` with `shellcheck-py==0.11.0.1` (`.github/workflows/ci.yml`). `shellcheck` is not installed here. Probe: the `uvx` command downloads that version and exits 0 on `scripts/st-verify.sh`.
- Alternatives considered: none.

### R11. Live probe setup

- Decision: the probe runs in a sibling worktree made by `bash scripts/st-worktree.sh probe-160 probe160` (`/home/hyuse/Desktop/stratum-probe160`). The edits are one-line wording changes in `docs/commands.md`, and the check is `bash tests/test_inspect.sh`. The probe worktree gets an ignored `.stratum/git-guard.json` with `{"commit": "ask"}`. Goal 4 pauses with one AskUserQuestion after the verify step.
- Rationale:
  - Check: probe in a fresh `--no-checkout` clone of HEAD with `ST_ROOT` unset: `bash tests/test_inspect.sh` exits 0 with 118 `ok` lines and no `SKIP`. It still exits 0 after each of the three probe edits (`Force a lane.`, `Set the statusline shape.`, `Quick-lane edits (one file)`), and exits 1 (`FAIL docs/commands.md agents`) when the `st-quick` agent row is deleted. So it passes the probe edits and can fail.
  - Commit prompt: the user's `~/.claude/settings.json` sets the plugin option `commit` to `auto`, and the git guard in this session said `commit: auto`. Goal 2 and SC-004 need the `commit: ask` prompt (FR-013). The guard reads `.stratum/git-guard.json` of the checkout first (`hooks/st-git-guard.py:271-287`), and `.gitignore:9` ignores that file, so a file in the probe worktree turns the prompt on there only and leaves the tree clean.
  - Goal 4 window: the branch switch must land after the verify step and before `ready commit`. A `/goal` keeps Claude working turn after turn until the condition is met (the docs page "Keep Claude working toward a goal", 027 Sources), and the loop also stops on an "impossible" verdict or after several turns with no tool use (`docs/audit/synthesis.md`, row "Claude `/goal` facts"). So a pause between turns is not reliable. An AskUserQuestion call blocks inside the turn until the user answers. The cost: the probe edits the start step and adds one question that FR-012 would otherwise send to needs-user. The alternative is a switch timed by hand while the agent runs, which does not land after the verify step.
  - Goal 1 turns: after the start step the goal is unmet, so Claude may start a turn by itself. The user presses Esc before it runs a command, then types the next probe step. Each fake is its own user turn. B8 replaced the Esc and typed-turn flow with one goal run: the start step lists steps A to E, and the verdict of each step is read from its goal_status record.
- Alternatives considered: a separate scratch repo (it would need the plugin turned on there), changing the user's global commit option (touches every project), timing the switch by hand while the agent runs (not after the verify step, as SC-003 asks).

### R12. Exit codes of `ready`

- Decision: bad arguments (form of root, base, branch, path, stage) exit 2. A failed check exits 1 with `not ready <stage>: <check>`. A path that is valid in form but is now a symlink, or sits under one, is the failed check `path` (exit 1).
- Rationale: FR-011 and SC-002 say so in these words. In `goal` and `pass` a symlinked path stays a refusal (exit 2, FR-005).
- Alternatives considered: none.

### R13. Tests that read the Quick skill

- Decision: the task that edits `skills/st-quick/SKILL.md` runs `tests/test_phase_hook.py`, `tests/test_verify.sh`, `tests/test_on_demand.sh`, `tests/test_pin_unique.sh`, `tests/test_test_scope.sh`, `tests/test_lane_steps.sh`, `tests/test_triage_rules.sh` and `tests/test_upstream_text_yaml.py`.
- Rationale: these read `skills/st-quick/SKILL.md` by name or by a `skills/*/SKILL.md` glob (grep of `tests/`). `tests/test_inspect.sh:119` and `tests/test_no_frontend_design.sh:12` list only skill folder names, which do not change. `tests/test_lock_rules.sh`, `tests/test_research.sh`, `tests/test_design_check.sh` and `tests/test_screen_rules.sh` name no Quick skill file. `skills/st-quick/goal.md` is not matched by any glob today.
- Alternatives considered: none.
