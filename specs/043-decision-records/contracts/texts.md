# Contract: the session texts

Each text here goes into its file word for word. `$plugin` is the variable of the hook, `<plugin root>` stays as written.

## T1. The start sentence, `hooks/st-session-start.sh`

A new variable `record` in the block that sets `label`, empty for a worker:

```bash
label=Orchestrator
[ -f "$project/.stratum/worker" ] && label=Worker
record="Each time the user answers a question in which you marked one option as recommended, in the chat or in a dialog, write one private record before you go on. $plugin/skills/st/record.md says how: read it before the first record, and again after a compaction. When you send your own choice as text to another main session, start it with \"Answer of an agent, not of the user:\". "
{ [ "$label" = Worker ] || [ -f "$top/.stratum/worker" ] || [ -e "$project/.stratum/approve" ] || [ -e "$top/.stratum/approve" ]; } && record=
```

In the one `echo` of the label line, `${record}` stands directly before `Set each Agent call's description`. No second `echo`. The text `${record}` stands one time in the file: the control run of `live.py` looks for it.

`$top` is the top of the checkout, which the hook has already. `st-worker.sh` writes the mark there, so a worker that starts in a subfolder of its worktree gets no sentence. The label of such a session stays as today.

The last sentence is the label rule of FR-003. It stands here too, because a session that only answers others never reads `record.md`.

Measured on 2026-12-31 with an installed path of 59 characters, `.stratum/commit-standard` and the line on missing git rules: the text has 426 characters and ends at character 1,330 of the output.

New checks in `tests/test_session_hooks.sh`:

| ID | Case | Requirement |
|---|---|---|
| CS1 | `[Orchestrator]` session: the whole text of `record` with the real path, one time, in the line that has `begin every reply with the label`. It has the label rule with its two double quotes | FR-003, FR-005, SC-001 |
| CS2 | `.stratum/worker` in a project folder that is in no git repo: the label line comes, and no `record.md`. In a git repo the `$top` test would hide a missing `$label` test | FR-005, SC-001 |
| CS3 | A linked worktree with `.stratum/worker` at its top and links to the main checkout's files, session in a subfolder of it: the label line comes, and no `record.md` | FR-005, SC-001 |
| CS4 | No `.stratum`, and a subfolder of a normal project: no `record.md` | D29 |
| CS5 | The output of SG5 (over 10,000 characters): the whole text of `record` is in the first 2,000 | SC-001 |
| CS6 | `.stratum/approve/` and no `.stratum/worker`, two checks: at the top of a project folder that is in no git repo, and in a subfolder of a linked worktree. The label line comes, and no `record.md`. In a git repo the `$top` test would hide a missing `$project` test | FR-005, SC-001 |

That the start text comes again after a compaction and a resume is checked by the present row SC-005 of `tests/test_session_hooks.sh`.

## T2. New file `skills/st/record.md`

````markdown
# Decision records

The session-start rule sends you here. Stratum keeps one private record of each answer of the user to a recommendation, so that it can learn later when the user goes another way.
Only the main session writes records. In a worker or a subagent, stop here: the call is refused.
`<plugin root>` is the path of this file without `/skills/st/record.md`.

## When

One record for each question that had one option marked as recommended and got an answer, in the chat or in a dialog, in each lane and with no lane. One message that answers three such questions gives three records. An answer that the user changes later, and the answer to a corrected question, is a new record.

No record:

- The question had no recommended option, or it was a permission question of Claude Code.
- You made the choice: an auto gate, or the user said "you decide".
- It is no answer yet: the user asks something back, or a dialog closed with no answer. Answer, ask again, and record the final answer.

## The command

Run it before the work, as a Bash call of its own, on one line, with one space between the parts and nothing joined to it. Only this form runs with no permission question. The record changes nothing in the project, so write it also when a skill changes nothing before the user's OK.

`python3 '<plugin root>/scripts/st-decisions.py' add --question '<question>' --options '<all options>' --recommended '<option>' --answer '<answer>' --agreed yes --by user`

