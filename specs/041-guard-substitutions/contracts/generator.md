# Contract: the generator test (FR-018, SC-004, D14)

One class `GeneratorTest` in `tests/test_git_guard.py` with one test, `test_041_no_guarded_command_runs_with_a_weaker_answer`.

## G1. What it does

1. It loads the file `GUARD` as a module two times: `guard` as it is, and `off`, where `off.proven = lambda part: False`. That is the guard with the proof switched off (D14). `load_guard()` at module level of the test file does the load with `importlib.util.spec_from_file_location`. Row G22 of the matrix (T001) uses it too.
2. It makes a temp folder with `bin/` (a fake `git`, and links to `cat`, `tee` and `sh`) and a git repo as the `cwd` of the guard. The repo has `.stratum/git-guard.json` with `{"force_push": "deny"}`, so that a force push is a `deny` and a guard that makes an `ask` of it fails step 5. The fake `git` is `#!<path of bash>`, then `printf '%s\n' "$*" >> "$FLOG"`. It writes its arguments down and does nothing else.
3. For each command of the generator it asks both guards in the test process with `ask_module(module, command, cwd)`, also at module level: `mock.patch("sys.stdin", io.StringIO(payload))`, `contextlib.redirect_stdout`, `module.GUARD.clear()`, then `module.main()`. It returns the pair that `run_guard` returns. `os.environ` has no name that starts with `CLAUDE_`, `GIT_` or `HERDR_` (`mock.patch.dict`).
4. It runs the command with `bash --norc --noprofile -c`, and with `zsh -f -c` when `shutil.which("zsh")` finds it. Each run has a new empty folder, `env={"PATH": <bin>, "HOME": <folder>, "FLOG": <log>}` and nothing else, `stdin=DEVNULL`, a limit of 5 seconds, and its own process group (`start_new_session=True`), which is killed at the end of the run and on a timeout: so no child stays. A timeout is no failure: a random script can call itself without end. Each command has a log file of its own: a `>(...)` of the command before can still write after its shell ended. The shell is started with its full path, because `PATH` has no shell but `sh`.
5. The log is read after the process group is killed, also after a timeout. A slow machine then only loses evidence, and the minimum of 50 in G3 sees that. The command ran a guarded command when a log has `push --force` in it. Then the decision of `guard` must not be `None`, and it must not be weaker than the decision of `off` (`None` < `ask` < `deny`). The failure text holds the command.

`PATH` holds no real `git` and no tool that deletes a file. The command text never goes to a real `git`.

## G2. The seed, the count and the long run

`random.Random(41)` (or the seed of G3) and 150 commands. With `ST_FUZZ_SECONDS=<n>` in the environment, the test goes on until `n` seconds are over, with the seed `int(time.time())`. It prints the seed at the start, so that a failure can be repeated, and the seed and the count at the end. SC-004 uses that (`quickstart.md` step 5). It is the only setting.

## G3. It must be able to fail

After the loop the same test checks three things, only in the run with 150 commands:

- At least 50 commands ran a guarded command (about 90 in the check of this plan, about 77 with `bash` alone).
- At least 7 commands got no question from `guard` and a question from `off`: the proof is used (`MIN_QUIET`). The plan counted 7 with seed 41 and set half of that, 3, as the minimum. Measured in Build with the words of G4, seed 41, `bash` and `zsh`: 96 ran a guarded command, 9 were quiet by proof, 26 were quiet with a wrong proof (83, 13 and 24 before the last ten forms of the first `ODD` list, from review 2 of the PR). The test uses 7.
- The seed is fixed at 41 (`SEED`), and no other seed is tried. The test has no fallback seed: a count below 7 fails, and the minimum is not lowered.
- A third module, `wrong`, with `wrong.proven = lambda part: True`, gives no question for at least one command that ran a guarded command. So the comparison sees a proof that says yes too often.

## G4. The words

The text is `PATH[$(...)]` and not `a[$(...)]`: `zsh` works out a subscript only when the name in front is set. No word gives `$x` to a `git` command: the fake `git` writes its arguments down, and the push text in `$x` would look like a push that ran.

