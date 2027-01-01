# Data model: decision records

All files are in the private folder (`contracts/decisions-script.md`, "The folder"). Nothing is stored that can be counted.

## Files

| File | Writer | Reader | Content |
|---|---|---|---|
| `records-<host name>.jsonl` | Only the machine with that name, append only | Each machine | `Record` and `ReasonLine`, one JSON object on a line, with a line break in front of each |
| `why.json` | `setting` | `add`, `setting` | One `Setting` |
| `.gitignore` | The first write | git | `*` |

The host name is `os.uname().nodename`. The script takes each file that matches `records-*.jsonl`.

## Record

One answer of one person to one recommendation. It is never changed. The user changes the answer later: a new record, with no link (D30).

| Field | Type | Rule |
|---|---|---|
| `id` | text | 12 lower-case hex characters, random. The key over all files |
| `time` | text | Local time in ISO 8601 with offset. Characters 1 to 10 are the local day |
| `repo` | text | Folder name of the main checkout, also from a linked worktree. No path |
| `question` | text | Not empty. Full words |
| `options` | text | Not empty. All options in one text |
| `recommended` | text | Not empty. One option |
| `answer` | text | Not empty |
| `agreed` | true or false | True: the user took the recommended option, also with a small addition (D19) |
| `by` | text | `user`, `relay` or `unsure` |
| `asked` | true or false | True only when the script told the session to write the "why" line |
| `reason` | text | Empty when there is none. A secret value in any text is `<redacted>`: the session does that, the script does not check it |

## ReasonLine

A reason that comes after its record.

| Field | Type | Rule |
|---|---|---|
| `id` | text | The `id` of a record that is in one of the files |
| `reason` | text | Not empty |

A reason belongs to its record from any file. So a copy of a file that has the reason wins over a copy that has not.

## Setting

| Field | Type | Default | Rule |
|---|---|---|---|
| `asking` | true or false | true | |
| `days` | whole number | 30 | 1 or more. At most 9 digits when it is set with the command |
| `reasons` | whole number | 60 | the same |
| `skips` | whole number | 10 | the same |

A missing file or a missing field gives the default. A file that is no JSON object, or a field that breaks its rule, makes the whole setting unreadable: no "why" question, and only `setting default` changes it (D25).

## Count

Worked out from the records each time (`contracts/decisions-script.md`, "How it writes and reads"): earlier working days, reasons, longest row of skips.

## What happens to one override

| State | How it comes | Counts as |
|---|---|---|
| Not asked | `asked` false, no reason | nothing |
| Open or skipped | `asked` true, no reason. The script cannot tell the two apart | a skip |
| With a reason | `reason` in the record, or a `ReasonLine` | a reason, and it ends the row of skips |

Each state can go to "With a reason" at any time. No state goes back.
