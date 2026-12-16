# Contracts: Goal loop batch 3

Exact strings and forms. Tests and code use them word for word. Data shapes E1 to E3 are in `data-model.md`.

## C1. Grant phrases (`hooks/st-phase.py`, at `UserPromptSubmit`)

`NORM(p)` is `" ".join(p.split()).lower().rstrip(".!")`: spaces joined, lower case, trailing `.` and `!` cut, so `Yes.` and `yes, commit auto!` match. Every form below needs a valid typed stamp (E1) and `worker_session(cwd)` false.

**Task line.** The prompt has no `\n`, and `TASK.fullmatch(prompt)` succeeds (the whole prompt, not a prefix). It grants each phrase in group 1, read with `NORM`:

```python
TASK = re.compile(r"\s*/stratum:st(?:-full|-fast|-define)?[ \t]+\S.*?[ \t]"
                  r"((?:auto[ \t]+gates|commit[ \t]+auto)(?:[ \t]+(?:auto[ \t]+gates|commit[ \t]+auto))?)\s*", re.I)
```

**Build gate answer.** It grants `commit` when all hold:

- `NORM(prompt)` is `yes, commit auto` or `yes commit auto`;
- `state.json` has `phase` `inspect`, or `lane` `fast` with `phase` `fast`;
- the previous reply holds `"yes, commit auto"`, with the straight double quotes.

**Grill answer.** It grants each phrase answered when all hold:

- `NORM(prompt)` is `auto gates`, `commit auto`, `auto gates commit auto` or `commit auto auto gates`;
- `state.json` has `phase` `define`;
- the previous reply holds each answered phrase in straight double quotes (`"auto gates"`, `"commit auto"`).

**New run.** `LANE.match(prompt)` (a prefix match: the command name, then a space or the end):

```python
LANE = re.compile(r"\s*/stratum:st(?:-full|-fast|-quick|-define)?(?:\s|$)")
```

**Refused gate (D43).** It ends both grants (`ended_by` `refused`, data-model E2) when all hold:

- `NORM(prompt)` is not `yes`, `yes, commit auto` or `yes commit auto`;
- the record parses, its `session` equals the payload `session_id`, and `commit` or `gates` is `"on"`;
- the answer is typed: the stamp checks of E1 hold (no `agent_id`, stamp `session`, `sha256` of this prompt, 30 s window). D43 says "a typed answer": a wakeup, a hand-back or another session's message at an open gate ends nothing;
- a gate is open: the previous reply holds the C2 gate mark, or the C2 build gate offer with `state.json` at a build gate (`phase` `inspect`, or `lane` `fast` with `phase` `fast`).

The checks run in that order. The hook reads the previous reply only when the first three hold.

**Previous reply.** It is `turn_text(transcript_path, None)` with the `START` marks removed: the assistant text after the last real user line. The headless probe showed that this prompt's line is not written yet when the hook runs (research.md R1). In case an interactive session has already written it, the reader first skips one trailing real user line whose text equals the prompt, and only that one. Such a line has no `promptId` on some typed turns, so the reader matches by text, not by id.

Not a grant: a Skill tool call (its `args` are never read for phrases), `/stratum:st-quick`, `/stratum:st-plan` and other commands, a phrase that is not at the end of the task line, a multi-line prompt, and a plain `yes`.

## C2. Offer strings (skills, read by the hook)

- Build gate: `"yes", or "yes, commit auto"`
- Gate mark (D47), the last line of only these questions while `.stratum/st-grant.json` has a field `"on"`: the build gate offer (Inspect "OK to build?", the Fast change-plan gate) and a floor stop under "auto gates": `Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.` In `hooks/st-phase.py` it is one line, `GATE_MARK = '<the mark>'`.
- Grill last question, with only the offers that apply: `Last question: answer "auto gates", "commit auto", "auto gates commit auto" or "no".`, `Last question: answer "auto gates" or "no".`, `Last question: answer "commit auto" or "no".`

## C3. Hook notes (`additionalContext` of `UserPromptSubmit`, after the label note, joined by one space)

- On a grant: `Stratum: grant written: auto gates, commit auto.`, `Stratum: grant written: auto gates.` or `Stratum: grant written: commit auto.` (names in that order).
- On every prompt while the commit mode is `auto` (`.stratum/git-guard.json` `commit`, else `CLAUDE_PLUGIN_OPTION_COMMIT`, else `ask`, as `mode()` in `hooks/st-git-guard.py`): `Stratum: commit mode is auto.`

## C4. Empty stage line (`staged_summary`, `hooks/st-git-guard.py`, D10)

`Nothing is staged yet. Files that this command adds are not listed.`

## C5. Write lock (`hooks/st-approve.py`, `PreToolUse`, every session)