- Put each text in single quotes, and write an apostrophe as `'\''`. Use the full words of the question and of the options, not only a code such as O1.
- Write the value of a secret (a key, a password, a token) as `<redacted>`.
- `--agreed yes`: the user takes the recommended option, also with a small addition. `--agreed no`: the user takes another option, brings an own idea, rejects the recommended option, or takes out or replaces a part of it.
- `--by user`: a message or a dialog answer in this session with no sign of another sender. `--by relay`: it came through another session, an agent or a labelled tool. `--by unsure`: you cannot tell.
- `--reason '<reason>'`, only with `--agreed no`: the answer already says why, in the words of the user. When the user rejects the recommended option and names no other, the words behind the "no" are the reason. A "no" alone is no reason. Never make up a reason.
- `--why`, only with `--agreed no`: this reply has a place for the "why" line, and no other record of this reply has `--why`.

For an agreed answer, say nothing about the record.

## The "why" line

The script prints the id of the record, and `ask` or `do not ask`. Only after `ask`, write this line one time:

`Why not <the recommended option>? A few words are enough, or skip it.`

It is the last line of the reply, or it stands directly above the next work question. Go on with the work in the same reply. Do not wait for the reason, and do not ask for it again.

A reply that ends at a gate or with a question dialog (AskUserQuestion) has no place for the line. A gate: the user agrees a spec, a build or a pull request, a floor stop, the last question of the grill, or a question that permits a push, a pull request, a merge, a release or a delete. You do not know yet how the reply ends: leave `--why` out. The reply ends at a gate or with a question dialog after all, although the script said `ask`: leave the line out.

The next message of the user:

- It gives a reason: first, before a new record, run `python3 '<plugin root>/scripts/st-decisions.py' reason <id> --text '<reason>'`, by the same rules. One reason for several other choices of one message goes to the id of each.
- It has an option code, a yes or a no: that answers the work question. Words about the earlier choice are the reason for that one: add them first. The other words are the reason for the new answer. Ask which question is meant only when you really cannot tell.
- It has only a reason, or only "skip": show the work question again.
- "Skip", "no reason" or another subject is no reason. Write nothing.

The user can give a reason later too, with no question: add it in the same way. When the id is gone from this conversation, look only at the last records of this repo in `~/.claude/stratum/records-*.jsonl`. Claude Code can ask the user before this read.

## Private

The reason goes only into the record. Never write it, also not in other words, into a file of the project, `decisions.md`, a spec, the handoff, a lesson, the quote of a program decision, a commit, a pull request, an issue, or a brief, an answer or any other message to another agent or a worker, unless the user asks for that. To an agent or a worker, send only the choice.
When the reason holds a condition that the work must meet, write the condition into the project as a requirement, in neutral words, with no name of a person or a client.

## Limits

- A line that starts with `fault:`: tell the user in one line, one time in this session, and go on with the work.
- A line that starts with `usage:` or `refused:`: correct the command and run it one more time. There is still no record: tell the user as with `fault:`.
- When you send your own choice as text to another main session, start it with `Answer of an agent, not of the user:`. Not for a word of the user that you pass on, and not for a worker, because it writes no records.
- No record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
````

## T3. Other skill texts

| File | Change |
|---|---|
| `skills/st-grill/SKILL.md`, frontier paragraph | After `picked from the frontier.`: ` One exception: the "why" line of `skills/st/record.md`, when this session follows that file.` |
| `skills/st-grill/SKILL.md`, decision line | `- D13 (Q12): <chosen option and what it means>. Recommended: <recommended option>. Rejected: <the other option>.` The rest of the bullet stays. At its end: ` The user's reason for another choice goes only into the private record of `skills/st/record.md`, never into this file.` |
| `skills/st-design/SKILL.md`, first paragraph | After `Do not write them to a decisions file.`: ` The private record that the session-start rule asks for is no such file.` |
| `skills/st-handoff/SKILL.md`, `## Write it` | A new line above `Write, in plain short sentences, from this session's work:`, with an empty line after it: `Leave out the user's reason from a private record (`skills/st/record.md`), also as the `<why>` of a decision.` |
| `skills/st-define/SKILL.md`, step 1 | After the sentence that ends in `CHANGES` lines counted.`: ` The quote holds only the choice, never the reason: that goes only into the private record (`skills/st/record.md`).` |
| `skills/st-define/SKILL.md`, step 1, the two formats of a program decision (`- P<n>` and `CHANGES P<m>`) | Before `Rejected: <other>.`: `Recommended: <recommended option>. ` |
| `skills/st-worker/SKILL.md`, the line on allowed commands | `git and the `st-review` skill.` becomes `git, the `st-review` skill and the record command of `skills/st/record.md`.` Else this skill forbids the record |
| `skills/st-worker/SKILL.md`, step 6, behind `and never send the answer yourself.` | ` An answer to a recommendation goes to the monitor as the choice only, without the user's reason.` The monitor sends the text word for word, so the reason would get into the worker |
| `skills/st-worker/SKILL.md`, step 8, the user's "no" to a big decision | `with the decision and the user's words in the task file` becomes `with the decision and the user's choice in the task file, never the reason (`skills/st/record.md`)` |
| `skills/st-init/SKILL.md`, step 1 | A new line behind the sentence that writes `.stratum/state.json`: `From now on in this session, read and follow `<plugin root>/skills/st/record.md`: the start text names it only in a session that starts with `.stratum/`.` Else no answer of the session that sets up a project is recorded |

