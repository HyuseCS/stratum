# Contract: `scripts/st-decisions.py`

Python 3 standard library, one file, as `scripts/st-rules.py`. It is the only code that writes the private folder and the only code that counts. The fields are in `data-model.md`.

## The folder

- `~/.claude/stratum`, from the home folder. `CLAUDE_CONFIG_DIR` does not move it (D13).
- No variable of its own moves the folder (research.md R5). Tests and live checks give the script another `HOME`.
- The folder itself must not be a symbolic link. Such a link is a fault, before anything is made or changed: else the script would put its `.gitignore`, its mode and the records into another folder. Only the last part of the path counts: a `~/.claude` that is a link is allowed (D39).
- Each write then makes sure of three things, in this order: the folder is there, it has a `.gitignore` with the one line `*`, and its mode is 0700, also when it was wider. A `.gitignore` with other content, or one that is a symbolic link, is a fault: the script changes nothing there. Git does not follow such a link, so the script opens the file with `O_NOFOLLOW`. So it never writes into a folder that git can take, such as the top of a project.
- `.gitignore` and `why.json` are written to a temporary file in the folder and moved into place with `os.replace`. So no session sees half a file, and a write that failed leaves no `.gitignore` that stops the next one. The temporary file goes away on a failure.
- The record file of this machine and `why.json` get mode 0600, also when they were wider. A record file of this machine that is a symbolic link is a fault: the script opens it with `O_NOFOLLOW`, so no record and no mode goes to another file.
- A command that only shows writes nothing and makes no folder.

## Commands

```text
st-decisions.py add --question <text> --options <text> --recommended <text> --answer <text> --agreed yes|no --by user|relay|unsure [--reason <text>] [--why]
st-decisions.py reason <id> --text <text>
st-decisions.py setting [on|off|default|days <n>|reasons <n>|skips <n>]
```

A flag takes the next word as its value, also when that word starts with `-`. Each flag comes at most one time, in any order. A value with only spaces counts as empty. Anything else prints these three lines on stderr with `usage: ` in front, exit 2, and writes nothing: an unknown word or flag, a flag without a value, a needed value that is empty, another word for `--agreed` or `--by`.

### `add`

1. It reads the setting, for each answer. Then it goes through the causes of the table below from top to bottom and stops at the first one that holds. Only the last two causes need the records: it reads and counts them only when no other cause holds, without the new record. The "why" line must come only when no cause holds.
2. It writes one record, with that answer in `asked`.
3. It prints one line:

```text
<id> ask
<id> do not ask: <cause>
```

`<cause>` is the first of these that holds:

| Cause | Text |
|---|---|
| `--agreed yes` | `the user agreed` |
| `--by relay` or `unsure` | `it is not sure that the user answered` |
| A reason is given | `the reason is there` |
| No `--why` | `this reply has no place for the line` |
| The setting cannot be read | `the setting file cannot be read` |
| Off | `the asking is off` |
| A limit is reached | `<count> <name>, the limit is <n>`, for each reached limit, with `; ` between them. Only when each record file can be opened |
| A record file cannot be opened | `the records cannot be read` |

The names are `working days`, `reasons` and `skips in a row`.

A record file or a setting file that cannot be read never stops the record: it is written, and the exit code is 0 (FR-009). Then a second line comes, for the setting file with each answer, also an agreed one, and for a record file with the last cause of the table:

```text
fault: the setting file <path> cannot be read. No "why" question comes until it is repaired: /stratum:st-model why default
fault: a record file in <folder> cannot be read. No "why" question comes until it is repaired
```

### `reason`

It adds the reason to the record with this id and prints `<id> has the reason`. The record can be in the file of another machine: the new line goes into the file of this machine, so each file has one writer. An id that no record has: `refused: there is no record <id>` on stderr, exit 2, nothing written.

### `setting`

With no word it shows the setting. With a word it changes the setting and then shows it.

```text
asking: on
working days: 12 of 30
reasons: 4 of 60
skips in a row: 10 of 10
stopped: 10 skips in a row, the limit is 10. A higher number starts the asking again.
folder: <path>
```

- One `stopped:` line for each reached limit, also after `on` and when the asking is off. No line when none is reached.
- `default` goes back to on, 30, 60 and 10. It also repairs a file that cannot be read.
- `<n>` that is not `[1-9][0-9]{0,8}` in ASCII digits: `refused: <n> is not a whole number of 1 or more. Nothing changed.` on stderr, exit 2.
- The file cannot be read: each word other than `default`, and no word too, prints the `fault:` line above on stderr, exit 1, no change.
- It reads the records before it changes the setting. So a fault there changes nothing.

