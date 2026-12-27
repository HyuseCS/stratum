# Research: 041-guard-substitutions

Each fact below was run on 2026-12-26 or 2026-12-27: `bash` 5.3.20, `zsh` 5.9.3, `git` 2.98.0, `ripgrep` 16.0.0, with a fake `git` in a temp folder, or with a real `git` in a new temp repo for R3. "Runs" means that a fake `git push --force` was really started.

## R1. The design holds

- Decision: three plain functions (`cut`, `inside`, `scan`), one proof function (`proven`), and four small local functions in `main()` (`read`, `aside`, `answer`, `attempt`).
- Rationale: the final build has 1,051 lines, 288 more than today (346 added, 58 removed; SC-006: under 293). A throwaway build of the first version had 995 lines, 232 more (289 lines new or changed, 57 gone). The matrix was run on the build with D18. Its second pass (D19) is gone: D22 replaced it. The counts in this bullet and the next were measured before D22 and D23; the final counts are in "Measured in Build". The generator with seed 41 and the old tests that T009 names were run with D18, before D19, which can only add a question. The long runs, the full old tests and the special names were run on the build before D18 ("the last build" below). D18 takes proofs away. It gives a new one in two cases: `git grep` with `--count` or `--color`, and, with no git text, a command name with a `[` in it. Results:
  - Each row of [contracts/test-matrix.md](contracts/test-matrix.md) gives the answer in the table, 353 answers, with the proof on. With the proof off, each row that US1 checks also gives its answer.
  - `tests/test_git_guard.py` against it: 252 tests, 8 rows fail, and they are the 5 rows of H2 and the 3 rows of `test_ng52` that FR-019 names. With the proof off, as after US1, all 252 pass.
  - The generator of [contracts/generator.md](contracts/generator.md), with the forms of R7 and R8 in it, for 300 seconds with a new seed on the last build: 4,049 commands, 2,390 ran a guarded command, none with a weaker answer or no question. A run of 600 seconds on the build before it: 13,207 commands, none. An earlier run found one command with no question. It is K6 below, and the generator leaves it out.
  - A fuzz of random shell tokens for 320 seconds on the last build, more than half of it on the value forms of R8: 732,157 commands. In 18,760 of them the build was silent and today asks, and none of these ran the push. The runs before it, about 9 million commands, found forms of F2 to F8 of R7, one or more in each run.
  - Taking a condition out of the build turned at least one row red, for each condition of FR-007, FR-010, D12, D13 and R7, and for each word of the patterns. T4 and T5 go red by time: 4.0 and 2.4 seconds with a search in all words before, 0.3 without. One condition gives the same answer when it is out: "the heredoc has no end" (G2). Without the check, the next line raises an error, and that is a give-up too. The early stop of D9 in `answer()` is held by row W43.
  - SC-003 on the throwaway build, 29,136 real commands: 460 fewer questions and denials (425 questions and 35 denials gone), 7 stricter answers (5 with a new question, 2 from a question to a denial), the slowest command 0.12 seconds. Before the `SETTERS` rule it was 469 fewer. The rules for a git word in an argument of git, for `test` and `[`, for redirect targets, and for names in capital letters change no real command. Before the rules of R7 it was 472 fewer and 6 stricter. The limits are 400 and 15. T012 measured the final build: see "Measured in Build".
- Alternatives considered: the class of the test build (293 lines, two readings of each nested body); a new shell parser in place of today's reader (D1 rejects it).

## R2. Forms that run the text of a value (D12)

`x='PATH[$(git push --force)]'` or `x='$(git push --force)'`, then the form. The name in front of `[` must be set: `bash` also works out `a[...]` with no `a`, `zsh` does not. Before 2026-12-27 the probes used `a[...]`, so they missed forms of `zsh` (V49 to V56).