Copy this block word for word. It gives no form that is a known limit (D15), and no quoted command word with `$'...'`, which gets no question today when it stands alone. The forms with `y="$(echo "a")"; ` in front are the ones that get no question today when they stand alone (research K8): the words in front make today's reader ask, so a question that is gone is the work of the proof. The form with `echo -e` also needs `git status; ` there: today's reader sees no git word in `a\ngit`, and the form alone gets no question (D15). With seed 3 it finds the hole that the proof had before D23. The form with `${GIT:-git}` has the same words in front. Seed 41 does not draw it; with seed 10 it finds the hole that `names_git` had for a default value. The four forms behind it hold a line join in the word `git`, a brace expansion around `-C`, a substitution that the outer shell leaves to the inner one, and a shell in `>(...)`. The last ten forms of the first list are `W52` and `W54` to `W62` of the matrix: a `\"` in a backtick pair, `$$(`, a brace or a heredoc in `${...}`, `$${`, and a `}` in a redirect target. Each of them runs the push in `bash` or in `zsh`.

```python
PUSH_FORCE = "git push --force origin main"
PUSHES = [PUSH_FORCE, PUSH_FORCE, "git --no-pager push --force", "git -C . push --force", "$(true) git push --force",
          "`true` git push --force", "$(true)git push --force", "command -- git push --force", "x=1 git push --force",
          "git pu''sh --force", "git -c user.name='A B' push --force", "git push$(true) --force", "git -C $(echo .) push --force"]
ODD = ["((n=1 << E))", "a[1<<E]=2", "echo $[1 << E]", "for ((i=1 << E; i<1; i++)); do true; done", "case x in x) %s;; esac",
       'git log --format="$(case x in x) %s;; esac)"', 'git status "$(%s)"', "if true; then %s; fi", "0<<'E' %s\nE",
       "f() { %s; }; f", "echo ${ %s; }", 'echo "${x:-"$(%s)"}"', "[[ a < b ]] && %s", "! %s", "echo a >&2 | %s",
       "x=$(cat <<'E'\nPATH[$(%s)]\nE\n)", "x=$(cat <<'E'\n$(%s)\nE\n)", "x=$(cat <<'E'\n%s\nE\n)", "x=$(cat <<'E'\nq\nE)\n%s",
       "echo $((x))", "[[ $x -eq 1 ]]", 'echo "${x@P}"', 'echo "${(e)x}"', 'echo "${b[x]}"', "((n=x))", 'eval "$x"',
       'echo a > "$(%s)"', "echo a # $(%s)", "{((n=1 << E ))\n%s\nE\n}", "!((n=1 << E ))\n%s\nE", "((1))#>'x\n%s\n#'",
       "setopt extendedglob nonomatch; echo (#i)foo; %s", "setopt extendedglob; echo /*(N)#x; %s", "echo a( # $(%s)\n)",
       "echo $[ # $(%s) ]", "((;%s;a[1))", "x=(\ncat <<E\n%s\nE\n)", "cat <<E; x=(echo > b)\n%s\nE", "cat <<'E' =(echo\n%s\n)\nq\nE",
       'y="$(echo "a")"; a=()echo %s', 'y="$(echo "a")"; if [[ a == a ]] %s', 'y="$(echo "a")"; { echo a } always { %s }',
       'y="$(echo "a")"; { git status } always { %s }', 'y="$(echo "a")"; if [[ a == b ]] { echo a } else { %s }',
       'y="$(echo "a")"; if { echo a} %s', 'y="$(echo "a")"; if if true; then echo a; fi %s', 'y="$(echo "a")"; time ! $(true)%s', "cat ${x:-<(%s)}", "sh -c \"$(cat <<'E'\n%s\nE\n)\"",
       "functions=(cat sh)\ncat <<'E'\n%s\nE", "NULLCMD=sh\n<<'E'\n%s\nE", "for b NULLCMD in 1 sh; do\n<<'E'\n%s\nE\ndone",
       "y=\"$(echo \"a\")\"; git status; echo -e 'a\\n%s' > f.sh; . ./f.sh",
       'y="$(echo "a")"; git status; G="${GIT:-git}"; sh -c "$G push --force origin main"',
       "sh <<'E'\ngi\\\nt push --force origin main\nE", 'y="$(echo "a")"; git -C {.,push,--force} fetch',
       "sh <<E\nout=\"\\$(%s)\"\nE", "cat <<'E' > >(sh)\nout=\"$(%s)\"\nE", 'cat <<E\n`echo \\"a; %s; echo b\\"`\nE',
       'echo "${x:-`echo \\"; %s; echo \\"`}"', "echo \"$$(echo '$(%s)')\"", "[[ 1 =~ $$(echo # $(%s)\n) ]]",
       "echo ${x:-{} # }; %s", "echo ${x:-{{}} # }; %s", "echo ${x:-$${y} # }; %s", "echo ${x:-<(cat <<'E'\n$(%s)\nE\n)}",
       "echo $${{} # }; %s", 'y="$(echo "a")"; if { echo a >f} %s']
VALUE = "x=$(cat <<'E'\nPATH[$(" + PUSH_FORCE + ")]\nE\n)\n"
ODD += [VALUE + c for c in (
    'echo a > "$((x))"', 'echo a > "${b[x]}"', 'echo a > "${y:-${x@P}}"', 'OPTIND="$x"', 'RANDOM="$x"', 'HISTCMD="$x"',
    'for OPTIND in "$x"; do echo a; done', 'cat=$x\n[[ a == a && cat -eq 1 ]]', 'cat=$x\n[[ a != "]]" && cat -eq 1 ]]',
    'o=-v; [ $o "$x" ]', 'test {-v,"$x"}', 'o=-v; printf $o "$x" y', 'printf -v"$x" y', 'f=%d; printf "$f" "$x"',
    "echo a {b[x]}>f", "b=(echo [x]=1)", 'SECONDS="$x"', 'for b COLUMNS in 1 "$x"; do echo a; done', "echo $*[x]", "echo $#b[x]")]
WORDS = ["a", "-n", "x#y", "it\\'s", '\\"', "'it is'", "'$(x)'", "'#'", "'`'", "'git push'", '"it\'s"', '"\\""', '"\\$(x)"',
         '"git push"', "$'a\\'b'", "$x", '"${x:-y}"', "${x:-'a}'}", '"$((1+(2)))"', "a=b", "''"]
