# Contract: the record call and the rule file in `hooks/st-approve.py`

The hook already runs before each Bash and Read call (`hooks/commands.json`, PreToolUse). No registration changes.

## The match

New names next to the others at the top of the file:

```python
RECORD_SCRIPT = os.path.join(PLUGIN, "scripts", "st-decisions.py")
RECORD_RULE = os.path.join(PLUGIN, "skills", "st", "record.md")
RECORD_TEXT = r"(?:\w+|'[^']*'(?:\\''[^']*')*)"
RECORD_CALL = re.compile(
    r"python3 (/[\w./+-]+|'/[^']+') (?:"
    rf"add(?: --(?:question|options|recommended|answer|agreed|by|reason) {RECORD_TEXT}| --why)+"
    rf"|reason \w+ --text {RECORD_TEXT})", re.A)
RECORD_NAME = re.compile(r"st-decisions\.py\s+(?:add|reason)\b")
RECORD_REASON = ("Only the main session writes decision records, not a worker and not a subagent. "
                 "Go on with your task without the record.")
```

`record_call(data)` returns one of four values:

| Value | When |
|---|---|
| `"exact"` | The tool is Bash. `tool_input` holds no other key than `command`, `description` and `timeout`. `RECORD_CALL.fullmatch(command)` matches. The real path of the path in it, without its quotes, is `RECORD_SCRIPT` |
| `"call"` | The tool is Bash and it is not exact, but the command text without quotes and backslashes (`strip_quotes`) matches `RECORD_NAME`, as it is or with its line continuations joined (`JOIN`), and it is no plain read (`guard_read`) |
| `"rule"` | The tool is Read, `file_path` is an absolute path that `os.path.normpath` does not change, and its real path is `RECORD_RULE` |
| `None` | Everything else, `setting` too |

- The match is on the whole command text. In single quotes the shell runs nothing, and a word of `\w` has no special character. So no part of an exact call can start a second command, write a file or read a variable.
- The path must be absolute, because the shell can stand in another folder than the hook thinks.
- `run_in_background` and a call with the sandbox turned off are not exact.
- `record_call` never raises: it runs before the locks, and an exception in `main()` ends the hook with no answer. A `tool_input` that is no object, a `command` or `file_path` that is no text, and a path that `os.path.realpath` refuses with `ValueError` (a NUL, a lone surrogate) give `None`. The present checks then go on.
- The rule file is the one file that the start sentence names. Without the allow, the first record of each Manual session causes a permission question, also for an agreed answer (FR-006, D31). No other file of the folder is allowed.
- A path with `..` behind a link can name one file for `os.path.realpath` and another one for the Read tool. So such a path is not the rule file.

## The order in `main()`

The PreToolUse branch starts with these lines, before the lock on the grant file names:

```python
kind = record_call(data)
other = kind and (monitor or data.get("agent_id") or worker_session(cwd, branch=False))
if other and kind != "rule":
    deny(RECORD_REASON)
elif kind == "exact":
    decide("allow", "Stratum decision record")
elif kind == "rule" and not other:
    decide("allow", "Stratum decision record rule")
elif grant_lock(data, cwd):
    deny(GRANT_REASON)
```

The other branches stay as they are. The lines `elif kind == "exact":` and `elif kind == "rule" and not other:` stay word for word, each one time in the file: the control run of `live.py` looks for them.

Only the marks `.stratum/worker` and `.stratum/approve` make a worker here, not a branch name that starts with `worker-`: `worker_session(cwd, branch=True)` skips the name with `branch=False`. Each worker that `st-worker.sh start` or `adopt` sets up has the mark `.stratum/worker`, and a user can give a branch such a name. The start sentence looks at the mark only, too. All other callers still count the name.

| Session | Exact call | The call in another form | Read of the rule file | Other calls |
|---|---|---|---|---|
| Main session | allowed, also when its text names a locked file | as today: the locks, then the permission rules of the user | allowed | as today |
| Worker session, or any call with `agent_id` or from `stratum:st-monitor` | refused | refused | as today | as today |

A deny or ask rule of the user still wins over the `allow` of a hook. The hook answers nothing on PermissionRequest, as today.

## Known limits

- For a worker and a subagent this is a check of the text, as the other locks of this file. A path that is put together at run time gets past it.
- A plain read is a command with only `cat`, `head`, `tail`, `jq`, `grep`, `wc`, `ls`, `stat` or `diff`. Another tool that searches for the words `st-decisions.py add`, or a commit message with these words, is refused in a worker or a subagent.
- A builder of this feature cannot run `add` or `reason` by hand. Use `python3 tests/test_decisions.py`: that command does not match.

## Tests: new rows in `tests/test_approve_hook.py`