| Form | bash | zsh | In the matrix |
|------|------|-----|---------------|
| `${(e)x}` | error | runs | V1 |
| `${x@P}`, also in heredoc text | runs | error | V2, V3 |
| `${!x}` | runs | error | V4 (new) |
| `${(P)x}` | error | runs | V1 covers it: each `${(` |
| `${b[x]}`, `${s:$x}` | runs | runs | V5, V6 (new) |
| `$b[$x]` | no | runs | V7 (new) |
| `$((x))`, `$[x]`, `((n=x))`, `for ((...))`, `$((x))` in heredoc text | runs | runs | V8 to V12 |
| `[[ $x -eq 1 ]]`, `[[ -v $x ]]`, `test -v "$x"` | runs | runs | V13, V16, V17 |
| `[ "$x" -eq 1 ]`, `test "$x" -eq 1` | no | no | V14, V15: D12 names them, and the same pattern covers them |
| `printf -v "$x" y` | runs | runs | V18 |
| `printf %d "$x"` | no | runs | V19 (new) |
| `b[x]=1`, `let n=x` | runs | runs | V27, V28: no plain name, or no no-run command |
| `echo a > "$((x))"`: a redirect target. The same with each other form of this table | runs | runs | V29 to V32 |
| `[[ a == a && cat -eq 1 ]]` with the value in `cat` | runs | runs | V33, V34 |
| `[ $o "$x" ]`, `printf $o "$x" y` with `o=-v`, `test {-v,"$x"}` | runs | runs | V35, V36, V38, V40 |
| `printf -v"$x" y` | runs | no | V39 |
| `{b[x]}>f` | runs | no | V41 |
| `b=(echo [x]=1)` | runs | runs | V42 |
| `$~y`, `$^~y` with `(e:...:)` in the value | no | runs | V43, V44 |
| `$*[x]`, `$@[x]`, `$![x]`, `$?[x]`, `$-[x]`, `$#b[x]`, `$+b[x]`, `$=b[x]`, `$=~b[x]` | no | runs | V49 to V51 |
| `OPTIND="$x"`, `RANDOM="$x"` | runs | runs | the `PROGRAM_NAMES` rows |
| `SRANDOM="$x"`, `HISTCMD="$x"`, `BASHPID+="$x"` | runs | `HISTCMD+=` only | the `PROGRAM_NAMES` rows, V52 |
| `SECONDS="$x"`, also `LINES`, `COLUMNS`, `SHLVL`, `UID`, `EUID`, `GID`, `EGID`, `ERRNO`, `HISTSIZE`, `SAVEHIST`, `LISTMAX`, `MAILCHECK`, `KEYTIMEOUT`, `FUNCNEST`, `TRY_BLOCK_ERROR`, `TRY_BLOCK_INTERRUPT`; with `+=` also `ARGC`, `LINENO`, `PPID`, `TTYIDLE`, `ZSH_SUBSHELL`, `status`. The first group also as a name of a `for` | no | runs | V52 to V56 |
| `${x@A}`, `${x@E}`, `${#x}`, `${x%%y}`, `case $x in`, `{1..$x}`, `head -n "$x"`, `cd "$x"`, `y=$x[1]` | no | no | none |

- Decision: one pattern over the words of a command. It names what is allowed in `${...}` (`${name}` and `${#name}`, and `${name` followed by `-`, `=`, `+` or `?`, with an optional `:` before it, or by `#`, `%`, `/`, `^` or `,`), and takes each other `${...}` as a form that runs a value. It counts only when git text stands in the script. A loop with `((i++))` and no git text costs nothing (Q8).
- Rationale: the allowed list is shorter than the list of bad forms, and a form that nobody thought of falls on the safe side.
- Alternatives considered: name each bad form (the test build has none of them: V1 to V10 and V12 to V23 got no question there).
- Decision: with git text, an assignment to a name of three or more capital letters or `_` (or to `status`), and a `for` over one, counts as a value form. Rationale: 235 special names were tried, and each one of `zsh` that works out a number has this shape; a new version of a shell can add one. No real command of SC-003 changes with it. Rejected: a list of the 24 names (it gets old).

## R3. Commands of the two lists that start a program