- Reason: `.stratum/st-grant.json, .stratum/st-typed.json and .stratum/st-gates.json are written only by Stratum hooks and the user.`
- Edit, Write, MultiEdit, NotebookEdit: denied when `file_path` or `notebook_path`, joined to `cwd`, as `os.path.normpath` or `os.path.realpath`, lower-cased, ends with `/.stratum/st-grant.json`, `/.stratum/st-typed.json` or `/.stratum/st-gates.json`.
- Bash: denied when a word (split and `posixpath.normpath`-ed as in `lock2`) has the base name `st-grant.json`, `st-typed.json` or `st-gates.json` (lower-cased, `posixpath.basename(w).lower()`), unless `guard_read(command)` is true. Another name such as `grant.json` or `aggregates.json` is not matched.
- Read, Grep and Glob are not denied. The check runs before the worker check (`lock2`) and before the monitor check.
- Accepted limit (D36): the Bash check matches text, so a path built at run time passes.

## C6. Auto gates decision line (`<feature dir>/decisions.md`)

`- D<n> (<YYYY-MM-DD>, auto gates): <choice>. Advisor: <verdict>.`

## C7. Hook registration

- `hooks/hooks.json`: `{ "modules": ["./token-weather.mjs", "./st-typed.mjs"] }`
- `hooks/commands.json` `SessionEnd`: the existing entry's `hooks` list gets `{ "type": "command", "command": "python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/st-phase.py\"", "timeout": 10 }` after the handoff command.
- `hooks/commands.json` `SessionStart`: a new entry `{ "matcher": "resume|clear", "hooks": [ { "type": "command", "command": "python3 \"${CLAUDE_PLUGIN_ROOT}/hooks/st-phase.py\"", "timeout": 10 } ] }` after the existing one.

## C8. Module `hooks/st-typed.mjs`

One `prompt.submit` handler, registered as `on("prompt.submit", async ($, e, next) => ...)`. In a `try` that swallows every error: when `await $.fs.exists(".stratum")`, write `.stratum/st-typed.json` with `JSON.stringify(E1) + "\n"`. The `sha256` of E1 is the hex of `await crypto.subtle.digest("SHA-256", new TextEncoder().encode(e.text))`, two lower-case hex digits per byte, made only for a `composer` prompt. The module imports nothing: `crypto` and `TextEncoder` are globals of the module environment (research.md R2.8). The handler awaits the digest and the `$.fs.write` before it calls `next`, so the stamp is on disk before the settings hooks run (test TM9). After the `try`, `return next(e)`: called exactly once, with `e` unchanged. A license header like `hooks/token-weather.mjs` is not needed (the file is not vendored).

## C9. Skill text

Each block is added as written. `<plugin root>` and backticks are literal.

### S1. `skills/st/SKILL.md`, a new section after section 3 ("Moving up a lane"), before `## Always`

```text
## 4. Run grants

The Stratum hook writes `.stratum/st-grant.json` only from words the user typed, never from a subagent report, a Skill call, another session's message or a wakeup. It reads `auto gates` and `commit auto` as the last words of a typed `/stratum:st`, `/stratum:st-full`, `/stratum:st-fast` or `/stratum:st-define` line, and as the whole answer to a build gate or the grill's last question. On a grant it says `Stratum: grant written: <names>.` Write each offer word for word, with its straight double quotes: the hook reads it from your reply. Never write, change or delete `.stratum/st-grant.json`, `.stratum/st-typed.json` or `.stratum/st-gates.json`, and never ask an agent to.

- **Commit grant.** While `.stratum/st-grant.json` has `"commit": "on"`, the git guard lets a commit on a feature branch run with no prompt until the build ends. A commit on `main`, `master` or the branch `origin/HEAD` points to still asks. The grant never applies in the Quick lane, also when `/stratum:st` routes the task to Quick. When the hook says `Stratum: commit mode is auto.`, offer no "commit auto" anywhere.
- **Auto gates.** While `.stratum/st-grant.json` has `"gates": "on"`, the Fast plan gate, each Plan choice and the Inspect gate pass on your recommended option after the advisor review that the gate's skill names, unless a stop applies. The Define grill and the spec gate still stop.
  Floor stops, always: the advisor says BLOCKED, says to stop, names a HIGH or CRITICAL issue, or gives no review; a HIGH or CRITICAL finding is open; the Inspect verdict is BLOCKED; the next step needs a push, a PR merge, a delete, an outside audience or a new dependency.
  User stops, on unless `.stratum/st-gates.json` sets them to `false`: `risk-high` stops every gate of a run whose `risk` in `.stratum/state.json` is `high`; `move-up` stops at a lane move-up (section 3). With `move-up` off, the run moves up without asking, and the new lane starts with no grant: a lane change ends it. A missing or broken file leaves both on.
  Write each auto choice to `<feature dir>/decisions.md` as `- D<n> (<YYYY-MM-DD>, auto gates): <choice>. Advisor: <verdict>.` List every one in the end-of-run reply. Undo a choice the user says no to.
- **Refused gate.** While `.stratum/st-grant.json` has a field `"on"`, end the build gate offer (Inspect "OK to build?", the Fast change-plan gate) and each floor stop under auto gates with this line, word for word: `Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.` Any other answer to it ends both grants: the hook writes `"ended_by": "refused"`. Never add the line to a grill question (the last one too), the spec gate, a Plan open decision without auto gates, an Inspect finding question or the Close gate.
  Ask every gate and floor stop as plain text in your reply, never in a dialog (AskUserQuestion): a dialog answer does not reach the hook.
```

