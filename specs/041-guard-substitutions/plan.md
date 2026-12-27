# Implementation Plan: the git guard reads substitutions and heredocs

**Branch**: `stratum-187` | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md)

**Input**: `specs/041-guard-substitutions/spec.md`, `decisions.md` (D1 to D24)

In this file, "today" means `hooks/st-git-guard.py` at commit `df9790c`.

## Summary

Three plain functions (`scan`, `cut`, `inside`) cut each substitution and each heredoc text out of a command. The whole guard then judges each cut body as a command of its own. One more function, `proven`, says when the exact reading may take the place of today's answer. Today's reader moves into a local function `read()` with no change of behavior.

The build of this plan is 288 lines longer than today (the throwaway build of research R1: 232; the test build: 293). It gives each answer of [contracts/test-matrix.md](contracts/test-matrix.md), and of the 252 old tests only the 8 rows of FR-019 change ([research.md](research.md) R1).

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
- `segments()` drops each redirect target. `scan` puts all of them, whole and in their quotes, into one last `:` command. So no body stays out of the judging, and `proven` sees each value form and each git text in a target. `segments()` finds them already in its `REDIRECT.sub`: it puts each target it drops into a list that `scan` passes in. The other callers pass none. An empty word stands behind the targets, so that none of them is the last word of a command: `proven` then sees the `}` of `>f}` (W62).

