---

description: "Task list for 037 goal loop batch 3"
---

# Tasks: Goal loop batch 3 (issue #160 S-P8 commit grant, S-P9 auto gates)

**Input**: `specs/037-goal-loop-batch3/` (spec.md, decisions.md, plan.md, research.md, data-model.md, contracts/interfaces.md, quickstart.md)

**Tests**: every FR has a test task, written first so it fails, before the task that builds it. Every task ends with `Test:` and its exact test command. A test task's `Test:` line is the green command; its red state is described in words after it. Run each test file once before its test task: if it is not green on the base, stop and report.

**Exact strings**: contracts C1 to C10 in `contracts/interfaces.md`, shapes E1 to E3 in `data-model.md`. Tests and code use them word for word.

**Case IDs**: each new Python test method name starts with `test_grant_` (phase and guard tests), `test_grant_not_` (the SC-002 negative controls), `test_grant_lock_` (approve tests) or `test_staged_` (D10). Their docstring or first `subTest` label starts with the case ID named below. Grep that each name is unused first.

**Environment in tests**: every new hook test removes `CLAUDE_PROJECT_DIR` from the child environment, or sets it to the temp project. A test run inside a Claude session inherits the live value, and inside a pane worker it would make `worker_session` true.

**Commit messages**: after T012 lands, the lock denies a Bash command that names `st-grant.json`, `st-gates.json`, the old name `st-typed.json` or `.stratum/typed`. `st-git` messages for this feature name no file, as `agents/st-git.md` step 6 already says.

**Lock and lane builders (F6)**: after Lane D (T012) merges, the C5 lock denies any Bash command that names `st-grant.json`, `st-gates.json`, `st-typed.json` or `.stratum/typed` unless every part of it is a read (`cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat`, `diff`). That holds in every session and every lane, for `sed`, `rg`, `python3 -c` and a `bash -c` test line too. Read those files with the Read tool or a read-only command. No Claude tool may write them, Edit and Write included (C5). Tests write them from inside the test file in a temp folder, so they are not affected. Keep the names out of commands that are not read-only, and out of every `Test:` line: `scripts/st-verify.sh` runs a `Test:` line under `bash -c`, and the lock denies that (Inspect F1).

**Live plugin**: this checkout is the live plugin. After T005, run `/reload-plugins` before any live check: a new module loads only on reload.

## Format: `- [ ] T### [P?] [Story] What. Owns: <files, [P] only>. Test: <cmd>.`

- **[P]**: no shared file in the phase and no other task's result; the task ends with `Owns:`
- **[lock]**: none. Each test file uses its own temp folder.
- **[screen]**: none. The feature makes no page or view.
- A task with an operator check as a gate names its action; quickstart.md carries the same gate.

---

## Phase 1: Setup