| Form | Runs | Rule |
|------|------|------|
| `rg --pre <p>`, `rg --hostname-bin <p>` | yes | V20, V21 (the second one is new): `rg` is not on the no-run list |
| `sort --compress-program <p>`, also `--comp=<p>` | yes | V22, V23: `sort` is not on the no-run list |
| `git grep -O<p>`, `-lO<p>`, `--open-files-in-pager=<p>`, `--op=<p>` | yes | V24 to V26: each option group with `O`, each long option that starts with `--op` |
| `git diff --ext-diff`, `git log -p --ext-diff`, `git log -p --textconv`, `git cat-file --textconv`, `git diff --output=<f>` | no, without a setting in the git config | none |
| `date`, `tee`, `jq` | no option for it in the help of the three | none |
| `PAGER=<p> git log`, `export GIT_PAGER=<p>; git log` with no terminal | no | D13 names them, so they stay on the list |
| `path=(<dir> $path)`, `path+=<dir>` in zsh | yes | D13, the `PROGRAM_NAMES` rows |
| `functions[ls]='...'` in zsh | yes | no plain name, so no proof |

- Decision (D18): `rg` and `sort` leave the no-run list, and so do `test`, `[` and `[[` (R8). `git grep` and `printf` have a pattern. Measured: no answer changes on the 29,136 real commands. Accepted: with git text in the command, a harmless `rg` or `sort` keeps today's answer too.
- Alternatives considered: a pattern for each form. It was the longest part of the proof. `printf` off the list too: 5 more denials on the real commands.

## R4. `E)` can end a heredoc

- Fact: in `x=$(cat <<'E'`, a text, `E)`, `bash` ends the heredoc at `E)` with a warning and runs the lines behind it. `zsh` gives an error. A scanner that waits for a line with only `E` takes the commands behind it for text: `x=$(cat <<'E'\nfoo\nE)\ngit push --force\ny=$(cat <<'E'\nbar\nE\n)`.
- Decision: a line that starts with the end word and has a `)` behind it is a give-up (G20).
- Rationale: people do write `EOF)`. One more group in the pattern for the end word.

## R5. What stays a known limit

- K1. `git $'push' --force` alone gets no question, as today. It has no substitution and no heredoc (D9).
- K2. When the scanner gives up and the command has no substitution, today's answer stays (FR-009). Two odd quotes can still hide a command there.
- K3. A heredoc that writes a git config file, `.gitattributes` or a git hook, and then a read-only git command that uses it (`diff.external`, `core.fsmonitor`, `textconv`, `post-index-change`: each one runs). The proof takes such a command for a note and a read. Rejected: a rule for these file names, because a redirect target is gone before `check()` sees the words. Same kind as D15. Accepted in D17.
- K4. A command with some thousand git parts needs more than 10 seconds, as today (040, D66 item 8). It costs 2 milliseconds for each git part: 600 parts need 1.3 seconds.
- K5. Closed. Heredocs for a shell, one in the other, with a `$(...)` around each: the time doubled with each level, and about 10 levels reached the 10 seconds of the hook. Then there was no answer, and today gives one at once. Now one command gets at most 64 calls of `attempt()`. Behind that `attempt()` raises, so today's reader reads the text and the guard asks. 12 levels need 0.4 seconds, 20 levels 0.6 and 39 levels 0.6 (T7). What stays: a command with more than 64 heredocs for a shell and a substitution asks, also a harmless one. 3 heredocs side by side in each of 5 levels need 6.6 seconds, under the limit of the hook.

- K6. A heredoc text becomes a value, a later form runs the value, and the git command in the text has a `$( )` between `git` and its command word: `a[$(git -C $(echo .) push --force)]` in a `cat` heredoc, then `${b[x]}`. No question, as today: there is no proof, but today's reader does not see the command, and a text that goes to `cat` is not judged as a command. Rejected: judge each heredoc text that has no proof, because then each note beside a `make` is read as commands.