## T4. The setting in `skills/st-model/SKILL.md` and `docs/commands.md`

Description, behind its last sentence: ` Also shows or sets when Stratum stops asking why you went against a recommendation, for you in all repos: \"stop asking me why\".`

Route line, behind the sentence on `reviews`: ` `why` is no agent either: for that first word, or when the user asks to see, stop or start the "why" question, follow only Target `why`.`

New last section:

````markdown
## Target `why`

When the user goes against a recommendation, the session asks one time why. This target shows or sets when that asking stops, for this user in all repos.

- `why` shows it: `python3 '<plugin root>/scripts/st-decisions.py' setting`
- `why on`, `why off`, `why default`, `why days <n>`, `why reasons <n>` and `why skips <n>` set it: the same command with the words after `why` behind it, such as `setting days '5'`, with `<n>` as the user wrote it, in single quotes.

Show the output word for word and stop. Make no commit.
````

`docs/commands.md`, the whole row:

```text
| `st-model <agent> <value>...`, `st-model advisor [<key> <value>]...`, `st-model reviews <n>`, `st-model why [<word> [<n>]]` | Set an agent's model or effort for this project. Plain words work too: "make st-close use opus". With `advisor`: show or set the Codex advisor's mode, model and effort in `.stratum/advisor.json`. With `reviews`: show or set how many reviews one PR may get before `st-pr` asks, in `.stratum/review-limit`. With `why`: show or set when Stratum stops asking why you went against a recommendation, for you in all repos. |
```

## T5. Codex

- `scripts/st-advisor.sh`, second line of the prompt, behind `or other secret files.`: ` Never open ~/.claude/stratum: it holds private records of the user.` The head stays four lines.
- `skills/st-build/advisor.md`, allow list: `except a `.env` file or a key, credential, token or other secret file` becomes `except a `.env` file, a key, credential, token or other secret file, and `~/.claude/stratum` with each file in it (private records of the user)`. The next line, "Never approve", gets ``a read in `~/.claude/stratum` `` behind ``a `.env` file or secret``, because the allow list also has `cat`, `grep` and `find`.

## T6. The floor stops, the same in `skills/st/SKILL.md` and `README.md`

It replaces the present sentence, and it goes to the end of its line in both files:

```text
Floor stops, always: the advisor says BLOCKED, says to stop, names a HIGH or CRITICAL issue, or gives no review; a HIGH or CRITICAL finding is open; the Inspect verdict is BLOCKED; the next step needs a push, a PR merge, a delete, an outside audience, a new dependency, a release (other people can get a new version: publish, tag, deploy), or a change to access (who can sign in, or who can read or change data), secrets (a key, a password, a token) or money (something that charges or pays). No setting turns a floor stop off, also not `risk-high`. No record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
```

`specs/037-goal-loop-batch3/contracts/interfaces.md`, section C9, behind the sentence on S1 and S5: ` The floor stops changed later: see T6 of `specs/043-decision-records/contracts/texts.md`.` The old block stays, because it says what 037 built.

## T7. README, DESIGN and the harness docs

`README.md`, a new bullet behind **Commit grant and auto gates**:

```text
- **Decision records.** Each time you answer a question that had a recommended option, the session writes one private note: the time, the repo, the question, the options, the recommended option, your answer, if you agreed, who answered, if it asked you why, and your reason when you gave one. You see only the tool row of the command. When you go another way, the reply asks one time, in one line, why not the recommended option. You can skip it, and the work does not wait.
  The question stops for good at 30 working days, 60 reasons or 10 skips in a row, counted for you over all repos. The records go on. `/stratum:st-model why` shows the setting and the count. `/stratum:st-model why off` turns the question off and `why on` turns it on. `why days <n>`, `why reasons <n>` and `why skips <n>` change a limit, and `why default` goes back to the defaults.
  The records are in `~/.claude/stratum`: one file `records-<host name>.jsonl` for each machine, and the setting in `why.json`. The folder ignores itself in git, only your account can read it, and no part of Stratum sends it anywhere. Your reason never goes into a project, unless you ask for that.
  To delete the records, run `rm ~/.claude/stratum/records-*.jsonl` on each machine. The count then starts at zero, so the question can come again. When you delete the whole folder, the setting is back at the defaults too, also an `off`.
  Limits: the session writes the note, so it can miss an answer. Keys that a tool sends into the pane count as yours. A session that starts in a subfolder of the project can miss them all. The words also stay in the transcript of Claude Code, like all you type.
```

`DESIGN.md`, a new entry D26 behind D25: what a record is, that the session writes it and a script counts (D11), that `st-approve.py` allows the main session only the exact call and the read of `skills/st/record.md`, and refuses the call for a worker and a subagent (D12, D31), where the folder is and why it is no `.stratum/` file (D13, D14), and that the setting is no plugin option (D15).

`tests/test_pr_loop_rules.sh` gets these rows, all `pin`:

| ID | File | Text |
|---|---|---|
| DR1 | `README.md` | `~/.claude/stratum` with `records-<host name>.jsonl` (two rows) |
| DR2 | `README.md` | `/stratum:st-model why off` |
| DR3 | `README.md` | `rm ~/.claude/stratum/records-*.jsonl` |
| DR4 | `README.md` | `The count then starts at zero` |
| DR5 | `README.md` | `the question, the options, the recommended option, your answer` |
| DR6 | `DESIGN.md` | `scripts/st-decisions.py` |
| DR7 | `docs/harness/model/scripts.c4` | `st-decisions-py` |
| DR8 | `docs/harness/model/data.c4` | `~/.claude/stratum` |
| GT22 | `docs/harness/atlas/data.mjs`, `docs/harness/atlas/SYSTEM.md` | `20 scripts` in place of `19 scripts` |

`README.md`, block Tests: `python3 tests/test_decisions.py` behind `python3 tests/test_approve_hook.py`, and `bash tests/test_decision_rules.sh` behind `bash tests/test_pr_loop_rules.sh`.

Harness model and atlas:

| File | Change |
|---|---|
| `model/scripts.c4` | New element `st-decisions-py`, `path 'scripts/st-decisions.py'`, with a summary of at most 2 sentences and 200 characters. It reads and writes `outside.claude-stratum` and reads `git` (the name of the main checkout) |
| `model/data.c4`, `extend outside` | New element `claude-stratum`, `data '~/.claude/stratum'`. The summary at `data.c4` of the grill decisions gets `the one recommended` |
| `model/hooks.c4` | A new line behind the present one: `hooks.st-approve-py -[passes]-> claude 'allow for the record call and the record rule file in the main session'`. The present label and the summary of `st-approve-py` stay as they are: LT90 and LT88 of `tests/test_pr_loop_rules.sh` pin them, and the summary has its maximum of 200 characters. The label of `st-session-start-sh` to `claude` gets the path of the record rule. The label of `claude` to `skills.st` gets `record.md` |
| `model/skills-core.c4`, `model/skills-tools.c4` | `skills.st -[runs]-> scripts.st-decisions-py 'add and reason'`, `skills.st-model -[runs]-> scripts.st-decisions-py 'setting, alone or with a new value'`. The summary of `st-model` names the "why" setting |
| `docs/harness/README.md` | Only made with `npx -y likec4@1.60.0 export markdown docs/harness` |
| `atlas/data.mjs` | `<code>scripts.st-decisions-py</code>` in the `how` text of structure `H` only, with one sentence there on the record call and the read of the rule file. Counts: files mapped 110 to 111 (two places), scripts 19 to 20 (two places) |
| `atlas/atlas.html`, `atlas/SYSTEM.md` | Only made with the build line of README, section "Harness diagram" |

