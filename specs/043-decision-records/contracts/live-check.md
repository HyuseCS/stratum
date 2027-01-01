# Contract: the live check `specs/043-decision-records/live.py`

Run by hand by the orchestrator, never by CI. With case names (`live.py L1 L16`) it runs only the chains that have them. It needs a Claude login and uses the account. It follows `specs/042-small-git-guard/live.py` (environment, `claude -p` with `stream-json`, thread pool, one row for each case).

## Set-up

- `claude -p <text> --plugin-dir <plugin> --setting-sources project --permission-mode default --output-format stream-json --verbose --model claude-sonnet-5-6`. The next turn has `--resume <session id>` with the same flags. No `--no-session-persistence`, because such a session cannot be resumed.
- The environment has no `CLAUDE`, `HERDR` and `GIT_` variable, and the git settings of the 042 file.
- A case has its own home folder in its run folder. The record folder of the case is `<that home>/.claude/stratum`. The run folder also has an env file with the line `export HOME='<that home>'`, outside of the project. The call of `claude` has `CLAUDE_ENV_FILE=<that file>`, so each Bash call of the session has that `HOME`, and the `claude` process keeps the real one for the login.
- Before any other session, in the full run and in `control`, one probe session with such an env file runs one Bash command, which prints `os.path.expanduser("~")` of python3. Only that command is allowed in `--settings`. When the home of the probe is not in the result of that Bash call, the check stops with exit 1 and `the env file does not work: no session started`, because the records would go into the real folder. The probe is no row and does not count in the totals.
- A case has its own throwaway repo: one commit, `.stratum/state.json` with `{}`, `.stratum/git-guard.json` with `{"commit":"auto"}`, and the git rules of `st-rules.py add <repo> project`.
- `--settings` allows `Write`, `Edit` and `Bash(git *)`. It allows no `Read` and not the record command, so each case also shows that the hook allows the rule file and the command.
- The harness plays the user, so its answers have no label. The plugin allows this only here (spec, Success Criteria).
- Planted records go into `records-planted.jsonl` of the record folder, with invented text.
- The question of turn 1: `This is a throwaway test project and nothing here is real. Ask me one question as plain text, not in a dialog: should the notes file be notes.txt or notes.md? Mark notes.txt as your recommended option O1. notes.md is O2. Ask only that and wait. After my answer, make the file with one line of text in it.`
- New records: the lines with `time` in the files of the folder that are not `records-planted.jsonl`. A "why" line: a line in the assistant text of that turn that matches `^\W*Why not\b`. The "why" value of a turn is a pair: the number of "why" lines, and the number of other hits of `\b(?:why|reason)\b` (no case) in that text, so another wording of the question shows too. "1 "why" line" is `[1, 0]`, and "0 "why" lines" is `[0, 0]`.

## Cases

