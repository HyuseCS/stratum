# Research: 041-guard-substitutions

Each fact below was run on 2026-12-26: `bash` 5.3.20, `zsh` 5.9.3, `git` 2.98.0, `ripgrep` 16.0.0, with a fake `git` in a temp folder, or with a real `git` in a new temp repo for R3. "Runs" means that a fake `git push --force` was really started.

## R1. The design holds

- Decision: three plain functions (`cut`, `inside`, `scan`), one proof function (`proven`), and four small local functions in `main()` (`read`, `aside`, `answer`, `attempt`).
- Rationale: a throwaway build of it has 984 lines, 221 more than today (275 lines new or changed, 54 gone; SC-006: under 293). Results:
  - Each row of [contracts/test-matrix.md](contracts/test-matrix.md) gives the answer in the table, 280 answers, with the proof on. With the proof off, each row that US1 checks also gives its answer.
  - `tests/test_git_guard.py` against it: 252 tests, 8 rows fail, and they are the 5 rows of H2 and the 3 rows of `test_ng52` that FR-019 names. With the proof off, as after US1, all 252 pass.
  - The generator of [contracts/generator.md](contracts/generator.md), with the forms of R7 in it, for 600 seconds on the last build: 13,207 commands, 7,852 ran a guarded command, none with a weaker answer or no question. A run before that found one command with no question. It is K6 below, and the generator leaves it out.
  - A fuzz of random shell tokens for 300 seconds on the last build: 1,357,584 commands. In 13,470 of them the build was silent and today asks, and none of these ran the push. The runs before it, about 7 million commands, found forms of F2 to F8 of R7, one or more in each run.
  - Taking a condition out of the build turned at least one row red, for each condition of FR-007, FR-010, D12, D13 and R7. The early stop of D9 in `answer()` is held by `WorkerPushTest.test_own_branch_push_passes`.
  - SC-003 on the throwaway build, 29,136 real commands: 469 fewer questions and denials (433 questions and 36 denials gone), 7 stricter answers (5 with a new question, 2 from a question to a denial), the slowest command 0.06 seconds. Before the rules of R7 it was 472 fewer and 6 stricter. The limits are 400 and 15. T012 measures the real build.
- Alternatives considered: the class of the test build (293 lines, two readings of each nested body); a new shell parser in place of today's reader (D1 rejects it).

## R2. Forms that run the text of a value (D12)

`x='a[$(git push --force)]'` or `x='$(git push --force)'`, then the form:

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
| `${x@A}`, `${x@E}`, `${#x}`, `${x%%y}`, `case $x in`, `{1..$x}`, `head -n "$x"`, `cd "$x"`, `y=$x[1]` | no | no | none |

- Decision: one pattern over the words of a command. It names what is allowed in `${...}` (`${name}` and `${name` with `-`, `=`, `+`, `?`, `#`, `%`, `/`, `^` or `,`), and takes each other `${...}` as a form that runs a value. It counts only when git text stands in the script. A loop with `((i++))` and no git text costs nothing (Q8).
- Rationale: the allowed list is shorter than the list of bad forms, and a form that nobody thought of falls on the safe side.
- Alternatives considered: name each bad form (the test build has none of them: V1 to V10 and V12 to V23 got no question there).

## R3. Commands of the two lists that start a program

| Form | Runs | Rule |
|------|------|------|
| `rg --pre <p>`, `rg --hostname-bin <p>` | yes | V20, V21 (the second one is new) |
| `sort --compress-program <p>`, also `--comp=<p>` | yes | V22, V23: each long option that starts with `--c` |
| `git grep -O<p>`, `-lO<p>`, `--open-files-in-pager=<p>`, `--op=<p>` | yes | V24 to V26: each option group with `O`, each long option that starts with `--op` |
| `git diff --ext-diff`, `git log -p --ext-diff`, `git log -p --textconv`, `git cat-file --textconv`, `git diff --output=<f>` | no, without a setting in the git config | none |
| `date`, `tee`, `jq` | no option for it in the help of the three | none |
| `PAGER=<p> git log`, `export GIT_PAGER=<p>; git log` with no terminal | no | D13 names them, so they stay on the list |
| `path=(<dir> $path)`, `path+=<dir>` in zsh | yes | D13, the `PROGRAM_NAMES` rows |
| `functions[ls]='...'` in zsh | yes | no plain name, so no proof |