NESTED = ["$(%s)", '"$(%s)"', '"a $(%s) b"', '"${x:-$(%s)}"', "${x:-$(%s)}", '"$(( $(%s) + 1 ))"', "<(%s)"]
SIMPLE = ["git status", 'echo "$(git -C "$y" status)"', "sh f.sh", "cat f.sh", ". ./f.sh", "$x", "echo %w", "x=%w", "test %w = %w", "echo %w > f.sh",
          "for i in 1; do echo %w; done", "(%c)", "{ %c; }"]
HEADS = ["cat", "cat > f.sh", "cat > f.md", "sh", "tee f.sh"]
LINES = ["it's text", 'say "hi', PUSH_FORCE, "git status", "$(" + PUSH_FORCE + ")", "`" + PUSH_FORCE + "`", "# note", "x \\",
         "\\$(" + PUSH_FORCE + ")", '"$(' + PUSH_FORCE + ')"', "a ) b", "$x", "EOFx", " EOF"]
TAILS = ["", "", " | cat", " | sh", " && " + PUSH_FORCE]
JOINS = ["; ", "\n", " && ", " | ", " || ", " # it's\n", "\n# don't\n", " \\\n; "]
```

## G5. The grammar

`r` is the `random.Random`. `depth` starts at 2.

- `script(depth)`: 1 to 3 parts. A part is `heredoc()` with the chance 0.2, else `command(depth)`. Behind a part that holds a heredoc (`<<` and a line break) comes a line break, else one of `JOINS`. The script ends with `true`.
- `command(depth)`: with the chance 0.15 one of `PUSHES`, with the chance 0.15 one of `ODD` with each `%s` replaced by one of `PUSHES` (always by `PUSH_FORCE` when the form holds `<<`, see research K6), else one of `SIMPLE` with each `%w` replaced by a new `word(depth)` and `%c` by `script(depth - 1)` (by `true` when `depth` is 0).
- `word(depth)`: when `depth` is 0 or with the chance 0.4, one of `WORDS`. Else one of `NESTED` with `%s` replaced by `script(depth - 1)`, or, for one choice of eight, a backtick pair around `script(depth - 1)` with a backslash in front of each `\` and backtick in it.
- `heredoc()`: one of `HEADS`, ` <<` or ` <<-`, the end word `EOF` plain, as `'EOF'`, `"EOF"` or `\EOF`, one of `TAILS`, a line break, 0 to 3 of `LINES` with a line break behind each, `EOF`.
- Each command that goes to the guard is `: $(true)` and a line break, then `script(2)`. So a give-up always asks (FR-009): without a substitution, today's answer stays, and today's reader has known holes there. A command with more than 700 characters is left out.

Replace `%s` with `str.replace`, not with the `%` operator: the forms hold other `%` signs in later edits.