`cut(s, i, depth, subs, quoted)` reads one `` ` ``, `$(`, `<(`, `>(`, `${`, `$((` or `((`. `inside(s, i, stop, depth, subs, quoted)` reads the text of `"..."`, `${...}`, `$((...))` and of a heredoc up to its end. It cuts `<(` and `>(` too when the text is not quoted. Each form of FR-010 raises `ValueError` in one of the three.

`scan` has no branch for `$'...'`: `$` is read alone, and the quote behind it is read as a single-quoted text. `segments()` raises for `$'` with `\'` in the command (section 7).

`scan` keeps two counts, never below zero: `level` for `(` and `square` for `[`. Some forms mean one thing in `bash`, another in `zsh`, and the scanner does not choose. These are a give-up too ([research.md](research.md) R7):

- a `#` where a comment can start, with `level` or `square` not zero, or right behind a `)`;
- a `<<` with `level` or `square` not zero, and a line break behind a `<<` with `level` not zero;
- a git word in the text of `((...))` or `$((...))`, with each mark taken for a blank;
- `=(` with an operator or a parenthesis before its `)`, or with a word that goes on behind the `)`. One pattern over the finished text, where each quoted text is a plain letter;
- a `\"` in a backtick pair that is quoted but does not stand directly in `"..."`: in a heredoc, or in a quoted `${...}`. The shells do not take that backslash away in the same way. `inside()` tells `cut()` what the pair stands in (W52 to W54);
- a `${...}` with an open brace that has no `$` in front, when not as many `}` stand right behind its end: `zsh` reads on to the closing brace (W57, W58). A `<<` in a `${...}` (W60). And each `$${`: `zsh` looks for its end as for `${` (W59, W61).

`$$` is the process id, so `scan` and `inside` read it as one piece, like a backslash with the character behind it: `$$(` opens no substitution, and `$$$(` does (W55, W56, J22). A line join is a give-up only behind a character of a word: behind a blank, `;`, `&` or `|` it goes away (G16d, G42, G43).

### 2. Today's reader

The block of `main()` from `joined = JOIN.sub(...)` to the end of the fallback moves into `read(script)`, one level deeper. Three things change in it, and none changes an answer for the whole command:

- `command` becomes `script`, and `cwd, False` becomes the folder and the flag that hold when `read` starts;
- the reset after a `ValueError` goes back to the decision and the reasons from before this `read`, not to none, because an outer command may have some already;
- `only` also needs `script == command` (D11).

`segments()` itself changes in one place: an optional list takes each redirect target that it drops, in its quotes. No answer of it changes.

`check()` changes in three lines: the options of `command` (section 6), a question when the git command word holds a mark, and `left |= 2` for a branch change (section 5).

### 3. How an answer is made

- `attempt(script)`: scan, then `answer(part, script == command and not agent_add and proven(part))`. `agent_add` is the last row of the table in section 4. The proof is made once, for the whole command (D22), so no substitution and no heredoc text gets a proof of its own. There is no second pass (D22): a loop or a function that moves the folder is covered by the move rule of section 4 (P24 to P27). On any exception: `read(script)`, and `ask` when the command has a substitution (FR-009). `except Exception` is on purpose: an error of the scanner must never end the hook with no answer (L40). "Has a substitution" is the same pattern as `SUBSTITUTION` in `hooks/st-approve.py`, as a constant of the guard's own, because the guard must also work when that file does not load. It is looked for in the joined command, so that `$`, a line join, `(` counts. `attempt()` counts its calls for one command. Behind 64 calls it raises, so that heredocs for a shell in each other cannot double the time with each level (research K5, T7).
- `answer(part, sure, shell=False)`. `sure` is the proof of `attempt()`, passed down unchanged. `shell` says that a command around this part has a shell word:
  1. `shell` is also true when a word of this part's own commands, or of a substitution in it at any depth (`cat <<E > >(bash)`, S19 to S22), matches `SHELL_WORD`: `sh`, `bash`, `zsh`, `dash`, `ksh`, `ssh`, `fish` (`sh` behind `ba`, `z`, `da`, `k`, `s` or `fi`), `eval` or `source`, as a word. `shell` does not change the proof: `proven()` already counts each heredoc text and each command that can run a text (section 4).
  2. Not sure: `read()` the text of the part. When it has no substitution and no heredoc, stop here: today's answer in full (D9). This also keeps the push of a worker as it is, because only `read()` knows `only`.
  3. Walk the commands in order. For each mark, first `answer()` its substitution with `sure` and `shell`, then `check()` the command.
  4. Not sure: `check()` the command one more time as if each substitution gave nothing (FR-005): a word that is only a mark goes away, and in front of the word `git` a mark also goes out of a word. Behind `git` it does not, else `git push origin $(x):refs/heads/y` reads as a delete. The walk over the words keeps one flag, "git was seen", by the base name, so `/usr/bin/git` counts (B9). A mark that is the value of an option in `GIT_OPTS_WITH_VALUE` stays when the first `check()` found a plain command word behind it (B10 to B14). Else `grep` becomes the value and `commit` the command. With no plain word there it goes away (B15). The walk looks back at one word at most: the cost is linear in the length of the command (T4).
  5. Not sure, and `shell`: `attempt()` each heredoc text (FR-004). For an unquoted end word, `scan` gives the text as the inner shell gets it: with no backslash in front of `$`, a backtick and a backslash (S14 to S18). `inside()` still reads the text as it is written (J21).
- `main()` calls `attempt(command)` when the command has a git word and a substitution or a `<<` in its joined text, else `read(command)` (FR-002; D23 b). The git word is looked for in the command, in its joined text, and in the text with each backslash in front of a line break taken out: a backtick pair or a heredoc takes one away before the inner shell joins the lines (S23, S24).

The proof replaces today's answer in step 2: `read()` does not run, so there is nothing to take back. Each other step can only add a stricter answer, because `note()` never goes down.

### 4. `proven(part)`: the one place that can free a command

A plain function at module level: `True` or `False` for the whole tree. It is `True` when all of these hold:

| Condition | FR | Row where only it fails |
|-----------|----|-------------------------|
| a substitution or a heredoc is there | FR-006, D9 | P1 |
| each command is read exactly: git | FR-007, FR-008 | P3 to P7 |
| each command is read exactly: no word of a git command that is not read-only starts with `-` and has a `*`, `?` or `[` in it. `--har[d]` is `--hard` when a file has that name | FR-007 | P49 |
| each command is read exactly: no word of a git command, also around `-C`, holds a brace expansion (`BRACES`): `{`, then a `,`, a `..`, another `{` or `},`, and then a `}`. `stash@{0}` and `${a}..${b}` are none | FR-007 | P46 |
| each command is read exactly: an assignment, each name of a `for`, and each word that is `<name>=` in any command (`export`, `declare`, `typeset`, `local`, `readonly` and `env` are no special case, and `command export PATH=a` counts too). A brace expansion can make the name: a name with braces in front of a `=` counts, and a listed name behind a `{` or a `,` | D13, D22 | the `PROGRAM_NAMES` and `SETTERS` rows, P21, P22, P48 |
| each command is read exactly: a plain name (letters, digits, `_`, `.`, `/`, `:`, `-`, and `[`, in any name) | FR-007 | P8, P9; P17 for the `[` |
| each command is read exactly, git too: no word `{`, `]]`, `fi`, `done` or `esac`, and no word with more `}` than `{`, but as its last word. Behind such a word `zsh` can start a new command | FR-007, R7 | P17 to P20 |
| a git word in a command that is not git, not on the no-run list and not an assignment | FR-007 | P10 |
| the same in each nested part | FR-006 | P11 |
| git text in a heredoc or an argument, also an argument of git, and a command that is not no-run | FR-006 | P12 to P16, P23 |
| git text, and a form that runs a value | D12 | V1 to V63 |
| no git command judged by its folder (`pull`, `merge`, `cherry-pick`, `revert`, `am`, `add`) with a `cd` or `pushd` behind a loop word, `()`, `trap`, `eval` or `alias` (`RUNS_LATER`, then `FOLDER_MOVE` behind it in the text) | D22 | P24 to P27; `test_041_a_move_in_a_loop_is_no_proof` |
| no git command judged by its folder with a `..` (`PARENT`) behind the first `cd` or `pushd` (`FOLDER_MOVE`) in the text. `check()` follows each `cd`, also one that does not last: in `( )`, in front of a `\|`, or behind a false `&&` | FR-001 | the `SHORT_MOVES` and `LASTING_MOVES` rows; `test_041_a_move_that_does_not_last_is_no_proof` |
| no git command judged by its folder with a `switch`, `checkout` or `symbolic-ref` (`BRANCH_MOVE`) anywhere in the text, also in a substitution at any depth, behind a `\|` or `&`, or in a loop. The shell can run it before the command or at the same time, and the guard judges it at its place in the text. A `cd` does not count here: it does not come out of a substitution or a pipe | FR-001, FR-011, D22 | P44, P47, W44 to W47 |
| a text names git (`names_git`): `git` with no `.` or `-` in front, or as the end of a default value (`${GIT:-git}`, `${GIT-git}`), and no word character, `.`, `:`, `/` or `-` behind it, in the text as written, with its line joins out, and each of the two with quotes and backslashes taken out | D23 a, FR-001 | P32 to P43; P45, W48 to W51 for the line join |
| in `attempt()`, not in `proven()`: the command is not from a Stratum agent with the word `add` in it. The agent rule needs the folder, and the exact reading does not know the folder of `cd "$(...)"` | FR-001 | `test_041_agent_add_in_an_unread_folder_asks` |

`esac` is not on the no-run list. It is in the row about the words that end a command (`ZSH_COMMAND_ENDS`).

The value forms are one pattern over the words of a command, with each blank inside a word taken for `_`, so that a word border is a blank and nothing else. Only `printf` and `git grep` have a part of their own in it. `test`, `[`, `[[`, `sort` and `rg` are not on the no-run list (D18), so with git text each of them is a command that can run it, in every form (V13 to V17, V20 to V23, V33 to V37, V45, V46, V48). Without git text they cost nothing: their name is plain. An assignment to a name of three or more capital letters or `_`, and a `for` over one, is a value form too: `zsh` works out `SECONDS="$x"` and about 20 other names as a number (V52 to V56).

It keeps two flags for the tree: `text` (git text stands in a heredoc or in an argument; `git_text` in the code) and `runs` (a command can run a text; `can_run` in the code). Both together mean no proof. P10 needs no line of its own: such a command sets both flags. A mark in front of `git` does not hide it, so `$(true)git` counts (W32).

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
- **S2. Fail closed (T002)**: an exception of the scanner is a question when the command has a substitution (FR-009). Without a substitution, today's answer stands (research K2). An error in today's reader itself behaves as today.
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
| Test coverage per requirement | CONCERN | F2, F4, F6 |
| Breaking changes | PASS | none |
| Security and privacy | FAIL | F1, F3, F5 |

"Throwaway build" is the build of research R1. One change clears the FAIL: the rule of F1, or the user's decision to accept that form.

F1. plan.md:89 (HIGH, FR-001) `git pull`, `merge`, `cherry-pick`, `revert` and `am` are judged with the folder and the branch at their place in the text. In a function or a loop they run later, behind a `cd` or a `switch` that stands further on. `up() { git pull; }; cd <other repo> && up && echo "$(basename "$PWD")"` pulls in the other repo: today asks, the throwaway build gives no question. The same for `for i in 1 2; do echo "$(basename "$PWD")"; git pull; cd <other repo>; done`. No row, no word of G4 and no known limit names it, and the generator runs only pushes. Not likely, but an agent can write it by accident. With no quotes in the `$(...)`, today gives no question either. -> No proof when the script has a loop or a `()`, and one of these five commands stands in front of a `cd`, `pushd`, `git switch` or `git checkout`. Add both commands to `NEVER_WEAKER`. Tried in a scratch copy: 6 lines, all answers of the matrix stay, and `git pull && cd sub && echo "$(git log -1 --format="%s")"` stays free. SC-003 was not measured with it. Or the user accepts the form as a known limit.
F2. plan.md:69, plan.md:113 (MEDIUM, FR-001, FR-011) Two rules have no row that goes red without them. (a) "The reset goes back to the answer from before this `read`": today's line sets it to none, so a move word for word is wrong. Then `git push --force origin main; echo "$(echo "$(ls "a b")" | "$y")"` gets no question, and each row of the matrix stays green. An independent build of the generator saw it with the seeds 41 and 43, not with 42 and 44. (b) A branch change two levels deep: ``echo `echo "$(git switch $b)"`; git merge x``. -> Add (a) to `NEVER_WEAKER` with `both(NO_PARSE, FORCE)`, and (b) to `FOLDER` with `MERGE`.
F3. decisions.md:24, spec.md:148, research.md:79 (MEDIUM) D17 and the spec say that two forms stay weaker than today. K3 is a third one: a heredoc that writes `git push --force` into `.git/hooks/post-index-change`, then `git status`. Today asks, the throwaway build gives no question. -> Decision of the user at "OK to build?": accept K3 too. Name it in D17 and in the Assumptions of the spec.
F4. quickstart.md:83, tasks.md:74, spec.md:141 (MEDIUM, SC-003) T012 looks only at the commands that got a stricter answer. Nobody looks at the 460 that got a weaker one, and that is the unsafe direction. -> In T012 the session also looks at each command with a weaker answer that has a guarded git command in its text (`push`, `reset`, `clean`, `add -A`, `merge`, `pull` and the others), and writes the count and "right" or "wrong".
F5. research.md:81 (LOW, FR-013) K5 speaks of 300 heredocs. With a `$(...)` in each one (`bash <<E`, `$(bash <<F ... F`, `)`, `E`), the time doubles with each level: 9 levels need 5 seconds and 10 need 10.4, and the hook has 10. Then there is no answer, and today asks in 0.01 seconds. Nobody writes this by accident. -> Correct K5, or count the levels over `attempt()` of a heredoc text and give up.
F6. contracts/test-matrix.md:369, contracts/test-matrix.md:370 (LOW, FR-013) `T5` needs 0.5 to 0.7 seconds here, and the limit is 2. A CI machine that is three times slower fails it. -> Use fewer words in `T4` and `T5`, and see that they still go red with the slow search.

Checked for this section: 348 answers of the matrix with the proof on, and the rows of US1 with it off (all right); rows M1 and M2 and the agent rule through the real fixtures; 17 old tests that the tasks name; about 21,000 random scripts from pieces that agents write (no push and no `git add -A` ran with a weaker answer); the generator, built again from its contract, on 8 seeds and for 100 seconds (4,313 commands, none weaker). Not checked: SC-003 on the real commands, the full old suite, and the 600 seconds of T012.
