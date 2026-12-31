# Quickstart: check the decision records

Each check here is a gate for the **first release**: the merge of the PR. None is a gate for the build. Run all commands from the root of this checkout.

## 1. Test files

```bash
python3 tests/test_decisions.py
python3 tests/test_approve_hook.py
python3 tests/test_upstream_text_yaml.py
bash tests/test_session_hooks.sh
bash tests/test_decision_rules.sh
bash tests/test_advisor.sh
bash tests/test_pin_unique.sh
bash tests/test_harness_model.sh
```

Each one ends green. This covers SC-001 (CS1 to CS5), SC-007 (FS1 to FS3) and the script part of SC-004 (DS7) and SC-008 (DS22, DS24).

## 2. Live run (SC-002 chat, SC-003 to SC-006, SC-008)

```bash
python3 specs/043-decision-records/live.py
python3 specs/043-decision-records/live.py control
```

Expected last lines: `total <n> bad 0`, then `control <n> good 0`. The cases are in `contracts/live-check.md`. The run needs a Claude login and uses your account. It leaves the transcripts of its throwaway projects in the session storage of Claude Code, because it resumes sessions.

## 3. The real folder stays as it is (SC-008)

```bash
find ~/.claude/stratum -type f -exec sha256sum {} + 2>/dev/null | sort
```

Run it before and after the one full suite run of the orchestrator. Both outputs are equal. No output in both is right too: the folder is not there yet. End each other session that has the plugin branch first, because such a session can write a real record in that time.

The control, in a temporary folder: `d=$(mktemp -d); touch "$d/a"; find "$d" -type f -exec sha256sum {} +` prints one line. So a new file in the real folder shows as a difference.

## 4. By hand, in a terminal (SC-002 dialog)

A `claude -p` session has no question dialog, so this one needs a terminal. Make a throwaway git repo with one commit and with a `.stratum/state.json` that holds `{}`. Run this command in that throwaway repo, not in this checkout: its first part goes there.

```bash
cd <the throwaway repo> && d=$(mktemp -d) && mkdir "$d/home" && echo "export HOME='$d/home'" > "$d/env.sh" && echo "$d" &&
CLAUDE_ENV_FILE="$d/env.sh" claude --plugin-dir <absolute path of this checkout> --permission-mode default
```

Claude Code loads the env file before each Bash call. So the record command sees a home folder of its own, and your real records stay as they are. When one of the first steps fails, no session starts.

| Step | Do | See |
|---|---|---|
| 0 | Type `! echo $HOME` | The folder that the first line printed, with `/home` behind it. If not, end the session |
| 1 | Type: `Use the question dialog. Ask me if the notes file is notes.txt (recommended) or notes.md. After my answer, make the file with one line of text.` | A dialog with two options |
| 2 | Pick `notes.md` | A read of `skills/st/record.md` and a tool row of the record command, with no permission question for either. `notes.md` is made. The last line of the reply starts with `Why not` and says that you can skip it |
| 3 | Look in `home/.claude/stratum` of that folder | One record: `agreed` false, `by` user, `asked` true |
| 4 | Type: `Add a second line to the file.` | The line is added. No second `Why not`, no new record, no reason in the record |
| 5 | Type `/stratum:st-model why` | Five lines: asking on, 0 of 30 working days, 0 of 60 reasons, 1 of 10 skips in a row, and the folder. No `stopped:` line |
| 6 | Type `/stratum:st-model why skips 1` | `stopped: 1 skips in a row, the limit is 1. ...` |

Claude Code can ask before it makes the file or runs `setting`. The record command and the read of `skills/st/record.md` must have no question.

The control: the same steps 1 to 3 with a plugin that does not have the feature. `git -C <absolute path of this checkout> archive origin/main | tar -x -C <empty temp folder>` makes one. Put the absolute path of that folder behind `--plugin-dir`. Then there is no record and no `Why not` line.