New helper `assertAllowed`: exit 0, no stderr, and exactly one JSON object with `hookEventName` `PreToolUse` and `permissionDecision` `allow`. The main session comes from `main_session()`, the workers from `make_worker()` and `make_marker_worker()`.

| ID | Case | Expected | Requirement |
|---|---|---|---|
| RH1 | Main session, exact: a bare path, a path in quotes, `'\''`, a line break in the quotes, `$5`, a backtick and `$(id)` in the quotes, `--why`, the keys `description` and `timeout`, `reason <id> --text '...'`, the script through a link to the plugin folder | allow | FR-007 |
| RH2 | Main session, exact, with `.stratum/typed` and `st-grant.json` in the text | allow | FR-007 |
| RH3 | Main session, each on its own: `&& id`, `; id`, a line break and `id`, `\| cat`, `> /tmp/x`, `< /tmp/x`, `&`, an unquoted `$(id)`, double quotes, `ST_DECISIONS_DIR=/tmp/x` in front, `bash -c '...'`, `python3 -c '...'`, the same call to another script, an unknown flag, `'a''b'`, a `# x` behind it, a relative path, a `~/` path, a line continuation inside `add`, inside the script name and inside `reason`, `setting on` | silent | FR-007, SC-006 |
| RH4 | Main session: the exact call with `.stratum/st-grant.json` in its text and `> .stratum/st-grant.json` behind it | deny with `GRANT_REASON` | FR-007, SC-006 |
| RH5 | Main session, exact, with the key `run_in_background` or `dangerouslyDisableSandbox` | silent | FR-007 |
| RH6 | Both workers, also from a subfolder: the exact `add` and `reason`, `cd x && python3 ... add`, the script name in double quotes, a copy of the script in another folder, a line continuation inside `add`, inside the script name and inside `reason` | deny with `RECORD_REASON` | FR-005 |
| RH7 | Main session with `agent_id`, with `agent_id` and `agent_type` `stratum:st-monitor`, and with that `agent_type` and no `agent_id`: the calls of RH6 | deny with `RECORD_REASON` | FR-005 |
| RH8 | A worker, and a main session with `agent_id`: `cat scripts/st-decisions.py`, `grep -n 'st-decisions.py add' README.md`, `python3 tests/test_decisions.py`, a Read of the script | silent | FR-005 |
| RH9 | Main session: a Write whose content is the exact call, and a Write whose `tool_input` has only the key `command` with the exact call | silent | FR-007 |
| RH10 | PermissionRequest with the exact call | silent | FR-007 |
| RH11 | Main session: a Read of the rule file, also with `offset` and `limit`, and through a link to the plugin folder | allow | FR-006 |
| RH12 | Main session, each on its own: a Read of `skills/st/background.md` and of `skills/st/SKILL.md` of the plugin, of `skills/st/record.md` in another folder, of the rule file with a relative path from the plugin folder, and of `<temp>/link/../st/record.md` with a link to `skills/st` of the plugin; an Edit of the rule file | silent | FR-006, FR-007 |
| RH13 | A Read of the rule file by both workers and by a main session with `agent_id`; and with `agent_type` `stratum:st-monitor` and no `agent_id` | silent; the last one: deny with `MONITOR_REASON`, as today | FR-005 |
| RH14 | A worker's Read of `.stratum/approve/` with a lone surrogate, and with a NUL, in the path; a Bash call of the main session whose `command` is a list that names `.stratum/st-grant.json` | deny with `REASON`; the last one: deny with `GRANT_REASON`, as today | FR-005, FR-007 |
| RH15 | Main session on the branch `worker-pool-fix`, with no mark: the exact call and a Read of the rule file; a Bash write into `.stratum/worker` | allow; the last one: deny with `REASON`, as today | FR-005, FR-006, FR-007 |

Negative controls, run one time by the builder and listed in the report:

| Taken out or changed | Red |
|---|---|
| `match` in place of `fullmatch` | RH3, RH4 |
| The check of the real path of the script | RH3 |
| The check of the keys | RH5 |
| The check of the tool name | RH9 |
| The new lines also on PermissionRequest | RH10 |
| The new lines behind the lock | RH2 |
| `guard_read` | RH8 |
| `worker_session` | RH6, RH13 |
| `data.get("agent_id")` | RH7, RH13 |
| `monitor` | RH7, RH13 |
| Only the file name compared in place of the real path of the rule file | RH12 |
| `not other` | RH13 |
| The `except ValueError`, then the check that `command` is text | RH14 |
| `branch=False` | RH15 |
| The joined text | RH6, RH7 |
| The check with `os.path.normpath` | RH12 |

Put each one back.