- K7. The output of a substitution without quotes splits into words: `git -C $(echo . push --force) status` runs a push. No question, as today. The same when the output is empty: `git -C $(true) sub push --force` runs a push in `sub`, and the guard reads the command word `sub`. No question, as today. The guard reads what is written, not what a command prints. Same kind as D15.
- K8. The short forms of `zsh` with no substitution and no heredoc: `if [[ a == a ]] git push`, `{ echo a } always { git push }`. No question, as today (D9). With a substitution or a heredoc in the command there is no proof, so today's answer stays (R7, F7).

- K9. In `zsh`, a quoted `{` with the closing `}` right behind it: `y="$(echo "a")"; if { echo '{'} git push`, also with `\{` in place of `'{'`. Today asks here only because it cannot read the words in front, and the new guard gives no question. After the quotes are gone, the word is `{}`, as in `find -exec`. Rejected: a rule over the text before the quotes go. Tried: it makes 5 more real commands ask (SC-003), and nobody writes this form by accident. Accepted in D17.

- K10. A name of D13 that is set in another way than by an assignment: `${PATH::=.}` in `zsh`, `read PATH`, `printf -v PATH .`, `select PATH in ...`, and then a `$(git ... status)`. The new guard gives no question. Today asks only when it cannot parse the command. Same kind as D15. Accepted in D17.

- K11. A heredoc for a reader that the pattern for a shell word does not know: `$SHELL <<E`, `sudo su <<E`, or `python` that calls a shell. A git command that stands plain in the text still asks. One inside `"$(...)"` does not, as today.

- K12. `zsh` forms that change a program or the folder in a way the guard does not know: `aliases=(ls 'git push')`, `galiases=(...)`, `commands=(cat /usr/bin/sh)`, `chdir /tmp`, `if (( 1 )) cd /tmp`. The new guard gives no question when the rest is proven. Today asks only because it cannot parse the command. Same kind as D15: nobody writes them by accident. Accepted in D24.

- K13. A comment or a heredoc in a subshell, a comment in an array, and `case` in a substitution ask when git and a `$(...)` stand in the call. Today gives no question for some of them. This is the known cost of the give-ups (R7, FR-010).

K2 and K3 get a `ponytail:` comment in the code.

## R6. The proof as a step in front

- Decision: `proven()` runs before `read()`. With a proof, `read()` does not run.
- Rationale: the spec says "the exact answer in place of today's answer". With no answer made first, there is nothing to take back, and a proven command costs what it costs today.
- Alternatives considered: run `read()` always and drop its answer on proof (the test build): one more save and restore of five values.

## R7. Where the scanner and the shell read a line in two ways

Each form ran a push while an earlier throwaway build gave no question and today's guard asks, but F9 (there the build gave a weaker answer than with the proof off) and F10. Found by a probe of the coordinator session, by a list of 298 forms with 4 beginnings each, and by a fuzz of random tokens.

