# 001 guard-file-question-for-edits-only

What: In a normal session the hook asks about `.stratum/git-guard.json` only for the edit tools (`Edit`, `Write`, `MultiEdit`, `NotebookEdit`). A Bash command asks nothing, also when it writes the file. Each deny stays as it is: the worker lock, the `st-monitor` rule and the grant lock.
FRs: FR-036, user story 3 scenario 6
Impact area: core runtime. The Fast lane is the user's explicit choice, also with the change of an access rule.

Unit A3. Build it after unit A2 (`specs/037-goal-loop-batch3/changes/001-wildcard-needs-stratum-path.md`), which changes `grant_glob()` and `grant_lock()` in the same file. The two units share no line. Line numbers are those of `2914eea`, so find each place by its text.

## Files

### hooks/st-approve.py

1. Delete these six lines (36 to 41). `GUARD_READS` above them stays.

```
GUARD_GIT_OUTPUT = {"diff", "log", "show"}
GUARD_GIT = {"add", "commit", "status"} | GUARD_GIT_OUTPUT
EXPANDS = re.compile(r"[${*?\[]")
SHELL_PARTS = re.compile(r"'[^']*'|\\.|\"(?:\\.|[^\"\\])*\"|[{\[(]")
RUNS_TEXT = re.compile(r"[{\[(]|\"(?:.*\s)?[^\s$]*\$\S*[{\[(]", re.S)
STRATUM_NAME = re.compile(r"\.stratum/(?:\.?/)*([^\s;&|()<>`/]+)", re.I)
```

2. The `ponytail:` comment above `guard_write()` (line 152), new text:

```
# ponytail: in a normal session only the edit tools ask, a Bash command that writes the file asks nothing (D105 of spec 040); in a worker session a Bash write is found by the text of the command, so a name built from a pattern, braces, variables or escape codes, a script or a symlink that writes the file, and a command on the whole folder or tree get past it, only a sandbox closes them, move there if one shows up in use
```

3. `guard_write()`. Old:

```
def guard_write(data, cwd, normal=False):
```

New:

```
def guard_write(data, cwd):
```

Old:

```
        named = "git-guard.json" in text.lower() or normal and any(
            fnmatch.fnmatchcase("git-guard.json", p.replace("[^", "[!"))
            for name in STRATUM_NAME.findall(text) for p in (name, name.lower()))
        return named and not guard_read(command, normal)
```

New:

```
        return "git-guard.json" in text.lower() and not guard_read(command)
```

4. `guard_read()`. The whole function, new:

```
def guard_read(command):
    if unjudgeable(command):
        return False
    try:
        tokens = shell_tokens(command)
        if shell_tokens(command, "#") != tokens or "$'" in JOIN.sub(r"\1", command):
            return False
    except ValueError:
        return False
    start, target = True, False
    for tok, nxt in zip(tokens, tokens[1:] + [""]):
        if target:
            target = False
        elif tok and set(tok) <= set("&|;()<>"):
            if "<" in tok or ">" in tok:
                if tok not in (">", ">>", "&>", "&>>") or nxt != "/dev/null":
                    return False
                target = True
            else:
                start = True
        elif start:
            if tok not in GUARD_READS:
                return False
            start = False
    return True
```

Gone with `normal`: `behind_git`, `expands`, `form`, `prev` and the test for `--ou`.

5. `main()` (line 668). Old:

```
            elif not worker and guard_write(data, cwd, True):
```

New:

```
            elif not worker and data.get("tool_name") != "Bash" and guard_write(data, cwd):