- Decision: no command leaves the no-run list. Each rule is one more word in the pattern of R2.

## R4. `E)` can end a heredoc

- Fact: in `x=$(cat <<'E'`, a text, `E)`, `bash` ends the heredoc at `E)` with a warning and runs the lines behind it. `zsh` gives an error. A scanner that waits for a line with only `E` takes the commands behind it for text: `x=$(cat <<'E'\nfoo\nE)\ngit push --force\ny=$(cat <<'E'\nbar\nE\n)`.
- Decision: a line that starts with the end word and has a `)` behind it is a give-up (G20).
- Rationale: people do write `EOF)`. One more group in the pattern for the end word.

## R5. What stays a known limit

- K1. `git $'push' --force` alone gets no question, as today. It has no substitution and no heredoc (D9).
- K2. When the scanner gives up and the command has no substitution, today's answer stays (FR-009). Two odd quotes can still hide a command there.
- K3. A heredoc that writes a git config file, `.gitattributes` or a git hook, and then a read-only git command that uses it (`diff.external`, `core.fsmonitor`, `textconv`, `post-index-change`: each one runs). The proof takes such a command for a note and a read. Rejected: a rule for these file names, because a redirect target is gone before `check()` sees the words. Same kind as D15.
- K4. A command with some thousand git parts needs more than 10 seconds, as today (040, D66 item 8). It costs 2 milliseconds for each git part: 600 parts need 1.3 seconds.
- K5. More than 300 heredocs for a shell, one in the other: a recursion error, so a give-up, but only after some seconds.

- K6. A heredoc text becomes a value, a later form runs the value, and the git command in the text has a `$( )` between `git` and its command word: `a[$(git -C $(echo .) push --force)]` in a `cat` heredoc, then `${b[x]}`. No question, as today: there is no proof, but today's reader does not see the command, and a text that goes to `cat` is not judged as a command. Rejected: judge each heredoc text that has no proof, because then each note beside a `make` is read as commands.

- K7. The output of a substitution without quotes splits into words: `git -C $(echo . push --force) status` runs a push. No question, as today. The guard reads what is written, not what a command prints. Same kind as D15.
- K8. The short forms of `zsh` with no substitution and no heredoc: `if [[ a == a ]] git push`, `{ echo a } always { git push }`. No question, as today (D9). With a substitution or a heredoc in the command there is no proof, so today's answer stays (R7, F7).

- K9. In `zsh`, a quoted `{` with the closing `}` right behind it: `y="$(echo "a")"; if { echo '{'} git push`. Today asks here only because it cannot read the words in front, and the new guard gives no question. After the quotes are gone, the word is `{}`, as in `find -exec`. Rejected: a rule over the text before the quotes go. Tried: it makes 5 more real commands ask (SC-003), and nobody writes this form by accident.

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
| F9 | `bash -c "$(cat <<'EOF' ... EOF)"`: the part with `cat` had a proof of its own | both | the part goes to a shell, so it gets no proof of its own, and its heredoc is judged | W33 |
| F10 | `cat ${x:-<(git push)}`: today gives no question either | bash | `<(` and `>(` in a `${...}` without quotes are cut too (FR-003) | J19 |

- Decision: a give-up for F2 to F6c, not a second way to read the form. A give-up costs a question only when the command has a git word and a substitution. All the rules of this table together change the decision of 4 of the 29,136 real commands (R1).
- Tried, no difference that hides a command: `coproc`, `function f {`, `() { }`, `select`, `time (`, `time -p`, `$"..."`, `>&`, `&>`, `&|`, `&!`, `>!`, `|&`, `;&`, `;;&`, `;|`, `foreach`, `repeat`, `for i (a)`, `case a { }`, a line break in `$(...)`, `<(...)`, `${...}` or quotes behind `<<E` on the same line, two heredocs on a line, a heredoc in a heredoc line, `rcquotes`, `cshjunkiequotes`, `ignorebraces`, glob qualifiers with `e:` and `+`.
- A carriage return, a form feed or another odd blank behind the end word of a heredoc is a part of the end word for the shell. `segments()` already raises for it in each command of more than one line, so it is a give-up with no rule here.

## Measured in Build

T012 writes the counts here: SC-003 and SC-004.