| Code | Form | Shell | Rule | Rows |
|------|------|-------|------|------|
| F1 | `{((n=1 << E ))`, `!((n=1 << E ))`: `((` that is not behind a blank | both; `!((` in bash | each `((` is arithmetic | W16, W17, Q12 |
| F2 | `((;git push;a[1))`: with an open `[`, zsh reads `((` as two parentheses | zsh | a git word in the text of `((...))` or `$((...))` is a give-up | G29, W24 |
| F3 | `((1))#>'x`: a comment starts right behind `((...))` | both | a `#` behind `)` is a give-up | G25, W18 |
| F4 | `echo (#i)foo`, `echo *(N)#x`, `echo a( # $(git push)`: a `#` in or behind parentheses is a part of a glob | zsh, the first two with `extendedglob` | a `#` in open parentheses or behind `)` is a give-up | G25, G26, W19 to W22 |
| F5 | `echo $[ # $(git push) ]`: no comment in `$[...]` | both | a `#` in an open `[` is a give-up. A `]` with no `[` in front does not count | G27, W23 |
| F6 | `x=(`, a line break, `cat <<E`; `cat <<E; x=(echo > b)`: bash drops the line with the bad array, and runs the heredoc text as commands | bash | a heredoc in open parentheses, and an array with an operator or a parenthesis in it, are a give-up | G28, G30, W25, W26 |
| F6b | `a=()echo git push`: the word goes on behind the array, so `git` is the command | bash | a word that goes on behind an array is a give-up | G31, W27 |
| F6c | `cat <<E =(echo`, a line break, `git push`, `)`: zsh reads the heredoc behind the `)` | zsh | a line break in open parentheses behind a `<<` on the same line is a give-up | G32, W34 |
| F7 | `if [[ a == a ]] git push`, `{ echo a } always { git push }`, `if [[ a ]] { echo a } else { git push }`, `if { echo a} git push`, `if if true; then echo a; fi git push` | zsh | a command is not read exactly when a word that is not its last is `{`, `]]`, `fi`, `done`, `esac`, or has more `}` than `{` | P17 to P20, W28 to W31c |
| F8 | `time ! $(true)git push`, `- $(true)git push`: the mark hid the word `git` from the proof | both; `-` in zsh | the proof looks for a git word with each mark taken for a blank | W32 |
| F9 | `bash -c "$(cat <<'EOF' ... EOF)"`: the part with `cat` had a proof of its own | both | the text goes to a shell: `bash` is a command that can run a text, and the heredoc holds git, so the command gets no proof, and its heredoc is judged | W33 |
| F10 | `cat ${x:-<(git push)}`: today gives no question either | bash | `<(` and `>(` in a `${...}` without quotes are cut too (FR-003) | J19 |

- Decision: a give-up for F2 to F6c, not a second way to read the form. A give-up costs a question only when the command has a git word and a substitution. All the rules of this table together change the decision of 4 of the 29,136 real commands (R1).
- Tried, no difference that hides a command: `coproc`, `function f {`, `() { }`, `select`, `time (`, `time -p`, `$"..."`, `>&`, `&>`, `&|`, `&!`, `>!`, `|&`, `;&`, `;;&`, `;|`, `foreach`, `repeat`, `for i (a)`, `case a { }`, a line break in `$(...)`, `<(...)`, `${...}` or quotes behind `<<E` on the same line, two heredocs on a line, a heredoc in a heredoc line, `rcquotes`, `cshjunkiequotes`, `ignorebraces`, glob qualifiers with `e:` and `+`.
- A carriage return, a form feed or another odd blank behind the end word of a heredoc is a part of the end word for the shell. `segments()` already raises for it in each command of more than one line, so it is a give-up with no rule here.

## R8. Where a word or a value can get lost on the way to `proven`

Each place between the script and `proven` where something is dropped, joined, cut or changed. "Probed" means: run in real `bash` and `zsh` with the text of R2 in a value (159 forms, 109 of them ran a push).