```

No change: `GUARD_REASON`, `lock2()`, `grant_lock()` and its call `guard_read(command)`, the order in `main()`, and the imports (`fnmatch` has other uses).

### tests/test_approve_hook.py

See "Tests".

### README.md:271

Old: ``When Claude itself would write `.stratum/git-guard.json` in a normal session, you are asked first. Plain `git add`, `commit`, `diff`, `log`, `show` and `status` that name the file do not ask, and `sed -n`, `rg` and `test -f` do.``

New: ``When Claude changes `.stratum/git-guard.json` with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) in a normal session, you are asked first. This question does not come for a Bash command, also when it writes the file.``

### DESIGN.md:269

Old: ``- Only the user sets it: in a normal session `st-approve.py` asks before Claude writes the guard file.``

New: ``- The user sets it: in a normal session `st-approve.py` asks before an edit tool writes the guard file. A Bash command asks nothing.``

### docs/harness/model/hooks.c4

- Line 52, the summary. Replace `and asks before Claude writes a guard file.` with `and asks when edit tools write a guard file.` The summary then has 200 characters, and 200 is the limit of the check `summaries`.
- Line 199, the label. Replace `ask for a guard file write` with `ask for an edit tool on a guard file`.

### docs/harness/README.md (generated, do not edit by hand)

`npx -y likec4@1.60.0 export markdown docs/harness`. Only the label of `St_approve_py` to `Claude` (lines 715 and 716) may change. The check `rebuild` of `tests/test_harness_model.sh` compares the file with a new export.

### docs/harness/atlas/data.mjs:172

Old: `It also asks you before Claude writes the git guard file in a normal session.`

New: `It also asks you before an edit tool writes the git guard file in a normal session.`

### docs/harness/atlas/SYSTEM.md and atlas.html (generated, do not edit by hand)

Run the build line of README.md:182 from the project root. It needs the `system-atlas` skill, which is on this machine. On the files of today the build gives the same bytes, so only the sentence above may change (SYSTEM.md:300, atlas.html:161). No test compares these two files with `data.mjs`, so look at the diff.

### specs/040-pr-review-loop/spec.md

- Line 95. Old: `**When** Claude itself tries to write the guard file, **Then** the user is asked first.` New: `**When** Claude itself tries to write the guard file with an edit tool, **Then** the user is asked first. A Bash command asks nothing (D105).`
- Line 242, FR-036. Old: `Only the user sets the push mode: in a normal session, a write by Claude to a guard file MUST ask the user.` New: ``The user sets the push mode: in a normal session, a write by Claude to a guard file with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) MUST ask the user, and a Bash command MUST NOT cause this question, also when it writes the file (D105).``
- Line 242, last sentence. Old: `The known limits are in D48, D52 and D66.` New: `The known limits are in D48, D52, D66 and D105.`
- Line 282. Old: `The guard's lock on its settings file is a text match, so a script that hides the file name can get past it. This is the known limit of the lock of today.` New: `In a normal session a Bash write to the guard file asks nothing (D105). In a worker session the lock on this file is a text match, so a script that hides the file name can get past it.`

### specs/040-pr-review-loop/contracts/push-guard.md, C2.5

- Line 123, the whole paragraph, new:

  ``hooks/st-approve.py`, PreToolUse. `guard_write()` holds the test for `git-guard.json`: the Bash words with `guard_read()`, and the edit tools with the path. `lock2()` calls it, so a worker session keeps its deny, also for the git forms of GF8. In a normal session only an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) on the file gets `permissionDecision` `ask` with the text below. A Bash command asks nothing there, also when it writes the file (D105). In `main()` this ask comes last: after the grant lock, the worker rule and the rule for `st-monitor`, so each deny wins (GF7, GF10, GF12).``

  (The paragraph starts with a code span: `` `hooks/st-approve.py` ``.)
- Delete lines 125 to 132: from `In a normal session a Bash command that names the file asks nothing when` to `for 11 silent and 26 asking commands.` The question text of line 134 stays.
- Row GF2: the answer `ask` becomes `nothing`, and the case starts with `normal session, Bash:` in place of `Bash:`.
- Row GF6, new: ``| GF6 | subagent of a normal session (`agent_id`): the edit tools on the file. A Bash write there: nothing | ask |``
- Row GF9, new (two rows):

```
| GF9 | normal session: `git diff --output=<file>`, `git show HEAD:x > <file>`, `git -C . diff <file>`, `git checkout -- <file>`, `git diff <file> \| tee <file>`, `git commit -m "$(echo x > <file>)"`, `cat "${x@P}" <file>`, `rm .stratum/git-*` | nothing |
| GF9 | normal session: the edit tools on `git-guard.json` when it is a link to a file with another name | ask |
```

- Row GF11: `normal session, false questions that stay:` becomes `normal session, other reads and harmless commands:`, and `ask` becomes `nothing`.
- Row GF13, new: ``| GF13 | worker session: `cat x; ` 12,000 times and `rm <file>`: the answer comes in less than 5 s | deny |``
- Line 152. Old: `GF1 and GF2 replace it.` New: `GF1 replaces it.`

GF1, GF3, GF4, GF5, GF7, GF8, GF10 and GF12 stay as they are.

### specs/040-pr-review-loop/contracts/texts.md

- LT85, the text column, new: ``When Claude changes `.stratum/git-guard.json` with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) in a normal session, you are asked first.` One more sentence: this question does not come for a Bash command, also when it writes the file (D105)`` (the first sentence stays in a code span, as now).
- LT88: `and asks before Claude writes a guard file.` becomes `and asks when edit tools write a guard file.`, and `(199 characters)` becomes `(200 characters)`.
- LT90: `ask for a guard file write` becomes `ask for an edit tool on a guard file`.
- LT39: `Read the guard file with the Read tool, not with Bash, because some Bash reads of it ask` becomes `Read the guard file with the Read tool, not with Bash`. The pins of the row do not change.

