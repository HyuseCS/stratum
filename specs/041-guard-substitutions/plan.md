# Implementation Plan: the git guard reads substitutions and heredocs

**Branch**: `stratum-187` | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

**Input**: `specs/041-guard-substitutions/spec.md`, `decisions.md` (D1 to D16)

In this file, "today" means `hooks/st-git-guard.py` at commit `df9790c`.

## Summary

Three plain functions (`scan`, `cut`, `inside`) cut each substitution and each heredoc text out of a command. The whole guard then judges each cut body as a command of its own. One more function, `proven`, says when the exact reading may take the place of today's answer. Today's reader moves into a local function `read()` with no change of behavior.

A throwaway build of this plan is 228 lines longer than today (the test build: 293). It gives each answer of [contracts/test-matrix.md](contracts/test-matrix.md), and of the 252 old tests only the 8 rows of FR-019 change ([research.md](research.md) R1).

## Technical Context

**Language/Version**: Python 3, stdlib only (3.14 here).

**Primary Dependencies**: none new. `shlex` stays the reader of plain words.

**Storage**: N/A.

**Testing**: `unittest`. New tests in `tests/test_git_guard.py`, one changed row in `tests/test_approve_hook.py`. The generator test starts real `bash` 5.3 and `zsh` 5.9 with a fake `git`.

**Target Platform**: Linux and macOS shells that run Claude Code.

**Project Type**: Claude Code plugin, a PreToolUse hook.

**Performance Goals**: under 2 seconds for each command of the tests (FR-013). A command of 100,000 characters needs 0.3 to 0.6 seconds.

**Constraints**: the guard never answers `allow`. Today's answer can get weaker only through `proven`.

**Scale/Scope**: one code file, two test files, four texts. No NEEDS CLARIFICATION is left.

## Constitution Check

The project has no `.stratum/constitution.md` and no `apps/*/ORDINANCE.md`, so no rule file can be broken. The spec has no `Program:` line. Used from `.stratum/lessons.md`: L21 (a test row for each condition that frees a command), L26 (the red command gets its green one), L40 (an error in a guard is never an allow), L41 (room under a time limit), L43 (names, not line numbers), L46 (fewer conditions, not more). Result before and after the design: pass.

## Design

### 1. How a cut body is shown

`scan(s, i=0, depth=0, close="")` walks a script one time, from left to right, and returns a tuple and the place behind it:

```text
(text of the script, its commands, its substitutions, its heredoc texts)
```

- **Commands** are what `segments()` gives for the text with each body cut out. Where a substitution was, there is a mark: `$`, `\x9a`, the number of the substitution, `\x9b`. The mark starts with `$`, so `resolve()`, `judge()` and `REF_READ` see an unknown word, as for `$x`. `\x9a` and `\x9b` are outside the characters that `HIDE` uses.
- **Substitutions** are tuples of the same shape, one for each number. So a command is a tree, made in one walk, with no shared state and no class.
- **Heredoc texts** are plain strings. The heredoc itself becomes a space, and the comment and the line join between two words go away. The substitutions of a heredoc with an unquoted end word come behind it as the argument of a `:` command, together with the text, so that `proven` sees a `${x@P}` in it.
- `$((...))` and each `((...))`, also one with no blank in front, become `$[` + their marks + `]`, and `((...))` gets the word `let` in front, between two blanks. So `proven` sees that a value is worked out there, and `((i++))` in a loop costs no proof.
- `segments()` drops each redirect target. `scan` puts all of them, whole and in their quotes, into one last `:` command. So no body stays out of the judging, and `proven` sees each value form and each git text in a target. Both find the targets with the same two steps: `hidden(text)`, two lines that move out of `segments()`, and `REDIRECT`.