### Fault

The folder is a link, it cannot be made or written, its `.gitignore` is another one or a link, the disk is full, the record file of this machine is a link or cannot be opened for writing, or, for `reason` and `setting`, a record file cannot be opened for reading: exit 1 and one line on stderr, with no traceback:

```text
fault: nothing was written in <folder>: <what the system says>
```

## How it writes and reads

- One append is one `os.write` on a descriptor opened with `O_APPEND`. The bytes start with a line break and end with the JSON object. So two sessions cannot mix their lines, and a line that was cut by a crash cannot swallow the next one. A short write counts as a fault.
- It lists the folder with `os.listdir`. A folder that does not exist has no records. Each other error is a fault, so DS20 gives `fault:` and not `refused:`.
- It reads each `records-*.jsonl` of the folder, so also the files of other machines and the copies that a file sync makes. It skips each line that it cannot use: bytes that are no UTF-8, no JSON, no object, an id that is missing or no text, a time that is no text, that cannot be read or that has no offset, a time with a `by` that is missing or no text. So such a line never takes the place of a good record with the same id. It joins by id. A reason in any file belongs to the record. Two reasons for one record count as one: the script only notes that the record has a reason.
- **Working days**: the different local days of the records with `by` `user`, without today and later days. The local day is the first 10 characters of `time`.
- **Reasons**: the records with `by` `user` that have a reason.
- **Skips**: all records with `by` `user` in the order of their real time. `asked` with no reason adds 1. A reason sets the row to 0. Every other record changes nothing. The longest row counts, not the last one.
- `repo` is the name of the folder that holds the common `.git` folder, so a linked worktree gives the name of the main checkout. With another name than `.git` for the common folder (a submodule, a bare repo) it is the name of that folder. With no git repo it is the name of the current folder.

## Known limits

- The count and the append are two steps. So two sessions that answer at the same moment can both get `ask` at the last place of a limit: one question too many.
- Two machines whose clocks show different dates can differ by one working day. So the one that is still on day 30 can ask.
- The home folder is what `HOME` says, as for each other program. When the user trusts a project whose settings change `HOME`, the records go to that home folder. Tried on 2026-12-31: with such a `HOME`, Python runs a `usercustomize.py` of that project before the first line of this script. So no check in this script can be the wall against it.

## Tests: `tests/test_decisions.py`

Each test runs the script as a process with its own `HOME`, so the folder is `<HOME>/.claude/stratum`. The setup of each test first checks that this `HOME` lies in the temporary box of the test. So no test can reach the real folder. The environment also has `ST_DECISIONS_DIR` with another folder, so a test goes red when that variable comes back (D37). Planted records go into a file with another machine name.