- [x] T001 Operator check, **gate: the build**. Result (2026-12-16, Claude Code 2.1.337, run in a tmux-driven interactive session on the user's word "run it on a mock session"; keys sent by `tmux send-keys`, which is terminal input like typing): `check.py` exit 0. Typed `hello` and `/st037-probe:st x auto gates commit auto`: `composer`, sha256 match, module `sid` equals the hook `session_id`. Hand-back: `peer`, `isMeta` true. wakeup, loop and cron: each ran, `scheduled-trigger`, `isMeta` true. peer (second session): ran by SendMessage from the orchestrator session to a fresh probe session, bare text with no framing (D44): `peer`, `isMeta` true, text wrapped in `<cross-session-message ...>`; `check.py` prints `peer: ran` and exits 0. No consent or trust question for the plugin's gating hook (only the folder trust question). `line_for_prompt_id` was null for every prompt: the transcript line is not written before `UserPromptSubmit`. No build task (T005, T006, T008, T010, T012) starts before it passes. The user runs quickstart Q0, by hand or (D44) with keys sent by `tmux send-keys` into a mock session, in an interactive `claude --plugin-dir /tmp/st037-probe/mod --settings /tmp/st037-probe/bin/settings.json`. Pass needs:
  - a typed plain line and a typed slash command line that each have a `UserPromptSubmit` line, a `composer` module line, and a module `sha256` equal to the SHA-256 of the hook `prompt`;
  - a subagent hand-back that logs another kind (read by eye);
  - live controls (D42), each firing the probe's equivalent of `/stratum:st x auto gates commit auto`, `/st037-probe:st <word> auto gates commit auto`, with no key typed: ScheduleWakeup (`wakeup`), `/loop` (`loop`), CronCreate (`cron`), and a SendMessage from a second session (`peer`).
    - A control counts as run only when `/tmp/st037-probe/log.jsonl` (the `UserPromptSubmit` probe) has its prompt.
    - `wakeup`, `loop` and `cron` MUST each run. Each must give no module line or a module line with a kind other than `composer`.
    - Only `peer` may be unverified, because the 2.1.337 tool text says "No one outside this session can be reached" (research.md R2). Then the T001 result lists `peer: unverified` for the user to accept before the build.
  Also note any consent or trust question for the plugin's gating hook, and the hook's `line_for_prompt_id`. If any control logs `composer`, or a typed line does not, stop: D37 does not hold, and D37, D27, D28 and D31 go back to the user. If `wakeup`, `loop` or `cron` cannot be made to run, T001 fails and the result goes to the user. This task changes no file. Test: python3 -I /tmp/st037-probe/bin/check.py (quickstart Q0 gives its text; it exits 1 on a fixture with only the two typed lines, on a control that logs `composer`, and on a missing `loop` prompt, and 0 on the full pass fixture). At Close (2026-12-17) the probe folder `/tmp/st037-probe/` was gone: this command exits 2 and cannot be run again as written. The result above stands.
- [X] T002 [P] Local file rows for `.stratum/st-grant.json`, `.stratum/typed/` and `.stratum/st-gates.json` (D72):
  - three lines in `.gitignore`;
  - three entries at the end of `IGNORE` in `scripts/st-update.sh`;
  - the three names added to the U31 `for n in ...` list in `tests/test_st_update.sh`;
  - three `own` rows in the DESIGN.md D13a table, after the `.stratum/git-guard.json` row: `st-grant.json`: "The commit and auto gates grant of this checkout's session. Only `st-phase.py` writes it."; `.stratum/typed`: "One typed stamp per session, `<session id>.json`, a SHA-256 of the typed prompt. `st-typed.mjs` writes it, `st-phase.py` reads and removes it."; `st-gates.json`: "The user's gate stop settings. Only the user writes it."
  Owns: `.gitignore`, `scripts/st-update.sh`, `tests/test_st_update.sh`, `DESIGN.md`. Test: bash tests/test_st_update.sh && bash tests/test_local_files.sh.

---

## Phase 2: Foundational (typed stamp and grant writer: FR-001, FR-002, FR-003, FR-004 hook side, FR-006 note, FR-014)

**Goal**: only typed words make a grant record, and the hook ends it.

**Independent Test**: `node tests/test_typed_module.mjs` and `python3 tests/test_phase_hook.py -k grant`.

- [X] T003 [P] Write `tests/test_typed_module.mjs` in the form of `tests/test_token_weather.mjs`: import `../hooks/st-typed.mjs`, collect the handler with `register`, and drive it with a fake `$` (`fs.exists`, `fs.write`, `session.id` that returns `s1`) and a fake `next` that records its calls and returns `{ text: "ok" }`. Cases:
  - TM1: origin `composer`, text `hello`: one write to `.stratum/typed/s1.json` whose JSON is `{session: "s1", sha256: "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824", time: <number>}` (the SHA-256 of `hello`), has no `text` key, and ends with `\n`. Also text `é ok`: `sha256` is the hex of `crypto.subtle.digest` over its UTF-8 bytes, computed in the test.
  - TM2: origin `composer`, `command: {name: "stratum:st", args: "#160 auto gates"}`, text `/stratum:st #160 auto gates`: `sha256` is the hash of the full line.
  - TM3: each origin kind `sdk`, `peer`, `peer-send-message`, `scheduled-trigger`, `task-notification`, `plugin`, `unclassified`, and no origin at all: `sha256` is `null`.
  - TM4: origin `composer` with `isMeta: true`: `sha256` is `null`.
  - TM5: no `.stratum` folder in the walk up from the cwd: no write.
  - TM6: `fs.write` throws, and in a second run `session.id` throws: the handler returns `{ text: "ok" }` and does not throw.
  - TM7: in every case, `next` ran exactly once with the same `e` object, and the handler returned what `next` returned.
  - TM8: `hooks/hooks.json` parses and its `modules` list is `["./token-weather.mjs", "./st-typed.mjs"]` (contract C7). Without this entry the module never loads and no grant is ever made.
  - TM9 (contract C8, the stamp is written before `next`): a fake `fs.write` that returns a promise which resolves only after a `setTimeout` of 20 ms and then sets a flag `written`. The fake `next` records `written` when it runs. For a `composer` prompt, `next` ran once, and `written` was `true` at that moment.
  Fix rounds added TM10 to TM16: TM10 to TM13 (the walk up from the session cwd and its stop at `.git`, D57), TM14 to TM16 (one file per session, the session id check, D69, D72).
  Red: the import of the missing module throws, and the file exits 1. Owns: `tests/test_typed_module.mjs`. Test: node tests/test_typed_module.mjs.
- [X] T004 [P] Write the grant tests in `tests/test_phase_hook.py`, in `PhaseHookTest` after `test_hook_registered`. Add helpers:
  - `stamp(text, sid="s1", age=0)` writes `.stratum/typed/<sid>.json` (E1) with `sha256` set to `hashlib.sha256(text.encode("utf-8")).hexdigest()`, or `null` when `text` is `None`;
  - `typed(text, sid="s1", pid="p2", transcript=None)` writes a valid stamp and sends `UserPromptSubmit` with `prompt_id` and `transcript_path`;
  - `grant()` reads `.stratum/st-grant.json` or returns `None`.
  Run every new case with `CLAUDE_PROJECT_DIR` removed from the child environment. Cases:
  - G1 `test_grant_task_line`: state `lane: full, phase: done, feature_directory: specs/001-x`; `typed("/stratum:st #160 auto gates commit auto")`. The record has `session` `s1`, `prompt_id` `p2`, `feature` and `lane` `null`, `commit` and `gates` `on`. The note `Stratum: grant written: auto gates, commit auto.` is in the context. `st-typed.json` is gone. The same for `/stratum:st-full`, `/stratum:st-fast` and `/stratum:st-define` lines, one phrase each, with the one-name notes, and for `Commit   AUTO` spacing and case. For those three lines the same prompt starts a lane, so the record's `lane` is bound to it (`full`, `fast`, `full`).
  - G2 `test_grant_not_sources` (SC-002): `/stratum:st #160 auto gates commit auto` writes no record and no grant note when:
    - (a) there is no stamp;
    - (b) the stamp `sha256` is `null` (a hand-back or another session's message);
    - (c) the stamp `session` is `s9`;
    - (d) a wakeup: stamp `sha256` `null` and prompt `/stratum:st #160 auto gates`;
    - (e) a `PreToolUse` Skill call `stratum:st-define` with args `x auto gates commit auto` and a valid stamp for that text;
    - (f) a stamp 31 s old;
    - (g) a stamp made from a text that differs by one character;
    - (h) a stamp whose `sha256` is the prompt text itself, not its hash;
    - (i) a valid stamp with a payload that has `agent_id` `a1`.
  - G3 `test_grant_not_positions` (US3 scenario 3): with valid stamps, none for:
    - `please read about auto gates in the issue`;
    - `/stratum:st #160 auto gates and more`;
    - a two-line prompt `/stratum:st #160\nauto gates`;
    - `/stratum:st auto gates` (no task words);
    - `/stratum:st-plan x auto gates`;
    - `/stratum:st-quick x commit auto`;
    - `yes`.
  - G4 `test_grant_build_gate` (US1 scenarios 5, FR-003): the previous reply comes from a transcript of `prompt_line("go", "p1")` and `reply_line('OK to build? Answer "yes", or "yes, commit auto".')`.
    - With `phase: inspect`, `Yes,  commit AUTO` grants `commit` with `feature` and `lane` from `state.json`.
    - With `lane: fast, phase: fast`, `yes commit auto` grants it.
    - None for: `phase: plan`; `phase: inspect` with a reply that lacks the quoted offer; `yes` with `phase: inspect`.
    - `yes, commit auto` typed when no gate is open (`phase: build`) writes none (US3 scenario 4).
  - G5 `test_grant_grill_answer`: `phase: define`.
    - With a reply holding `Last question: answer "auto gates" or "no".`: `auto gates` grants `gates` with `lane` from `state.json` and `feature` `null`, and `commit auto` writes none.
    - With the reply of all three offers: `auto gates commit auto` grants both.
  - Run G4 and G5 twice (one `subTest` each): once with the transcript as above, and once with one more line at its end, `{"type": "user", "origin": {"kind": "human"}, "message": {"role": "user", "content": <the prompt>}}` with no `promptId`. That is the case where the host wrote the prompt's line before the hook ran. Both runs grant the same (contract C1 "Previous reply").
  - G6 `test_grant_not_worker` (FR-014): a regular file `.stratum/worker` in the project; a valid task-line stamp writes no record.
  - G7 `test_grant_ends` (data-model E2 end table), one `subTest` per row, each starting from a record with both `on`, `session` `s1`, `prompt_id` `p2`, `lane` `full`, `feature` `specs/001-x`:
    - `Build done.` through `stop_event`: `commit` `ended`, `gates` `on`, `ended_by` `build`.
    - a Skill `stratum:st-close`: `commit` `ended`, `ended_by` `build`.
    - `Phase: done` through `stop_event`: both `ended`, `ended_by` `done`.
    - a new spec folder found on the Define path (`define_before` set, then `PostToolUse` with a new `specs/002-y/spec.md`): both `ended`, `ended_by` `feature`.
    - the same with record `feature` `null`: `feature` becomes `specs/002-y`, both stay `on`.
    - a Skill `stratum:st-fast` with prompt id `p3`: both `ended`, `ended_by` `lane`.
    - the same with record `lane` `null`: `lane` becomes `fast`, both stay `on`.
    - a typed `/stratum:st next task` with prompt id `p3` and no stamp: both `ended`, `ended_by` `new run`.
    - `SessionEnd` with session `s1`: both `ended`, `ended_by` `session`.
    - `SessionStart` with `source` `resume`, and again with `clear`: both `ended`.
    - Refused gate (D43, contract C1 "Refused gate"), each answer sent with `typed()` (a valid stamp) unless the row says otherwise:
      - a refused Fast gate: a record with only `commit` `on` (`gates` `null`), `lane` `fast` and `feature` `null`, state `lane: fast, phase: fast`, the previous reply `reply_line('Plan: x. Answer "yes", or "yes, commit auto".')`, prompt `no`: `commit` `ended`, `gates` `null`, `ended_by` `refused`;
      - the previous reply holding the C2 gate mark line, prompt `B`: both `ended`, `ended_by` `refused`;
      - an option code (V14): the previous reply holding the C2 gate mark line, prompt `064`: both `ended`, `ended_by` `refused`;
      - controls, record unchanged: the same Fast gate reply with prompt `yes`, `Yes.` (F25), and `Yes,  commit AUTO!`;
      - controls, record unchanged (D47, F17): a record with only `commit` `on`, state `phase: define`, the previous reply a grill question with no mark (`reply_line('Q3. Which store? A: 064  B: 065')`), prompt `064`: `commit` stays `on`;
      - controls, record unchanged (F21): the Fast gate reply with the build gate offer and no mark, state `phase: build`, prompt `no`: no refused end and no grant;
      - controls (F28): a record with `commit` `on` and `lane` `quick`, state `lane: quick, phase: quick, feature_directory: specs/001-x`, a typed `/stratum:st-plan x` with no stamp: the hook exits 0, the record is unchanged (`/stratum:st-plan` is no `LANE` command, and `state.json` keeps `lane` `quick`, so no lane end), and the guard's Quick check (GG4) keeps the commit grant off; prompt `no` after a reply with no gate mark and no build gate offer; prompt `no` with a payload that has `agent_id` `a1`; a non-typed `no` at the open Fast gate (no stamp, and again a stamp with `sha256` `null`, as a wakeup or a hand-back).
    - Controls, record unchanged: `SessionStart` `compact`; `SessionEnd` with session `s9`; a Skill `stratum:st-build`.
  - G8 `test_grant_sticky` (D39): after the `Phase: done` end, write `state.json` back to `phase: build`, then fire `stop_event`, `pre_skill("stratum:st-build")` and a typed `hello` with a valid stamp. Both stay `ended`. A typed task line with phrases then writes a new record with `on`.
  - G9 `test_grant_merge`: a gates grant from a task line, then a build gate answer in a later prompt adds `commit` `on` to the same record and binds `feature`. If the record's `commit` is `ended`, the answer writes a new record. The same when only `gates` is `ended` and `commit` is `null` (F22: any `"ended"` field starts a new record).
  - G10 `test_grant_commit_mode_note` (FR-006): `.stratum/git-guard.json` with `{"commit": "auto"}`, then with the option `CLAUDE_PLUGIN_OPTION_COMMIT=auto` and no file. A plain prompt's context ends with `Stratum: commit mode is auto.` With mode `ask`, the note is absent.
  - G11 `test_grant_bad_files`: `st-grant.json` holds `{bad`, and a valid task-line stamp writes a new record. the stamp file `.stratum/typed/s1.json` holds `[]`, and no record is written and the file is gone.
  - G12 `test_grant_hooks_registered`: in `hooks/commands.json` (contract C7), the `SessionEnd` entry holds `CMD`, and exactly one `SessionStart` entry with matcher `resume|clear` holds `CMD`.
  - G13 `test_grant_stamp_consumed` (each stamp is used once, also when T006 exits early): with a valid stamp for its own text, each of these prompts leaves no stamp file and writes no record: `hello`; `please read about auto gates in the issue`; `yes, commit auto` with `phase: build`; and `/stratum:st #160 auto gates` with a stamp 31 s old.
  Fix rounds added the tests below in the same file (names in `tests/test_phase_hook.py`, D51 to D79): `test_grant_lane_binds_everywhere`, `test_grant_gate_needs_full_offer`, `test_grant_other_session_ends`, `test_grant_define_redo_binds_feature`, `test_grant_auto_gates_note`, `test_grant_note_run_checks`, `test_grant_grill_line`, `test_grant_lane_start_note`, `test_grant_note_record_replaced`, `test_grant_build_skill_under_fast`, `test_grant_note_after_end`, `test_grant_note_state_owner`, `test_grant_state_session`, `test_grant_fast_to_full`, `test_grant_unreadable_state_ends`, `test_grant_stamp_per_session`, `test_grant_bad_state`.
  Red: G1, G4, G5, G7 to G13 fail; G2, G3 and G6 pass on the base (no grant code yet). They must also pass after T006. Owns: `tests/test_phase_hook.py`. Test: python3 tests/test_phase_hook.py -k grant.
- [X] T005 Build `hooks/st-typed.mjs` (contract C8, data-model E1). Add `./st-typed.mjs` to `hooks/hooks.json` (contract C7). Test: node tests/test_typed_module.mjs.
- [X] T006 Build the grant writer in `hooks/st-phase.py` and the two registrations in `hooks/commands.json` (contracts C1, C3, C7, data-model E1 and E2):
  - Load `worker_session` from `hooks/st-approve.py` as the `importlib` block at the top of `hooks/st-git-guard.py` does. On a load error, make no grant.
  - At `UserPromptSubmit`, in this order, all before the existing lane-start branch (so a lane command with phrases binds `lane` in the same run):
    1. read and remove `.stratum/typed/<session id>.json`, on every prompt, whatever comes next (also at `SessionEnd`, D69);
    2. the `LANE` new-run end;
    3. the refused-gate end (contract C1 "Refused gate", D43), checks in the C1 order: the answer is not a yes form, the loaded record has this session and a field `"on"`, the stamp is valid (step 5's result); only then read the previous reply (as in step 6), and end both grants when a gate is open;
    4. classify the prompt with no file or `git` read: the `TASK` form, or a gate or grill answer form with the gate check on `state.json` as loaded. No form: no grant, skip 5 to 7;
    5. the cheap checks: no `agent_id`, stamp `session`, stamp `sha256` against `hashlib.sha256(prompt.encode("utf-8")).hexdigest()`, the 30 s window. One fails: no grant, skip 6 and 7. Compute this result once per event, the first time step 3 or step 5 needs it, and reuse it in the other step;
    6. for a gate or grill answer only, the previous reply as C1 "Previous reply" says (`turn_text(data.get("transcript_path"), None)`, after skipping one trailing real user line whose text equals the prompt). Read it once per event: step 3 and step 6 share it;
    7. `worker_session(cwd)` last, since it runs `git`; then write or merge the record.
    The C3 notes go after the label note.
  - Built later (D51 to D79): the record also ends with `lock`, `state` and `session` (D70, D73, D75, D78); the lane binds for `design` and for the Agent Quick route (D54, D65), and `st-plan`, `st-inspect` and `st-build` under lane `fast` set `full` (D74, D77); the state keeps a `session` field (E4); the whole read, change and save of the record and the state run under one `flock` on `.stratum` (D77); the notes follow C3 (D63, D71, D78, D79).
  - Load the record once per hook event. Apply every end, bind and write of this event to that in-memory record, and save it at most once, with `save()`, only when it changed. Save it right after the existing `save(path, state)` call and before the label code (`lane, phase = state.get("lane"), state.get("phase")`), so a failure in the label code cannot lose an end (F28).
  - Define the C2 mark as one line, `GATE_MARK = '<the mark>'`, for the T015 check.
  - Apply `NORM` as contract C1 says, with the trailing `.` and `!` cut (F25).
  - Ends:
    - `DONE` and `CLEAR`: in the `if done:` and `if clear:` branches of `main()`, where `phase` is set to `done` and `skill` is cleared;
    - the feature bind or end: where `feature_directory` is set from `found`;
    - the lane bind or end: in the lane-start branch, after `state["lane"]` is set;
    - `SessionEnd` and `SessionStart` `resume` or `clear`: at the top of `main()`, then return.
  - Put `# ponytail: a stamp older than 30 s gives no grant, raise the window if a typed grant is lost` on the window constant.
  - Negative control (SC-003), after the tests are green. Copy the tree to a scratch folder once: `rm -rf /tmp/st037-nc && mkdir /tmp/st037-nc && cp -r hooks tests /tmp/st037-nc/`. For each mutation below: first refresh the scratch hook from the original (`cp hooks/st-phase.py /tmp/st037-nc/hooks/st-phase.py`), then take out that one check in `/tmp/st037-nc/hooks/st-phase.py` only, then run only the named test method, and see it fail on the named case:
    - the stamp `session` compare: `python3 /tmp/st037-nc/tests/test_phase_hook.py -k test_grant_not_sources` fails on G2 (c);
    - the feature end (the record's `feature` differs from the new `feature_directory`): `python3 /tmp/st037-nc/tests/test_phase_hook.py -k test_grant_ends` fails on the G7 `feature` row;
    - the `LANE` new-run end: the same command fails on the G7 `new run` row;
    - the refused-gate end: the same command fails on the G7 refused Fast gate row.
    Write the four results in the build report. The worktree's own `hooks/st-phase.py` does not change.
  Test: python3 tests/test_phase_hook.py && python3 tests/test_model_hook.py && python3 tests/test_approve_hook.py -k registered && bash tests/test_session_hooks.sh.

**Checkpoint**: typed task lines, gate answers and grill answers write a grant, and every end in E2 holds.

---

## Phase 3: User Story 1 - A user on `commit: ask` grants commits for one build (Priority: P1)

**Goal**: FR-004 guard side, FR-005, FR-006 guard side, FR-007.

**Independent Test**: `python3 tests/test_git_guard.py -k grant` and `python3 tests/test_git_guard.py -k staged`.

- [X] T007 [P] [US1] Write the guard tests in `tests/test_git_guard.py`, in `GitGuardTest`.
  Add a helper `granted_repo(commit="on", session="s1", feature="specs/001-x", state=None)`. It writes `.stratum/st-grant.json` (E2) and `.stratum/state.json` (default `{"feature_directory": "specs/001-x", "phase": "build", "lane": "full"}`) in `self.repo`, and points `HEAD` at `refs/heads/feat-x` with `git symbolic-ref`. Run every new case with `session="s1"`, `env={"CLAUDE_PROJECT_DIR": self.repo}` and `set_mode("ask")`, unless a case says otherwise.
  Cases:
  - GG1 `test_grant_allows`: `git commit -m 'fix: x'` gives `(None, "")`. The same in a subfolder `cwd`.
  - GG2 `test_grant_default_branch` (US1 scenario 2, SC-003): `HEAD` on `main`, then `master`, then `trunk` with `refs/remotes/origin/HEAD` pointing at `refs/remotes/origin/trunk`: each gives `ask`.
  - GG3 `test_grant_keeps_checks` (US1 scenario 3), with the grant:
    - `--amend` gives `ask`.
    - `git -C sub commit -m 'fix: x'` (another checkout) gives `ask`.
    - `git -c trailer.x=y commit -m 'fix: x'` gives `ask`.
    - another branch: `git switch main && git commit -m 'fix: x'` gives `ask` (the switch makes the commit `elsewhere`).
    - a `Co-Authored-By` message gives `deny`.
    - each `FORM_DENIED` command gives `deny` with `COMMIT_DENY`.
  - GG4 `test_grant_scope` (US1 scenario 4, SC-003): each gives `ask`:
    - session `s9`, and no session;
    - `state.json` `feature_directory` `specs/002-y`;
    - `phase` `close`, then `done`;
    - `commit` `ended`, then `null`;
    - a refused Fast gate (D43): record `commit` `ended`, `ended_by` `refused`, `feature` `null`, state `lane: fast, phase: fast`;
    - the Quick lane (D45): state `lane: quick`, `phase` `null`, record `feature` `null` (a `/stratum:st` run that triage sent to Quick);
    - `st-grant.json` holding `{bad`;
    - no `state.json`;
    - no `st-grant.json`.
    The control: a record with `feature` `null` (a run with no spec folder, D45) and any `feature_directory` gives `(None, "")`.
  - GG5 `test_grant_modes` (US1 scenario 6, SC-005): mode `auto` with no grant, and with the grant, gives `(None, "")` as today. Mode `deny` with the grant gives `deny`.
  - GG6 `test_staged_empty_line` (FR-007): mode `ask` with nothing staged in `self.repo`. The reason holds `Nothing is staged yet. Files that this command adds are not listed.` and not `No files are staged.`
  Later tests in the same file: `test_grant_lane_match` (the record's lane against the state's, D62), `test_grant_symbolic_ref` (D50, D78, D79), `test_grant_state_session` (D77).
  Red: GG1, the GG4 control and GG6 fail. GG2, GG3, GG5 and the other GG4 rows pass on the base and must pass after T008. Owns: `tests/test_git_guard.py`. Test: python3 tests/test_git_guard.py -k grant && python3 tests/test_git_guard.py -k staged.
- [X] T008 [US1] Build the commit grant in `hooks/st-git-guard.py` (data-model E2 "Read by the guard", research.md R7 and R8):
  - Add a keyword parameter `session=None` to `judge()`. In `main()`, `check()` passes `session=data.get("session_id")` to `judge()`. No new module-level value.
  - Add `granted(gitdir, session)`.
  - Change the `commit` condition in `judge()` to `not amend and not elsewhere and not trailer and (m == "auto" or m == "ask" and granted(gitdir, session))`, so the amend, elsewhere and trailer checks run before `granted()` reads a file or runs `git`.
  - In `staged_summary()`, return the contract C4 text in place of `"No files are staged."`.
  - Negative control (SC-003), after the tests are green: `rm -rf /tmp/st037-nc-guard && mkdir /tmp/st037-nc-guard && cp hooks/st-approve.py /tmp/st037-nc-guard/`. For each mutation below: first refresh the scratch guard from the original (`cp hooks/st-git-guard.py /tmp/st037-nc-guard/st-git-guard.py`), then take out that one check of `granted()` in `/tmp/st037-nc-guard/st-git-guard.py` only, then run only the named test method with `ST_GIT_GUARD=/tmp/st037-nc-guard/st-git-guard.py`, and see it fail on the named row:
    - the session check: `python3 tests/test_git_guard.py -k test_grant_scope` fails on the GG4 `s9` row;
    - the feature check: the same command fails on the GG4 `specs/002-y` row;
    - the run check (`phase` not `close` or `done`): the same command fails on the GG4 `phase` row;
    - the branch check: `python3 tests/test_git_guard.py -k test_grant_default_branch` fails (GG2).
    Write the four results in the build report. The worktree's own `hooks/st-git-guard.py` does not change.
  Built later (D49, D50, D62, D77, D78, D79): `granted()` also checks that the record's lane equals the state's and is not `quick` or `design`, that the state's session is null or this session, and that the commit's repo shares the project's git common dir; the branch is the full ref `refs/heads/...`, not `main`, `master` or the `origin/HEAD` target, and a detached HEAD gets no grant. `symbolic-ref` makes the commit `elsewhere` unless it has exactly one operand, no `$` in it and no delete flag (the read form `symbolic-ref HEAD` does not count); redirections are dropped before that count (D78, D79).
  Test: python3 tests/test_git_guard.py.

**Checkpoint**: with a grant, a feature-branch commit runs with no prompt. Every still-ask case asks.

---

## Phase 4: User Story 2 - A user grants "auto gates" for one run (Priority: P1)

**Goal**: FR-006 offers, FR-008 to FR-012, FR-015.

**Independent Test**: `bash tests/test_lane_steps.sh`; the live trace T016 (SC-004).

- [X] T009 [P] [US2] Add the contract C10 rows to the `rows <<'EOF'` block of `tests/test_lane_steps.sh`, after row 37 (rows 38 to 50, as contract C10 lists them). Each pin has 5 words or fewer and sits on one line of its file, so `tests/test_pin_unique.sh` passes. Red: rows 38 to 46 print `FAIL`, and the file exits 1. Owns: `tests/test_lane_steps.sh`. Test: bash tests/test_lane_steps.sh && bash tests/test_pin_unique.sh.
- [X] T010 [US2] Edit the five skills with contract C9 S1 to S5, word for word:
  - `skills/st/SKILL.md`: the new section 4, before `## Always`;
  - `skills/st-fast/SKILL.md`: the step 2 `**Gate:**` line;
  - `skills/st-plan/SKILL.md`: step 2, after the `[screen]` sentence;
  - `skills/st-inspect/SKILL.md`: the `Ask: "OK to build?"` line becomes the two S4 lines; S4 keeps the `Ask: "OK to build?"` start that `tests/test_inspect.sh` S6 pins;
  - `skills/st-define/SKILL.md`: the last paragraph of step 1.
  Change no other line. Test: bash tests/test_lane_steps.sh && bash tests/test_pin_unique.sh && bash tests/test_no_frontend_design.sh && bash tests/test_on_demand.sh && bash tests/test_inspect.sh && bash tests/test_state.sh && bash tests/test_triage_rules.sh && bash tests/test_test_scope.sh && bash tests/test_design_lane.sh && bash tests/test_risk_rules.sh && bash tests/test_verify.sh && bash tests/test_worker_rules.sh && bash tests/test_shortcuts.sh && bash tests/test_advisor_rules.sh && bash tests/test_plan_rules.sh && bash tests/test_research.sh && python3 tests/test_upstream_text_yaml.py.

**Checkpoint**: the skills hold every gate rule, offer and stop of S1 to S5.

---

## Phase 5: User Story 3 - Only the user's typed words create a grant (Priority: P1)

**Goal**: FR-013. FR-001, FR-002, FR-003 and FR-014 are built in Phase 2; their negative controls are G2, G3, G4 and G6.

**Independent Test**: `python3 tests/test_approve_hook.py -k grant_lock`.

- [X] T011 [P] [US3] Write the lock tests in `tests/test_approve_hook.py`, in `ApproveHookTest`. Use `pre` and `pre_bash` with `env={}` and a project folder with `.stratum/` and no worker marker (the main session). Cases:
  - GL1 `test_grant_lock_edit_tools`: deny with the contract C5 reason for:
    - Write, Edit, MultiEdit and NotebookEdit of `.stratum/st-grant.json`, `.stratum/st-typed.json` and `.stratum/st-gates.json`;
    - the absolute path, and `./.stratum/../.stratum/st-grant.json`;
    - an upper-case `.stratum/ST-GATES.json`.
  - GL2 `test_grant_lock_bash`: deny for:
    - `echo {} > .stratum/st-grant.json`;
    - `cd .stratum && tee st-gates.json`;
    - `python3 -c "open('.stratum/st-typed.json','w')"`;
    - `rm .stratum/st-grant.json`;
    - `cp x .stratum/st-gates.json`.
  - GL3 `test_grant_lock_reads`: no deny for:
    - Bash `cat .stratum/st-grant.json`, and `jq . .stratum/st-gates.json`;
    - Bash `echo x > src/aggregates.json`, `touch delegates.json` and `echo x > grant.json` (base name differs);
    - Read of `.stratum/st-grant.json`;
    - Grep with `path` `.stratum`;
    - the control: Write of `.stratum/other.json` and Bash `cat .stratum/state.json`.
  - GL4 `test_grant_lock_worker`: in a worker session (a `.stratum/worker` file), Write of `.stratum/st-grant.json` is denied with the C5 reason.
  Fix rounds added `test_grant_lock_typed_session` (the `.stratum/typed` paths, the old `st-typed.json` name and the quote and `cd` forms, D48, D72).
  Red: GL1, GL2 and GL4 fail; GL3 passes on the base and must pass after T012. Owns: `tests/test_approve_hook.py`. Test: python3 tests/test_approve_hook.py -k grant_lock.
- [X] T012 [US3] Build the lock in `hooks/st-approve.py` (contract C5): a `GRANT_REASON` constant and a check function, `grant_lock`, with two word splits of its own and `guard_read`. In `main()`, at `PreToolUse`, run it before the worker `lock2` check. `REASON`, `lock2` and the monitor check do not change. Built later (D48, D52, D72): the protected names are `st-grant.json`, `st-gates.json`, `st-typed.json` and `.stratum/typed`; the Bash check matches a name only with a name boundary on both sides, and the second split also breaks on quotes and backslashes; the obfuscated form `'st-gr''ant.json'.strip()` passes (D52, an accepted limit). Test: python3 tests/test_approve_hook.py.

**Checkpoint**: no Claude tool write reaches the three files, in any session.

---

## Phase 6: Polish and cross-cutting

- [X] T013 [P] README (`README.md`):
  - In **Project files**, add `st-grant.json`, `typed/` and `st-gates.json`, each with "(git-ignored)".
  - After the **Git guard** bullet, add a **Commit grant and auto gates** bullet with:
    - the three ways to grant (C1);
    - what each grant covers and when it ends (E2);
    - the `.stratum/st-gates.json` format (E3), which the user edits by hand;
    - the sentence "With move-up off, the run moves up without asking, and the new lane starts with no grant." (D41);
    - the default branch: `main`, `master` and the branch `origin/HEAD` points to (D40);
    - the floor stops;
    - the refused gate (D43, V14), as the sentence "At an open gate, only "yes" or "yes, commit auto" keeps the grants: any other answer, an option code or a question ends them.";
    - the limits: the Bash lock matches text (D36); keys sent into the main session's pane read as typed (D38); the module API is early access (research.md R2); and (D46) the sentence "If you leave a build with no gate open, the commit grant stays on until your next typed lane command, a lane change or the session end."
  Owns: `README.md`. Test: grep -qF "into the main session's pane" README.md && grep -qF '"risk-high": true' README.md && grep -qF "Commit grant and auto gates" README.md && grep -qF "the new lane starts with no grant" README.md && grep -qF "an option code or a question ends them" README.md && grep -qF "the commit grant stays on until your next typed lane command" README.md.
- [x] T014 [P] Harness model (`docs/harness/`):
  - In `docs/harness/model/hooks.c4`, add the element `st-typed-mjs` for `hooks/st-typed.mjs` and its relations: `claude` runs it on `prompt.submit`, it writes `.stratum/typed/<session id>.json`, `st-phase.py` reads and writes the new files, `st-git-guard.py` reads `st-grant.json`.
  - In `docs/harness/model/data.c4`, add the three `datafile` elements.
  - Change the hooks counts in `docs/harness/atlas/data.mjs`, `docs/harness/atlas/atlas.html` and `docs/harness/atlas/SYSTEM.md` to what the test names.
  - Rebuild `docs/harness/README.md` with `npx -y likec4@1.60.0 export markdown docs/harness`.
  Owns: `docs/harness/`. Test: bash tests/test_harness_model.sh.
- [X] T015 After all lanes merge, run the shared regression set over the merged tree, plus the gate mark check (F18): `GATE_MARK` in `hooks/st-phase.py` (Lane A) must be in `skills/st/SKILL.md` (Lane C) word for word. The check exits 1 when the constant is missing or one word differs (planning proof on fixtures in `/tmp/st037-mark/`). This task changes no file. Test: python3 -I -c "import ast, re, sys; m = re.search(r'^GATE_MARK = (.+)$', open('hooks/st-phase.py').read(), re.M); sys.exit(not (m and ast.literal_eval(m.group(1)) in open('skills/st/SKILL.md').read()))" && node tests/test_typed_module.mjs && node tests/test_token_weather.mjs && python3 tests/test_phase_hook.py && python3 tests/test_git_guard.py && python3 tests/test_approve_hook.py && python3 tests/test_model_hook.py && bash tests/test_session_hooks.sh && bash tests/test_screen_rules.sh && bash tests/test_lane_steps.sh && bash tests/test_pin_unique.sh && bash tests/test_local_files.sh && bash tests/test_st_update.sh && bash tests/test_harness_model.sh.
- [X] T016 Operator live trace SC-004, **gate: the first release (version bump) of this batch**. Result (2026-12-18, Claude Code 2.1.346, version 0.27.15, one session in a separate worktree on `st037-trace` from 6d51dc7; keys sent through herdr on the user's word): steps 1 to 7 pass, the step 9 command exits 0 with `start=6d51dc7` (the branch `stratum-160-b3` is deleted). Commits: 6129e51 `allow`, 613421c `ask: git commit (commit: ask)`, 3f47fe4 `allow`. The step 5 `ask` showed a permission dialog in auto mode, and it was approved once. The commit reader printed no row times on 2.1.346, so it did not sort by time; the git commit times confirm the order. The user runs quickstart Q2 in one new session, with this project's commit mode set to `ask` in `.stratum/git-guard.json` for the trace and put back after it (Q2 steps 1 and 8). In auto mode an `ask` shows no dialog (D24), so each commit decision is read from the guard's `PreToolUse` record in the session transcript with the Q2 commit reader: no guard record is `allow`.
  - one Fast run with `auto gates commit auto` passes its gate on the advisor's verdict, writes one `, auto gates):` line to `decisions.md`, has its commit read `allow`, lists the choice at the end, and ends both grants at `Phase: done`;
  - one Fast run that adds a dependency stops at the gate (floor), and the `no` answer ends the grant with `refused` (D43);
  - one plain `yes` run (the no-grant control) has its commit read `ask: git commit (commit: ask)`;
  - one run answered `yes, commit auto` at the gate has its commit read `allow` (D27);
  - one `auto gates commit auto` run at `risk: high` stops at the gate (the `risk-high` stop, D45), and the `no` answer ends both grants with `refused` and makes no commit.
  This task changes no tracked file except the trace's own `decisions.md` line and typo fixes on the `st037-trace` branch. The user edits `.stratum/git-guard.json` (git-ignored) and puts it back. Test (quickstart Q2 step 9; it checks the `decisions.md` line on `st037-trace`, the commit decisions allow, ask, allow with no other commit, and the `refused` end): start=$(git merge-base st037-trace stratum-160-b3) && git diff "$start" st037-trace -- specs/037-goal-loop-batch3/decisions.md | grep -q '^+.*, auto gates):' && python3 -I /tmp/st037-probe/bin/commits.py allow ask allow. Q2 runs in one new session, because the script takes the session from the grant record.

---

## FR coverage

| FR | Test task (red first) | Build task |
|----|-----------------------|------------|
| FR-001 | T003 TM1 to TM4, TM9, T004 G2, G13 | T005, T006 |
| FR-002 | T004 G1, G3 | T006 |
| FR-003 | T004 G4, G5 | T006 |
| FR-004 | T004 G7 (with the refused rows), G8; T007 GG2, GG3, GG4 (with the refused and Quick rows); T009 row 46; the T006 and T008 negative controls | T006, T008, T010 |
| FR-005 | T007 GG1, GG3 | T008 |
| FR-006 | T004 G10; T007 GG5; T009 row 39, 42, 44, 45 | T006, T008, T010 |
| FR-007 | T007 GG6 | T008 |
| FR-008 | T004 G7 refused rows; T009 rows 38, 42 to 44, 46 | T006, T010; trace T016 |
| FR-009 | T009 rows 40, 46 | T010; trace T016 |
| FR-010 | T009 row 40 | T010 |
| FR-011 | T009 row 41 | T010; trace T016 |
| FR-012 | T009 row 45 | T010 |
| FR-013 | T011 GL1 to GL4 | T012 |
| FR-014 | T004 G6 | T006 |
| FR-015 | T009 row 45 | T010 |

---

## Dependencies

- T001 gates every build task (T005, T006, T008, T010, T012).
- Phase 2 (`hooks/st-typed.mjs`, `hooks/hooks.json`, `hooks/st-phase.py`, `hooks/commands.json`, `tests/test_typed_module.mjs`, `tests/test_phase_hook.py`), Phase 3 US1 (`hooks/st-git-guard.py`, `tests/test_git_guard.py`), Phase 4 US2 (five skills, `tests/test_lane_steps.sh`) and Phase 5 US3 (`hooks/st-approve.py`, `tests/test_approve_hook.py`) share no file. They run at the same time.
  - US1's tests write the grant record themselves, so they do not need Phase 2.
- In a phase: the test task first, then its build task. T003 and T004 run at the same time, then T005 and T006.
- T002 before every build task that names a new `.stratum/st-*.json` path (T006, T008, T010, T012), so `tests/test_local_files.sh` finds the D13a rows when the paths appear. T002 lands on the feature branch before any lane merges (Merge order step 0). T015 runs it.
- Phase 6: T013 and T014 after their lanes merge, T015 after all merge, T016 after the build and before the first release.

## Merge order (D42)

Each lane builds in its own worktree, started from the feature branch after step 0. Merge them into the feature branch in this order:

0. T002 (the local file rows), before the lanes start.
1. Lane D (T011, T012): the lock. It must be on the feature branch before any lane that writes or reads the grant record, so no tree ever has a grant writer or reader without the lock.
2. Lane A (T003 to T006): the stamp and the grant writer.
3. Lane B (T007, T008): the grant reader in the guard.
4. Lane C (T009, T010): the skill text. It has no code, so it can merge at any point after Lane D.

After each merge, run that lane's test command on the merged tree before the next merge.

## Parallel example

```text
After T001 passes, with T002 done:
Lane A: T003 + T004, then T005 + T006
Lane B: T007, then T008
Lane C: T009, then T010
Lane D: T011, then T012
Merge: D, then A, then B, then C (see Merge order)
After merge: T013 + T014, then T015, then T016 before the release
```

## Implementation strategy

MVP: Phase 2 plus US1. That gives the commit grant end to end: a typed "commit auto" makes the record, and the guard reads it. US2 adds the gate rules, and US3 the lock. Ship all three together: without US3, Claude could write the grant record (D32), so do not release before T012.

## Notes

- `tests/test_pin_unique.sh` covers `tests/test_lane_steps.sh`. C10 pins are checked against it in T009.
- No task edits `agents/st-git.md`, `skills/st-init/SKILL.md` or `skills/st-grill/SKILL.md` (vendored). `st-init` picks up the ignore rows through `st-update.sh items`.