### specs/042-small-git-guard/contracts/texts.md:64

Old: `LT85 (the ask on a write of the guard file) stays` New: `LT85 (the ask on a write of the guard file by an edit tool) stays`. This file has no row LT88.

### specs/040-pr-review-loop/decisions.md

One line after D104:

```
- D105 (the user, 2026-12-29, FR-036, CHANGES D25): In a normal session the hook asks about `.stratum/git-guard.json` only for the edit tools (`Edit`, `Write`, `MultiEdit` and `NotebookEdit`). A Bash command asks nothing. The reason: 94 of 100 questions came from Bash commands, nearly all of them harmless, and 5 waited over 10 minutes. The cost, which the user knows: a Bash write to the file asks no more in a normal session, so Claude can change the commit setting that way with no question from this hook. The denies stay: a worker session (Bash and edit tools), `st-monitor` and the grant lock. D39, D42, D46, D47 and D60 have no effect in a normal session any more, and their code is gone. What they say on a worker session still holds. The limits of D48 now count for the worker lock, and the hook still does not see the tool `Monitor` and the file tools of an MCP server.
```

### specs/040-pr-review-loop/research.md, R9

- Line 74. Old: ``A normal session gets `ask`.`` New: ``A normal session gets `ask`, since D105 only for the edit tools.``
- Line 75, the whole bullet `**Plain git forms (D39)**`, new: `- **Bash (D105)**: a Bash command asks nothing in a normal session. The rules on plain git forms and brackets (D39, D42, D60) are gone.`
- Line 76, the whole bullet, new: ``- **Known limit**: a Bash write asks nothing in a normal session. `/stratum:st-init` and `/stratum:st-update` change this file too, so the user gets the question there when they use an edit tool.``

### specs/040-pr-review-loop/plan.md

- Line 11. Old: `and a write to a guard file asks the user.` New: `and a write to a guard file with an edit tool asks the user (D105).`
- S2. Old: `a write by Claude asks in a normal session. Plain git forms and reads do not ask (D39).` New: `a write by Claude with an edit tool asks in a normal session. A Bash command asks nothing (D105).`
- S2, first bullet. Old: `The match reads text, so a hidden file name gets past it.` New: `A Bash write asks nothing in a normal session. In a worker session the match reads text, so a hidden file name gets past it.`
- S2, last bullet: delete ``False questions stay for `sed -n`, `rg`, `test -f` and `git -C <dir> diff` with the file name.``

### specs/040-pr-review-loop/quickstart.md:45, L7

- Old: `one time with the Edit tool and one time with Bash. One more time with the Write tool and a space at the end of the path.` New: `one time with the Edit tool, and one more time with the Write tool and a space at the end of the path. Then one time with Bash.`
- Old: `A question before each write, with the text of contract C2.5. After the no, the file has the same bytes. No question of C2.5 at the diff and at the commit (D39)` New: `A question before the Edit and the Write, with the text of contract C2.5. After each no, the file has the same bytes. No question of C2.5 at the Bash write, the diff and the commit (D105)`
- Old: `says no three times` New: `says no two times`

### Checked, no change

- `skills/st-update/SKILL.md:64` and `:90`: it edits the file with the Edit tool, and "The approve hook asks the user" stays true.
- `skills/st-init/SKILL.md` step 3: it names no question of the hook, and it takes old keys out as step 6 of st-update says.
- `specs/042-small-git-guard`: S19, plan.md:42 and :94, contracts/texts.md:30 and quickstart.md:44 speak of the Edit tool or of the protection in general.
- `skills/st-pr/SKILL.md:88`: "Read the guard file with the Read tool, not with Bash" is a rule and not false.
- `docs/harness/model/data.c4:57`, `docs/commands.md`, `tests/test_worker_rules.sh` (TD7 pins words that stay), `tests/test_pin_unique.sh` (it checks no pin of README.md or `docs/`).
- D25, D39, D42, D46, D47, D48 and D60, the Validate part of plan.md, and tasks.md: a record of their time. D105 names what it changes.

## Tests (written first, must fail before the build)

`tests/test_approve_hook.py` - `python3 tests/test_approve_hook.py`