| ID | Case | Requirement |
|---|---|---|
| DS1 | `add` writes one line with each field of `Record`. `time` has an offset, and its first 10 characters are the local day. `repo` is the main folder name in a linked worktree, and the folder name with no git repo | FR-002 |
| DS2 | An override with `--by user --why`: `<id> ask`, `asked` is true | FR-010, FR-016 |
| DS3 | One row for each cause of the table (the last one is in DS26): the text, `asked` is false, the record is written | FR-006, FR-011 |
| DS4 | 29 earlier days, 59 reasons, 9 skips: `ask`. 30, 60 and 10: `do not ask` with that limit. The record is written in all six | FR-013, FR-015, FR-016 |
| DS5 | Today is no earlier day. A day, a reason and a skip of `relay` or `unsure` count for nothing. The days also count with the asking off. In the zones UTC+14 and UTC-12, a record of local today and one of local yesterday give 1 working day: at each hour at least one of the zones has another date than UTC | FR-013 |
| DS6 | Skips over two files whose times have different offsets are counted in real order. An agreed record, a `relay` record and a record that was not asked, each between two skips, neither end nor add. A reason ends the row. The longest row counts when a shorter one comes after it | FR-013, FR-014 |
| DS7 | Each of the three numbers, set 1 higher at its reached limit: `ask` again. Set to the present count: `do not ask` | FR-017, SC-004 |
| DS8 | `reason` joins the record. Two reasons for one record count as one reason. An unknown id and an empty text are refused, and the files stay the same. For an id in the file of another machine, the line goes into the file of this machine and the other file keeps its bytes | FR-012, FR-018 |
| DS9 | A late reason in the middle of a row of 10 skips: the next override gives `ask` | FR-015 |
| DS10 | The files of two machines add up. A copy of a file counts each record one time. When only one copy has the reason, the reason counts, in both name orders | FR-014 |
| DS11 | Broken lines are skipped, and the other records count: half a line, a number, a list, an object with no id, an id that is a list, a time that is a number, a time that is no time, a time with no offset next to times with one, and bytes that are no UTF-8. Each kind alone, and then all. A line with no `by`, or with a number as `by`, in a file with a later name than the file of the good record with the same id and time: the good record still counts | FR-014 |
| DS12 | The file ends in half a line with no line break: the next `add` is a whole line and counts | FR-001 |
| DS13 | 40 `add` calls at the same time, with no folder at the start: 40 times exit 0, and 40 records that can be read | FR-001 |
| DS14 | Text with an apostrophe, double quotes, `$HOME`, `$(id)`, a backtick, a line break, `.stratum/typed`, a letter that is not ASCII, and a value that starts with `-`: the same text comes back | FR-012 |
| DS15 | `setting` with no file: on, the defaults, zeros, the folder. Nothing is made | FR-017 |
| DS16 | `on`, `off`, `days`, `reasons`, `skips` and `default` change only their part. `default` after `off` is on | FR-017 |
| DS17 | `0`, `-1`, `1.5`, `x`, an empty word and a digit that is not ASCII are refused, and `why.json` keeps its bytes | FR-017 |
| DS18 | Each reached limit has its `stopped:` line, on show and after `on` | FR-017 |
| DS19 | `why.json` is `{`, `[]`, `{"asking": "no"}`, `{"days": 0}` or `{"days": true}`: `add` writes the record, prints `do not ask` and the `fault:` line, also for an agreed answer. Each word but `default` is refused with no change. `default` repairs it. A `why.json` with mode 000: the same for `add` with an override, and `default` repairs it. Skipped when the test runs as root | FR-009 |
| DS20 | The path of the folder goes through a file: exit 1, one line that starts with `fault: nothing was written in <folder>: `, no traceback, for `add`, `reason` and a change of the setting. A first `add` with a file size limit of 0 (`RLIMIT_FSIZE`) and no folder: the same, and no temporary file stays. The next `add` with no limit writes its record. An `add` with a limit of 50 bytes over the present size of the record file: the same fault, and the cut record does not count. The record file of this machine is a link: the same fault, and the file behind the link keeps its bytes and its mode. The folder itself is a link to a folder with mode 755 and one record file: `the folder is a link` as the fault for `add`, `reason` and a change of the setting, and the other folder keeps its names, its bytes and its mode. `~/.claude` is a link to another folder: `add` works | FR-009, FR-018, FR-020 |
| DS21 | With umask 022: folder 700, files 600. The same after the folder was 755 and the files 644 | FR-018 |
| DS22 | `HOME` is a git checkout and holds the folder: `git status --porcelain --untracked-files=all` and `git add .` name 0 files of it. The folder already has a `.gitignore` with other content: `fault:`, exit 1, no new file, and that file keeps its bytes. The same for a `.gitignore` that is a link to a file with `*`: the link stays | FR-019, SC-008 |
| DS23 | The folder is `<HOME>/.claude/stratum`, `setting` names it, and a set `CLAUDE_CONFIG_DIR` stays empty. One test with DS24 | FR-014 |
| DS24 | After a run of each command, each new file lies in `<HOME>/.claude/stratum`, and nothing else is new in `HOME`, in `CLAUDE_CONFIG_DIR` and in the current folder. One test with DS23 | FR-020, FR-021, SC-003, SC-008 |
| DS25 | Each wrong call of "Commands": exit 2, the usage text, no file | FR-016 |
| DS26 | A planted record file of another machine has mode 000. An override with `--by user --why`: exit 0, `do not ask: the records cannot be read` and its `fault:` line, `asked` is false, the record is written. `reason` and `setting off`: `fault:`, exit 1, no change. Skipped when the test runs as root | FR-001, FR-009 |

Negative controls, run one time by the builder and listed in the report: take out the limit check (DS4 red), the `by` filter (DS5 red), the sort by real time (DS6 red), the check of the offset (DS11 red), the check of `by` in a line with a time (DS11 red), the check for a folder that is a link (DS20 red), the line break in front (DS12 red), the `chmod` (DS21 red), the `.gitignore` (DS22 red), `O_NOFOLLOW` for the `.gitignore` (DS22 red) and for the record file (DS20 red), the check of the short write (DS20 red), the removal of the temporary file (DS20 red), `OSError` in the reading of the setting (DS19 red) and the last cause (DS26 red), write `.gitignore` in place, with no temporary file (DS20 red), let the folder follow `CLAUDE_CONFIG_DIR` (DS23 and DS24 red, and most other rows), and take the UTC date in place of the local one (DS5 red). Put each one back.
