# Research: records of the user's decisions

2026-12-31, Claude Code 2.1.358, Python 3.14.10. The choices of the feature are in `decisions.md` (D1 to D38). This file has only what the plan adds.

## Facts that the plan rests on

| ID | Fact | Where |
|---|---|---|
| F1 | A `claude -p` session in default mode refuses a script call that no rule allows. With `allow` from a PreToolUse hook it runs. In auto mode it runs both ways | Measured with throwaway plugins |
| F2 | An environment variable of the `claude` process reaches a script that the session starts with Bash. Plugin options and `CLAUDE_PLUGIN_ROOT` do not | Measured; Claude Code docs, plugins reference |
| F3 | Text in single quotes with an apostrophe written as `'\''`, `$5` and a backtick arrives unchanged | Measured |
| F4 | The hook input of a Bash call has `agent_id` for a subagent, and none in the main session | Measured |
| F5 | For the answers of hooks and rules: deny wins over ask, ask wins over allow. Deny and ask rules are checked also after an `allow` | Claude Code docs, hooks |
| F6 | An output of the start hook over 10,000 characters reaches Claude only with its first 2,000 | Claude Code docs, hooks |
| F7 | `grant_lock` refuses a Bash command that names `st-grant.json` or `.stratum/typed`, also when the name is in quoted text | `hooks/st-approve.py`, `grant_lock` |
| F8 | The start hook has the top of the checkout in `top`. `st-worker.sh` writes `.stratum/worker` at the top of the worktree | `hooks/st-session-start.sh`, `scripts/st-worker.sh` |
| F9 | A few words typed after a build gate or a floor stop end the run grants | `hooks/st-phase.py`, the branch with `GATE_MARK` |
| F10 | Before this feature the floor stop sentence was the same in the skill and in the README, and no test compared them. Now `tests/test_decision_rules.sh`, group `floor`, does | `skills/st/SKILL.md`, `README.md`, `tests/test_lane_steps.sh` |
| F11 | A `claude -p` session has no question dialog | Saved start records of earlier live runs |
| F12 | In default mode, a Read of a plugin file outside the project is refused when nothing allows it. With `allow` from a PreToolUse hook for exactly that file it runs, and another file of the same folder is still refused. In auto mode it runs with no hook | Measured with a throwaway plugin |

## Decisions

### R1. The allow stands before the lock on the file names

- **Decision**: `main()` in `hooks/st-approve.py` looks for the record call first. Exact and in the main session: allow. The same lines allow the main session to read the rule file `skills/st/record.md` of this plugin, and no other file (D31).
- **Rationale**: a question of the user can name a locked file (F7), and FR-007 lifts that lock for this one form. A full match of single-quoted text cannot write a file, so the lock protects nothing there. Without the allow for the rule file, the first record of each Manual session causes a question, also for an agreed answer (F12, FR-006).
- **Alternatives**: a file with the text as argument (two tool calls for each record, and the text on disk outside the private folder). A second hook file (`tests/test_approve_hook.py` pins exactly one hook on that matcher). For the rule file: the whole rule in the start text (D26).

### R2. The hook refuses the call for workers and subagents, the script does not

- **Decision**: only the hook looks at the session.
- **Rationale**: the script cannot see if a subagent calls it. The hook sees both (F4).
- **Alternatives**: a second check in the script with `st-approve.py --worker`. It covers only half and doubles the rule.

### R3. The line break stands in front of each line

- **Decision**: one `os.write` with a line break, then the JSON object.
- **Rationale**: a line that a crash cut has no line break at its end. With the break in front, the next record is whole without a look at the last byte, and two sessions need no lock.
- **Alternatives**: read the last byte and add a break when it is missing. Two steps, with a gap between them.

### R4. A random id

- **Decision**: 12 hex characters from `secrets`.
- **Rationale**: two machines write without contact. The id must fit the word form of the hook match.
- **Alternatives**: a number (two machines give the same one). The time (two sessions can give the same one).

### R5. No variable for the record folder

- **Decision**: the folder is always `~/.claude/stratum` of the home folder. No variable of the script moves it. A test gives the script its own `HOME`. A live check sets `HOME` only for the Bash calls of its session, with an env file of Claude Code (`CLAUDE_ENV_FILE`), because the login needs the real home folder.
- **Rationale**: a variable can come from the settings file of a project. Then the private records can land in that project (FR-020, SC-003). The script had such a variable, `ST_DECISIONS_DIR`, for tests and live checks. Three reviews found a way into a project with it: first with no rule for its value, then with each of two narrower rules. Nothing needs it.
- **Alternatives**: the variable for each folder (it can name the project itself). Only a folder below the temporary folder (a project can lie there). Only a folder with a fixed name directly in the temporary folder (a project can have that name). A flag of the script (it would be in the allowed form of the call).

### R6. The start hook looks at the top of the checkout

- **Decision**: no sentence when `.stratum/worker` or `.stratum/approve` is in the project folder or at the top of its checkout.
- **Rationale**: F8. The spec defines a worker by its mark, and the hook has `top` already. The record hook takes `.stratum/approve` as a worker mark too (D34), so a session with only that mark is not told to run a call that is then refused.
- **Alternatives**: `python3 hooks/st-approve.py --worker`. One more Python start at each session start, and it also counts a branch name that starts with `worker-`, which D34 leaves out.

### R7. Not sure how the reply ends: no `--why`

- **Decision**: `record.md` tells the session to leave `--why` out when it does not know yet if the reply ends at a gate.
- **Rationale**: the record is written before the work, so the session must say early if the line will come. A line that is promised and not written counts as a skip that never was (FR-011). A line that does not come costs one reason (D22 accepts that).
- **Alternatives**: write the record at the end of the reply. A reply that is stopped before its end then loses the record.

### R8. One new test file for the skill texts

- **Decision**: `tests/test_decision_rules.sh` with the groups `texts` and `floor`.
- **Rationale**: a build task must run each test file that reads its skill. With the pins in `tests/test_lane_steps.sh`, four build tasks would share one red file and could not run at the same time.
- **Alternatives**: rows in the present files.

### R9. The contract of spec 037 gets a note

- **Decision**: one sentence that names the new text.
- **Rationale**: that block already differs from the skill, because spec 042 changed the commit grant after it. A new copy would go out of date again.
- **Alternatives**: the new text there too.

### R10. The four words get their meaning in brackets

- **Decision**: the floor stop sentence explains release, access, secrets and money with the words of the spec.
- **Rationale**: "a change to access" alone can mean a file permission or a route. The agent reads only this sentence, not the spec.
- **Alternatives**: the bare words. Shorter, and each session guesses.

## Not measured

- The exact match of `contracts/record-hook.md` and the script were not run before the build. An earlier trial of the same kind of full match, on a copy of the hook, allowed the plain, apostrophe and line break forms, and stayed silent for nine other forms. RH1 to RH15 and DS1 to DS26 check the real ones.
- Plan mode of Claude Code: it is not known if the record call runs there with no question.
- How often a session keeps to the one-line form of the call by itself. L1 to L15 show it: a call in another form is refused there, and the record is missing.