`cut(s, i, depth, subs, quoted)` reads one `` ` ``, `$(`, `<(`, `>(`, `${`, `$((` or `((`. `inside(s, i, stop, depth, subs, quoted)` reads the text of `"..."`, `${...}`, `$((...))` and of a heredoc up to its end. It cuts `<(` and `>(` too when the text is not quoted. Each form of FR-010 raises `ValueError` in one of the three.

`scan` keeps two counts, never below zero: `level` for `(` and `square` for `[`. Some forms mean one thing in `bash`, another in `zsh`, and the scanner does not choose. These are a give-up too ([research.md](research.md) R7):

- a `#` where a comment can start, with `level` or `square` not zero, or right behind a `)`;
- a `<<` with `level` or `square` not zero, and a line break behind a `<<` with `level` not zero;
- a git word in the text of `((...))` or `$((...))`, with each mark taken for a blank;
- `=(` with an operator or a parenthesis before its `)`, or with a word that goes on behind the `)`. One pattern over the finished text, where each quoted text is a plain letter.

### 2. Today's reader

The block of `main()` from `joined = JOIN.sub(...)` to the end of the fallback moves into `read(script)`, one level deeper. Three things change in it, and none changes an answer for the whole command:

- `command` becomes `script`, and `cwd, False` becomes the folder and the flag that hold when `read` starts;
- the reset after a `ValueError` goes back to the decision and the reasons from before this `read`, not to none, because an outer command may have some already;
- `only` also needs `script == command` (D11).

`segments()` itself changes in one place: its two lines that hide quoted text go into `hidden(text)`, word for word.

`check()` changes in three lines: the options of `command` (section 6), a question when the git command word holds a mark, and `left |= 2` for a branch change (section 5).

### 3. How an answer is made

- `attempt(script)`: scan, then `answer()`. On any exception: `read(script)`, and `ask` when the command has a substitution (FR-009). `except Exception` is on purpose: an error of the scanner must never end the hook with no answer (L40). "Has a substitution" is the same pattern as `SUBSTITUTION` in `hooks/st-approve.py`, as a constant of the guard's own, because the guard must also work when that file does not load. It is looked for in the joined command, so that `$`, a line join, `(` counts.
- `answer(part, sure=False, shell=False)`. `shell` says that a command around this part has a shell word:
  1. `sure = sure or not shell and proven(part)`. A part whose output goes to a shell gets no proof of its own. Then `shell` is also true when a word of this part's own commands has `sh`, `bash`, `zsh` or `dash` in it as a word.
  2. Not sure: `read()` the text of the part. When it has no substitution and no heredoc, stop here: today's answer in full (D9). This also keeps the push of a worker as it is, because only `read()` knows `only`.
  3. Walk the commands in order. For each mark, first `answer()` its substitution with `sure` and `shell`, then `check()` the command.
  4. Not sure: `check()` the command one more time as if each substitution gave nothing (FR-005): a word that is only a mark goes away, and in front of the word `git` a mark also goes out of a word. Behind `git` it does not, else `git push origin $(x):refs/heads/y` reads as a delete. The walk over the words keeps one flag, "git was seen", by the base name, so `/usr/bin/git` counts (B9). It never looks back at the words before: the cost is linear in the length of the command (T4).
  5. Not sure, and `shell`: `attempt()` each heredoc text (FR-004).
- `main()` calls `attempt(command)` when the command has a git word, else `read(command)` (FR-002).

The proof replaces today's answer in step 2: `read()` does not run, so there is nothing to take back. Each other step can only add a stricter answer, because `note()` never goes down.

### 4. `proven(part)`: the one place that can free a command

A plain function at module level: `True` or `False` for the whole tree. It is `True` when all of these hold:

| Condition | FR | Row where only it fails |
|-----------|----|-------------------------|
| a substitution or a heredoc is there | FR-006, D9 | P1 |
| each command is read exactly: git | FR-007, FR-008 | P3 to P7 |
| each command is read exactly: an assignment, each name of a `for`, and each `<name>=` behind `export`, `declare`, `typeset`, `local`, `readonly` or `env` | D13 | the `PROGRAM_NAMES` and `SETTERS` rows, P21, P22 |
| each command is read exactly: a plain name (letters, digits, `_`, `.`, `/`, `:`, `-`, and `[` for `[` and `[[`) | FR-007 | P8, P9; P17 for the `[` |
| each command is read exactly, git too: no word `{`, `]]`, `fi`, `done` or `esac`, and no word with more `}` than `{`, but as its last word. Behind such a word `zsh` can start a new command | FR-007, R7 | P17 to P20 |
| a git word in a command that is not git, not on the no-run list and not an assignment | FR-007 | P10 |
| the same in each nested part | FR-006 | P11 |
| git text in a heredoc or an argument, also an argument of git, and a command that is not no-run | FR-006 | P12 to P16, P23 |
| git text, and a form that runs a value | D12 | V1 to V56 |

The value forms are one pattern over the words of a command, with each blank inside a word taken for `_`, so that a word border is a blank and nothing else. Only `printf` and `git grep` have a part of their own in it. `test`, `[`, `[[`, `sort` and `rg` are not on the no-run list (D18), so with git text each of them is a command that can run it, in every form (V13 to V17, V20 to V23, V33 to V37, V45, V46, V48). Without git text they cost nothing: their name is plain. An assignment to a name of three or more capital letters, and a `for` over one, is a value form too: `zsh` works out `SECONDS="$x"` and about 20 other names as a number (V52 to V56).

It keeps two flags for the tree: `text` (git text stands in a heredoc or in an argument) and `runs` (a command can run a text). Both together mean no proof. P10 needs no line of its own: such a command sets both flags. It looks for the git word with each mark taken for a blank, so that `$(true)git` counts (W32).

D14: the generator test sets `off.proven = lambda part: False`. Then `answer()` is `read()` plus the added judging, which is never weaker than today.

### 5. Folder and branch (FR-011)

`left` gets two bits: 1 for "the folder is another repo", 2 for "the branch can be another one". `aside(run, *args)` runs one body, puts the folder and bit 1 back, and keeps bit 2.

### 6. `command` (FR-012)

In `check()`, behind the word `command`, the words `-p` and `--` are skipped. `command -v git` stays as it is.

### 7. What is left out of the test build

| Piece of the test build | Here |
|-------------------------|------|
| class `Lift`, `raw`, the number shift for backticks | gone: `scan` returns a tree |
| two readings of a nested body (`raw` and `parts`) | gone: the tree holds the text and the commands |
| the change of `$'a\'b'` into another quote form | gone: `segments()` raises, which is a give-up |
| `math`, the level of `((` | gone: `((...))` is read like `$((...))` |
| the search for a number, `{fd}` and `[` with a pattern over the line | one look at the character in front, and a count of `[` |
| the loop over the lines of a heredoc | one search for the end word; a line join in the text is a give-up of `inside` |
| the save and merge of the answer for each body | gone: `note()` only goes up |
| the depth limit of 20 in the judging | gone: the scan has the limit of 40 |

### 8. Rules that the spec does not name

[research.md](research.md) has the evidence for each: R2 (more forms that run a value), R3 (programs that a no-run command starts), R4 (`E)` ends a heredoc in `bash`), R5 (what stays a known limit), R7 (where the scanner and a shell read a line in two ways), R8 (each place where a word or a value can get lost on the way to `proven`).

## Security notes

- **S1. Access rule (T002, T005, T009)**: this hook decides which git commands run with no question. `proven` is the only code that can free a command, and it is one function that the tests can switch off. The review of T009 takes each condition out one time and sees its row go red ([quickstart.md](quickstart.md) step 4).
- **S2. Fail closed (T002)**: any exception of the scanner is a question or a stricter answer. Only an error in today's reader itself behaves as today.
- **S3. The generator (T008)**: it runs generated text in a real shell. `PATH` holds a fake `git`, `cat`, `tee` and `sh`, the folder is new and empty, and no name of the real environment goes in.
- **S4. Private data (T012)**: the file of real commands comes from transcripts. It stays out of the repo, and only counts go in (D16).
- **S5. The approve channel (T007)**: `unjudgeable()` does not change. H2 is not approved by the channel, it only gets no denial from the guard.

## Project Structure

### Documentation (this feature)

```text
specs/041-guard-substitutions/
├── plan.md
├── research.md          # evidence for the added rules, known limits, SC-003 and SC-004 counts
├── data-model.md        # the tree and the two flags
├── quickstart.md        # how to check the build
├── contracts/
│   ├── test-matrix.md   # each row with its command and its exact answer
│   ├── generator.md     # the generator test
│   └── texts.md         # the words for 019, 040, README and DESIGN
└── tasks.md
```

### Source Code (repository root)

| File | Task |
|------|------|
| `hooks/st-git-guard.py` | T002, T005, T009 |
| `tests/test_git_guard.py` | T001, T004, T007, T008 |
| `tests/test_approve_hook.py` | T007 |
| `specs/019-autonomous-prompts/contracts/commit-form.md` | T011 |
| `specs/040-pr-review-loop/decisions.md` | T011 |
| `README.md`, `DESIGN.md` | T011 |
| `specs/041-guard-substitutions/research.md` | T012 (counts only) |

**Structure Decision**: all code stays in `hooks/st-git-guard.py`, the functions above `main()`. No new file, because the hook is one file and its load of `st-approve.py` is the only import by path.

## Complexity Tracking

No violation to justify.

## Validate

Date: 2026-12-27. Verdict: BLOCKED

| Check | Verdict | Findings |
|-------|---------|----------|
| Setup and dependencies | PASS | none |
| Test coverage per requirement | CONCERN | F5 |
| Breaking changes | PASS | none |
| Security and privacy | FAIL | F1, F2, F3, F4, F6 |

"Throwaway build" is the build of research R1. Each form of F2 to F4 and F6 ran a fake `git push --force` in `bash` or `zsh`, today's guard asks, and the throwaway build gives no question.

F1. plan.md:81, plan.md:29 (HIGH) Step 4 of `answer()` is quadratic in the throwaway build: it looks for `git` in the list of all words before, for each word. With no proof, `T1` needs 7 seconds, not 0.3, so T002 (no proof yet) cannot make `test_041_answers_in_time` green. `git push --force; echo "$(date)"`, 70,000 words, `; "$y"` needs 13 seconds: today asks in 0.2 seconds, and the hook has 10. -> Say in step 4 that the walk keeps one flag, "git was seen". Add a `LONG` row with no proof (`T1` and `; "$y"` behind it).
F2. plan.md:53 (HIGH, FR-007, D12) Only a mark comes back from a quoted redirect target. A form that runs a value is lost there, so `proven` does not see it: `TEXT` and then `echo a > "${x@P}"`, `"$((x))"`, `"${b[x]}"`, `"${!x}"`, `"${s:$x}"`, `"${(e)x}"`. -> The last `:` command also gets each `$[`, `${...}` and `$name[` that `segments()` lost.
F3. data-model.md:56 (HIGH, D12, D13) Names are missing. `functions=(cat 'sh')`, `NULLCMD=sh` and `READNULLCMD=sh` change the program in `zsh`. `OPTIND="$x"`, `RANDOM="$x"`, `SRANDOM="$x"` and `HISTCMD="$x"` run a value in `bash`. A probe of 222 special names of the two shells found only these seven. `for <name> in ...` sets such a name too, and `for` is on the no-run list. -> Add the seven names, and give no proof for a `for` over a name of the list.
F4. data-model.md:57 (MEDIUM, D12) `[[ a == a && cat -eq 1 ]]` with the git text in a variable named `cat`: the `&&` cuts the test in two, so the pattern for a number test does not see the second half. The same for each variable with a name of the no-run list (`diff`, `date`, `head`). -> A `[[` command that does not end in `]]` is a form that runs a value.
F5. contracts/test-matrix.md:306, contracts/test-matrix.md:315, contracts/generator.md:36 (MEDIUM, FR-017, FR-018) No row and no word of G4 holds a form of F1 to F4, so neither the tests nor the 600 seconds of T012 can see them. -> Add rows to `RUNS_VALUE_FORMS`, `PROGRAM_NAMES` and `LONG`, and forms to `ODD`.
F6. research.md:75, spec.md:98 (MEDIUM) Two more forms get a weaker answer than today, and no decision names them. K9 goes against FR-001 and SC-004 and stands only in research.md. `git log -1 --format="git push --force" "$(echo "a")" | sh` is free because FR-006 does not count the arguments of `git` as git text. -> Decision of the user: accept both as known limits (a new D number, and one line in the Assumptions of spec.md), or close them.

The changes of F1 to F4 together, in a scratch copy of the throwaway build: 2 lines more, all 280 answers of the matrix stay, the generator test passes, and none of the forms of F2 to F4 is silent. SC-003 was not measured with them.