## Tests: `tests/test_decision_rules.sh`

New file, with the `log`, `has` and `check` helpers of the other rule tests. It takes group names as `tests/test_advisor_config.sh` does: `texts`, `floor`; with none, both. It goes into the `files=` list of `tests/test_pin_unique.sh`, so a pin of a skill file has at most 5 words and stands on one line.

Group `texts`:

| ID | File | Pins | Requirement |
|---|---|---|---|
| DT1 | `skills/st/record.md` | `One record for each question`, `had no recommended option`, `said "you decide"`, `the user asks something back`, `changes nothing in the project` | FR-001, FR-004 |
| DT2 | `skills/st/record.md` | `python3 '<plugin root>/scripts/st-decisions.py' add`, `nothing joined to it`, `an apostrophe as` | FR-007 |
| DT3 | `skills/st/record.md` | `also with a small addition`, `takes out or replaces`, `no sign of another sender`, `through another session, an agent`, `you cannot tell`, `Answer of an agent, not` | FR-003 |
| DT4 | `skills/st/record.md` | `say nothing about the record` | FR-006 |
| DT5 | `skills/st/record.md` | `no other record of this`, `Why not <the recommended option>?`, `It is the last line`, `directly above the next work`, `Go on with the work`, `do not ask for it`, `how the reply ends: leave`, `although the script said` | FR-010, FR-011 |
| DT6 | `skills/st/record.md` | `first, before a new record`, `the value of a secret`, `answer already says why`, `Never make up a reason`, `A "no" alone is no`, `goes to the id of`, `Words about the earlier choice`, `last records of this repo` | FR-012 |
| DT7 | `skills/st/record.md` | `also not in other words`, `requirement, in neutral words`, `send only the choice` | FR-020 |
| DT8 | `skills/st/record.md` | ``starts with `fault:```, `run it one more time`, `lifts a stop, a gate` | FR-009, FR-024 |
| DT9 | `skills/st-grill/SKILL.md` | `Recommended: <recommended option>. Rejected:`, `One exception: the "why" line`, `never into this file` | FR-008, FR-010, FR-020 |
| DT10 | `skills/st-design/SKILL.md` | `is no such file` | FR-001 |
| DT11 | `skills/st-handoff/SKILL.md` | `reason from a private record` | FR-020 |
| DT12 | `skills/st-define/SKILL.md` | `quote holds only the choice`, ``<recommended option>. Rejected: <other>.`, with``, ``<recommended option>. Rejected: <other>.`, and`` | FR-008, FR-020 |
| DT13 | `skills/st-worker/SKILL.md` | `user's choice in the task`, ``never the reason (`skills/st/record.md`)``, `goes to the monitor as`, `and the record command of` | FR-020 |
| DT14 | `skills/st-init/SKILL.md` | ``follow `<plugin root>/skills/st/record.md` ``, `only in a session that` | FR-001 |

Group `floor`:

| ID | Case | Requirement |
|---|---|---|
| FS1 | `grep -o 'Floor stops, always: .*'` gives one line in `skills/st/SKILL.md` and one in `README.md`, and both are equal | FR-025 |
| FS2 | That line has the words release, access, secrets and money, `also not `risk-high``, and `No record, no rule and no question lifts` | FR-023, FR-024 |
| FS3 | Control: for each of the four words, the same check of FS1 and FS2 is red on a copy of the two lines with the word taken out of the skill, out of the README, and out of both | SC-007 |

The `floor` rows log no pin, because they compare whole lines.

Other tests that change with the texts:

| File | Change | Requirement |
|---|---|---|
| `tests/test_advisor_config.sh` | The row D2 is the row of T4. Group `skill`, rows K4, pins ``## Target `why` ``, `st-decisions.py' setting`, `setting days '5'` and ``follow only Target `why` `` | FR-017 |
| `tests/test_upstream_text_yaml.py` | The description of `st-model` of T4 | FR-017 |
| `tests/test_advisor.sh` | Line 2 of `head.expected` and the row "FR-013 prompt rules" have the prompt line of T5 | FR-018 |
| `tests/test_advisor_rules.sh` | Block A19 gets the item `` `~/.claude/stratum` `` | FR-018 |