| Code | Place | What gets lost or changes | Why it is safe, or which rule holds it |
|------|-------|---------------------------|----------------------------------------|
| L1 | `scan`: a line join between words | it goes away | the shell does the same. In a word or in quotes: give-up (G16, G17) |
| L2 | `scan`: a comment | its text | the shell does not run it. Where a shell can read it as a word: give-up (R7, F3 to F5) |
| L3 | `scan`: `<<E` and the end word | the operator | the text goes into the heredoc texts. `0<<` and `{fd}<<`: give-up (G4, G5) |
| L4 | `scan`: a heredoc text with a quoted end word | it is no command, only text | each git word in it sets `text`. Value forms in it do nothing until a command runs the text, and that sets `runs` |
| L5 | `scan`: a heredoc text without quotes | each `"` in it | a value form in it still shows: `"$((x))"` and `'${x@P}'` (probed), V3, V12. A quote in `${...}`: give-up (G14) |
| L6 | `cut`: the text of `$((...))` and `((...))` | all but the marks | `$[` stays and is a value form. A git word in it: give-up (G29). An assignment in it, such as `((OPTIND=x))`, sets `runs` too |
| L7 | `cut`: the backslashes of a backtick pair | one level | the shell does the same (J18) |
| L8 | `cut`: a body becomes a mark | what the body prints | not known to the guard: K7. As a command name: no plain name (P8). As an option of `printf` or `git grep`: a mark has a `$`, so the patterns of L17 hold it. As an option of `[`, `rg` or `sort`: L16, L17 |
| L9 | `segments`: a redirect target | the whole target | it comes back in the last `:` command, with its quotes (J16, J20, V29 to V32). Checked on 160,578 random scripts: each substitution stands in the commands one time |
| L10 | `segments`: the number or `{fd}` in front of a redirect | a number | a number runs nothing. `{b[x]}>f` works out `x` in `bash`: V41 |
| L11 | `segments`: the quotes | whether a word was quoted | the patterns then see more forms, not fewer: a quoted `'-eq'` or `'${x@P}'` counts too. Three cases turn the other way: a quoted `]]` (L13), a quoted `{` (K9), and splitting (L15) |
| L12 | `segments`: a backslash, `$'...'`, `$"..."` | how a word is written | `\eval` is `eval`, as in the shell. `$'\x2dv'` keeps its `$`, so the rules of L16 hold it. A git word written as `$'git\x20push'` is no git word for today's reader either |
| L13 | `segments`: `[[ a && b ]]` cut at `&&`, `||`, `(`, `)` or a line break | the second half stands as a command of its own | `[[` is not on the no-run list (V33, V34). A half that looks like `cat -eq 1` is then harmless |
| L14 | `segments`: an array cut at `(` | each first element stands as a command | an element that is not on the no-run list sets `runs`. `b=(echo [x]=1)` works out `x`: V42. A word behind the `)`, an operator in the array: give-up (R7, F6) |
| L15 | the shell splits `$x` without quotes into more words | the guard sees one word | only a command that takes options from its words can run one: L16, L17. `echo`, `cat`, `head` and the others run none (R3) |
| L16 | `test`, `[`, `[[` | the operator can come from `$o`, `$(...)` or `{-v,$x}` | none of the three is on the no-run list (V13 to V17, V35 to V37) |
| L17 | `printf`, `rg`, `sort`, `git grep` | the option or the format can come from `$o` or `{..}` | `printf`: the format must be plain text with only `%s`, `%b`, `%q`, `%%` (V18, V19, V38 to V40). `git grep`: a `$` or a `{` in any word is a value form (V47). `rg` and `sort` are not on the no-run list (V45, V46, V48) |
| L18 | `segments`: `*(e:...:)`, `*(+f)` and other glob code of `zsh` cut at `(` | the code stands as a command | its first word is no plain name or not on the no-run list (probed). From a value it runs only with `$~y` or `${~y}`: V43, V44, and each odd `${` |
| L19 | `$name[`, `$1[`, `$_[`, `$*[`, `$@[`, `$![`, `$#b[`, `$+b[`, `$=~b[` | nothing | `zsh` works out the subscript of each. A `$`, any signs, a name or none, and a `[`: V7, V49 to V51 |
| L20 | `proven`: `if`, `then`, `!`, `{` and so on in front | the words | the command behind them is read |
| L21 | `proven`: `for` | that it sets a variable | each name behind `for` is checked like an assignment (P21, P22) |
| L22 | `proven`: the words are joined with blanks | the borders of the words | a blank in a word becomes `_` for the value forms. For a git word, more is found, not less |
| L23 | `proven`: a mark in front of a word | `$(true)git` | the mark counts as a blank (W32) |
| L24 | `proven`: the words behind `git` | git text in an option such as `--format="git push"` | it counts as git text (P23). No real command of SC-003 changes with it |
| L25 | an assignment | an attribute of the variable | `typeset -i` is not on the no-run list. The names that have a program behind them from the start: `PROGRAM_NAMES`. The names that have a number: V52 to V56 |
| L28 | `export PATH=.`, `env PATH=.` and so on | that it is an assignment | the name rule looks at each word of a command, so `export`, `declare`, `typeset`, `local`, `readonly` and `env` are no special case (D22; the `SETTERS` rows). It keeps today's answer for 9 more real commands |
| L26 | `${y:=...}`, `${y::=...}` | that it sets a variable | a name with a number behind it always has a value, so `:=` does nothing to it (probed for `OPTIND`, `RANDOM`). `::=` is a value form. With no git text, a listed name set this way: K10 |
| L29 | `proven` and `check`: the order in which commands run | a loop runs again from its start, and a function runs where it is called, so a `cd` or a branch change can come before a `git pull` or `merge` | a git command judged by its folder, with a move behind a loop word, `()`, `trap`, `eval` or `alias`, is no proof (D22): P24 to P27. There is no second pass (D19 was replaced) |
| L27 | a function, `alias`, `eval`, `set`, `setopt`, `typeset`, `source` | what they change | not on the no-run list, so git text and one of them is no proof. Without git text they are programs that the guard does not know (D15) |