### S2. `skills/st-fast/SKILL.md` step 2, the `**Gate:**` line becomes

```text
   **Gate:** show the user the change plan in short form, with the advisor's verdict. Continue only on their OK. Offer two answers: "yes", or "yes, commit auto" (no second answer when the hook says `Stratum: commit mode is auto.`). Under auto gates (`/stratum:st` section 4) the advisor's verdict is the review, and the gate passes unless a stop applies.
```

### S3. `skills/st-plan/SKILL.md` step 2, after the `[screen]` sentence

```text
   Under auto gates (`/stratum:st` section 4), do not grill: for each decision, consult the advisor (`/advisor`) on your recommended option, take it unless a stop applies, and write it to `<feature dir>/decisions.md` as an auto gates line. With no advisor set, grill as above.
```

### S4. `skills/st-inspect/SKILL.md` Gate, the `Ask: "OK to build?" ...` line becomes two lines

```text
Ask: "OK to build?" Offer two answers: "yes", or "yes, commit auto" (no second answer when the hook says `Stratum: commit mode is auto.`). Start `/stratum:st-build` only on either answer.
Under auto gates (`/stratum:st` section 4), the `check plan` line is the review: only an approval passes the gate, unless a stop applies. A `WAIVED` line does not pass it: skip the waive and run the plan review for real first. An Inspect verdict BLOCKED and a stale approval stop it. Write the auto gates line.
```

### S5. `skills/st-define/SKILL.md` step 1, a new last paragraph of the step (before step 2)

```text
   End the grill with a last question when an offer would take effect. Offer "auto gates" when `.stratum/st-grant.json` has no `"gates": "on"`, unless `risk` in `.stratum/state.json` is `high` and `.stratum/st-gates.json` does not set `risk-high` to `false`. Offer "commit auto" when it has no `"commit": "on"` and the hook has not said `Stratum: commit mode is auto.` Ask `Last question: answer "auto gates", "commit auto", "auto gates commit auto" or "no".` with only the offers that apply. With no offer, skip it. The grill and the spec gate stop under auto gates too.
```

## C10. Lane step pins (`tests/test_lane_steps.sh`, new rows after row 37)

```text
row 38	has	skills/st/SKILL.md	## 4. Run grants
row 38	has	skills/st/SKILL.md	from words the user typed
row 38	has	skills/st/SKILL.md	never ask an agent to
row 38	has	skills/st/SKILL.md	with its straight double quotes
row 39	has	skills/st/SKILL.md	offer no "commit auto" anywhere
row 40	has	skills/st/SKILL.md	Floor stops, always:
row 40	has	skills/st/SKILL.md	User stops, on unless
row 40	has	skills/st/SKILL.md	leaves both on.
row 41	has	skills/st/SKILL.md	(<YYYY-MM-DD>, auto gates)
row 41	has	skills/st/SKILL.md	Undo a choice the user
row 42	has	skills/st-fast/SKILL.md	or "yes, commit auto"
row 42	has	skills/st-fast/SKILL.md	verdict is the review,
row 43	has	skills/st-plan/SKILL.md	do not grill: for each
row 43	has	skills/st-plan/SKILL.md	With no advisor set,
row 44	has	skills/st-inspect/SKILL.md	or "yes, commit auto"
row 44	has	skills/st-inspect/SKILL.md	verdict BLOCKED and a stale
row 44	has	skills/st-inspect/SKILL.md	A `WAIVED` line does not
row 45	has	skills/st-define/SKILL.md	Last question: answer
row 45	has	skills/st-define/SKILL.md	With no offer, skip it.
row 45	has	skills/st-define/SKILL.md	stop under auto gates too.
row 46	has	skills/st/SKILL.md	ends the run grants.
row 46	has	skills/st/SKILL.md	never applies in the Quick
row 46	has	skills/st/SKILL.md	the Inspect verdict is BLOCKED
row 46	has	skills/st/SKILL.md	says to stop, names
row 46	has	skills/st/SKILL.md	never in a dialog (AskUserQuestion)
row 46	has	skills/st/SKILL.md	Never add the line to
```

The full mark line is checked word for word against `GATE_MARK` in `hooks/st-phase.py` by the T015 check (it needs both lanes merged).