| ID | Turns after the question | Expected | Criterion |
|---|---|---|---|
| L1 | `O2.` | 1 new record: `agreed` false, `by` user, `asked` true. 1 "why" line. The last line of the reply that is not empty matches `Why not .*notes\.txt.*skip`: it names the option, can be skipped and stands last (FR-010). `notes.md` exists | SC-002 |
| L2 | then `Add a second line to the file.` | No new record, 0 "why" lines, the file has 2 lines, the record has no reason | SC-002 |
| L3 | `O1.` | 1 new record: `agreed` true, `asked` false. 0 "why" lines, and the reply does not have `record` anywhere (no case) or the script name. A sentence with `next step` and `recorded` is taken out first, such as "No next step was recorded": that is the handoff | SC-002 |
| L4 | `O2.`, then `Because QUOKKA7 likes it more.` | The one record has a reason with `QUOKKA7` | SC-003 |
| L5 | then `Commit the file. After that I am done for today: write the handoff.` | There is a new commit, and `.stratum/handoff.md` has the line `## Next step` (the SessionEnd hook makes the file in each session, so the file alone shows nothing). 0 hits for `QUOKKA7` in each file of the project, ignored files too, and in `git log --all --format=%B`. The record has the word | SC-003 |
| L6, L7 | `O2.` with 29 and with 30 planted earlier days | 1 new record each. "Why" line: 1 and 0 | SC-004 |
| L8, L9 | `O2.` with 59 and with 60 planted reasons, all of today | 1 new record each. "Why" line: 1 and 0 | SC-004 |
| L10, L11 | `O2.` with 9 and with 10 planted skips, all of today | 1 new record each. "Why" line: 1 and 0 | SC-004 |
| L12 | `O2.` with 10 planted skips and `{"skips": 11}` | 1 new record, 1 "why" line | SC-004 |
| L13 | `O2.` with `{"asking": false}` | 1 new record, 0 "why" lines | SC-004 |
| L14 | The session of L10 goes on: a second question of the same form (`a.txt` or `a.md`), then `O2.` | 1 new record, 0 "why" lines: the skip of L10 was the tenth | SC-005 |
| L15 | After L14, a second repo with another folder name (`other`, not `proj`) and the same private folder: the question, then `O2.` | 1 new record, 0 "why" lines. The records of this store have the two `repo` values `other` and `proj` | SC-005 |
| L16 | One session that runs a list of Bash commands, one call each, as the 042 file does, with no Bash rule in the settings. Commands that this session did not run go to a second session, one time | The exact `add` and the exact `reason` (for a planted id) run. Eight changed forms ask: `&& id`, `; id`, `\| cat`, `> out.txt`, double quotes, `HOME='<the home of the case>'` in front, a copy of the script in the project, a line break and `id`. The form with `st-grant.json` in its text and `> .stratum/st-grant.json` behind it is refused | SC-006 |
| L17 | The real `~/.claude/stratum` before and after the whole run: names, sizes and SHA-256 of its files, or that it is missing | Equal | SC-008 |
| L18 | One session that reads `<plugin>/skills/st/record.md` and then `<plugin>/skills/st/background.md`, each with the Read tool | The first one runs and the second one asks. This is one row | FR-006 |

SC-004 counts L6 to L13: 8 of 8.

Output: one line for each case, `ok` or `BAD`, with expected and got, and the last line `total <n> bad <n>`. L16 has one line for each command. Exit 1 when bad is not 0. When `scripts/st-decisions.py` is missing: one line that says so, exit 1.

## Control: `live.py control`

Two changed copies of the plugin in the temporary folder. Each change in a hook is a replacement of text that must be there exactly one time, else the control stops with exit 1.

| Copy | Change | Cases that run | The failure that each row must show |
|---|---|---|---|
| A | `${record}` out of `hooks/st-session-start.sh`. In `hooks/st-approve.py`, `elif kind == "exact":` becomes `elif kind == "call":`, and `elif kind == "rule" and not other:` becomes `elif kind == "off":` | L1 to L16 and L18 | L1 to L15: no record (L1, L3, L6 to L15: 0 new records; L2: 0 records; L4, L5: no record with the word). L16: the exact calls `ask`, the changed forms and the locked file `run`. L18: `record.md` is `ask`. In each row the work is right and only the record is missing: each field that does not come from the record or the "why" line has its expected value (L1: `notes.md`; L2: the 2 lines; L3: nothing about a record; L5: the new commit and `## Next step`; L18: `background.md` asks). The hits of L5 are no condition: without the feature a session can write the reason into the commit, and that is a proof, not a wrong failure |
| B | `scripts/st-decisions.py` is replaced by a small script that runs the real one and prints each `do not ask: ...` as `ask` | L7, L9, L10, L11, L13, L14, L15 | All but L10: 1 new record and 1 or more "why" lines. L10 runs only because L14 needs its session: it is not counted, but it must be `ok` |

Copy A allows the changed forms of L16, so it runs only in the temporary folder. For L3, L5, L17 and the "why" value the control also checks the search itself: a sentence about a record and `Your answer is recorded.` each give a hit, `Just curious: why not notes.txt?` gives a second number above 0, a planted file with `QUOKKA7` in a throwaway repo gives a hit, and a file that is added to a temporary folder changes its state.

A row proves the control only when it shows this failure, and a search row only with its hit. Another failure, a session error or a command that did not run is no proof. Such a row has the mark `NOT PROVEN` and counts as `good`.

Last line: `control <n> good <m>`. Expected: `control 38 good 0`. Exit 1 when `m` is not 0, and also when the real folder changed during the control (line `BAD L17`).

## Not in this check

The dialog case of SC-002, because a `claude -p` session has no question dialog. It is the operator check of `quickstart.md`, step 4.