- Decision (D18): `test`, `[` and `[[` leave the no-run list, in place of a list of their dangerous shapes. Eight shapes of the list "a number test, `-v`, or a `[[` with no `]]` at its end" got past it (V34 to V36 are three of them). With git text in the command, a `[ "$x" = "a" ]` now also keeps today's answer. In SC-003 no real command changes with it.
- Found by this table and not by the reviews before: V32, V34 to V36, V38 to V47, V49 to V56, P22 and the `SETTERS` rows.
- Each word that `proven` lets pass (the no-run list, the words in front, no word at all, `git status` and `git log`: 46) was also run with 34 forms of a value behind it, in both shells. The guard was silent for none that ran the push where today asks.

## Measured in Build

2026-12-27, on the guard with D27. The guards of `cefe660`, `51e0dc2` and `76f0aba` were measured before it. D25, D26 and D27 changed no answer of the 29,136 commands.

SC-003, 29,136 real commands, against the guard of `df9790c`:

| | Before | After |
|---|---|---|
| No question | 26,385 | 26,830 |
| Question | 2,172 | 1,758 |
| Denial | 579 | 548 |

- 451 commands lost their question (418) or denial (33). The limit is at least 400.
- 8 commands got a stricter answer. The limit is at most 15. The session looked at each one. Two are right: a real `git add -A` that had a question is now denied. Six are give-ups: a heredoc text or a `bash -c` text that holds `git` and that the scanner cannot read.
- 94 of the 451 have a guarded git command in their text. The session looked at each one: all right, 0 wrong. They are reads (`merge-base`, `remote get-url`, `ls-remote`), a `fetch`, notes that name git, and commands that get no question alone.
- Check by program: the 451 hold 1,167 git commands. Each one alone gets no question from the guard of `df9790c`.
- No crash. The slowest command needs 0.08 seconds.

SC-004: `ST_FUZZ_SECONDS=600`, seed 1798363856, `bash` and `zsh`, with `force_push` on `deny` (D25): 17,864 commands, 10,777 ran a guarded command, 1,267 were quiet by proof, and none ran with a weaker answer. No process stayed. The runs on the guards of `51e0dc2` (seed 1798349957, 15,649 commands) and `76f0aba` (seed 1798358565, 16,458 commands) found none too, but the reviews then found forms that were not in the word lists. So a green run shows only that the forms in its lists are right. The forms of D26 and D27 are in the lists now, but for the branch change, the glob character, the program name in braces and the deep nesting. These have rows in the matrix only.

Three runs on the guard of `cefe660` came before it. There a force push was only a question, so they show that no guarded command ran with no question, and nothing about a denial. The first: seed 1798344004, 15,466 commands, 9,261 ran a guarded command, 1,158 were quiet by proof.

The second, at Close, failed after 384 seconds, by a fault of the test: a random script called itself without end, and the time limit counted as a failure. The guard was not asked about that command. Now the test reads the log also after the time limit and compares the answers (`contracts/generator.md` G1, step 5). The third, seed 1798346250: 11,639 commands, 7,042 ran a guarded command, 785 were quiet by proof.