| Row | Change | On the code of today |
|-----|--------|----------------------|
| GF2 | `test_gf2_bash_writes_of_the_guard_file_are_silent`, with `assertSilent`. `GF2_BASH` keeps its 22 commands, because GF5 uses it | RED, 22 of 22 |
| GF9 | `test_gf9_git_forms_that_can_write_the_guard_file_are_silent`, with `assertSilent` and the short list below | RED, 8 of 8 |
| GF9, link | `test_gf9_a_guard_file_that_links_to_another_name_asks`: the edit tools keep `assertAsked`. The Bash command goes to a second `guard_rows` call with `assertSilent` | RED, 1 row |
| GF11 | `test_gf11_other_reads_of_the_guard_file_are_silent`, with `assertSilent`. The list stays: these are the commands of the fault | RED, 8 of 8 |
| GF6 | the edit tools keep `assertAsked`. The Bash command goes to a second `guard_rows` call with `assertSilent` and the same agent fields | RED, 1 row |
| GF13 | a worker session and one command, below | green |

GF1, GF3, GF4, GF5, GF7, GF8, GF10, GF10_SILENT and GF12 do not change and stay green.

The new `GF9_BASH`, one command for each kind of rule that goes:

```
GF9_BASH = [
    "git diff --output=.stratum/git-guard.json",
    "git show HEAD:x > .stratum/git-guard.json",
    "git -C . diff .stratum/git-guard.json",
    "git checkout -- .stratum/git-guard.json",
    "git diff .stratum/git-guard.json | tee .stratum/git-guard.json",
    'git commit -m "$(echo x > .stratum/git-guard.json)"',
    'cat "${x@P}" .stratum/git-guard.json',
    "rm .stratum/git-*",
]
```

The other 53 commands tested only code that goes. No worker test used them, but for the 3 of `GF10_SILENT`, and these stay there. `GF8_BASH` keeps its 15 commands, because GF10 uses it as the deny list of a worker.

GF13, new:

```
    def test_gf13_a_long_command_gets_its_answer_in_time(self):
        folder = self.guard_folder(self.make_worker)
        began = time.monotonic()
        self.assertDenied(self.pre_bash("cat x; " * 12000 + "rm .stratum/git-guard.json", folder))
        self.assertLess(time.monotonic() - began, 5)
```

Why: in a normal session `guard_read()` no longer runs for this file, so the time check goes to the worker, where it still runs. `cat` is a read, so the loop goes through all 12,000 commands. With `git diff` it would stop at the first word. The case with 120,000 `$` tested only `RUNS_TEXT`, so it goes.

`tests/test_pr_loop_rules.sh` - `bash tests/test_pr_loop_rules.sh`. Nine rows, all RED on the texts of today. The fields are separated by a tab.

- LT85, line 371, new phrase: `with an edit tool (`Edit`, `Write`, `MultiEdit` or `NotebookEdit`) in a normal session, you are asked first`
- LT85, line 372, new phrase: `This question does not come for a Bash command, also when it writes the file.`
- LT85a to LT85d, four new rows for FR-041: `DESIGN.md` with `asks before an edit tool writes the guard file`, and `docs/harness/atlas/data.mjs`, `docs/harness/atlas/SYSTEM.md` and `docs/harness/atlas/atlas.html` with `before an edit tool writes the git guard file`. Name them in the LT85 row of contracts/texts.md.
- LT85, one new row, kind `gone`, `README.md`: `` `sed -n`, `rg` and `test -f` ``
- LT88, line 380: `asks before Claude writes a guard file` becomes `asks when edit tools write a guard file`
- LT90, line 381: `ask for a guard file write` becomes `ask for an edit tool on a guard file`

`tests/test_harness_model.sh` - `bash tests/test_harness_model.sh` - `rebuild` goes red between the edit of `hooks.c4` and the new export. `summaries` goes red over 200 characters.

After green, two controls. Put each one back after it:

1. Take `data.get("tool_name") != "Bash" and ` out of `main()`: GF2, GF9 and GF11 go red.
2. Take the call `guard_write(data, cwd)` out of `lock2()`: GF5 and GF10 go red.

## Risks

- R1. A Bash write to the guard file asks nothing in a normal session. The user knows this cost (D105).
- R2. The worker lock and the grant lock use the same two functions. The planner compared the code above (without A2) with the code of today in memory: about 150,000 commands, the lists of this test file and random ones, through `guard_read()`, `guard_write()`, `lock2()` and `grant_lock()`, with 0 differences.
- R3. A running session keeps the old texts until the plugin is loaded again.
- R4. The two generated files need `npx` with `likec4@1.60.0` and the `system-atlas` skill. When one is missing, stop and say so. Do not write the output by hand.
