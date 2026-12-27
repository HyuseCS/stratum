# Contract: test matrix (FR-003 to FR-013, FR-017)

Each row is `(id, command, answer)`. The blocks are Python, in the order they must be in `tests/test_git_guard.py`: copy them word for word, above `class GitGuardTest`. `\n` in a command is a line break. An answer is the full pair that `run_guard` returns: the decision and the whole reason text.

`GitGuardTest` runs each row, with its default modes (`ask`), in its own temp repo, unless a section says otherwise. The commands go to the guard as text. No row runs in a shell, except in the generator test ([generator.md](generator.md)).

The answers were made with a throwaway build of this plan, not by thought. A row that gives another answer in Build is a finding: do not change the row, look at the cause first.

## C1. Names of the answers

```python
ADD_ALL = ("deny", "git add -A / --all / . is blocked: stage exact paths.")
FORCE = ("ask", "DESTRUCTIVE (force_push: ask): force push can overwrite remote history.")
PUSH = ("ask", "git push sends commits to the remote.")
DELETE = ("deny", "Deleting a remote branch is blocked: the user deletes remote branches.")
RESET = ("ask", "DESTRUCTIVE (reset_hard: ask): git reset --hard discards uncommitted changes.")
MERGE = ("ask", "git merge may target another folder or branch.")
PULL = ("ask", "git pull may target another folder or branch.")
NO_PARSE = ("ask", "The git guard could not parse the command.")
NO_READ = ("ask", "The git guard could not read a git command on this line.")
FORM = ("deny", COMMIT_DENY)
NOTHING = (None, "")


def both(first, second):
    return max(first[0], second[0], key=("ask", "deny").index), first[1] + "\n\n" + second[1]


ALL_THREE = both(NO_READ, both(FORCE, NO_PARSE))
```

## C2. What runs is judged (US1, FR-003, FR-004, FR-005)

`SHELL_TEXT` and `BEHIND`: the answer is equal to the row, from US1 on. `JUDGED`: US1 checks that the decision is the same as in the row and that the reason of the row is one of the reasons (split at the empty line). US2 changes that test in place (T007): the answer must be equal to the row. Then the question "could not parse" of today is gone too. No second test runs these rows.

```python
JUDGED = [
    ("J1", 'echo "$(git push origin main)"', PUSH),
    ("J2", 'X="$(git push --force origin main)"', FORCE),
    ("J3", 'echo "$(git push origin --delete feat-x)"', DELETE),
    ("J4", 'echo "a $(git reset --hard) b"', RESET),
    ("J5", 'echo "$(git -C "$x" push --force origin main)"', FORCE),
    ("J6", 'echo "$(echo "$(git push --force origin main)")"', FORCE),
    ("J7", 'echo "`git push --force origin main`"', FORCE),
    ("J8", "echo `git push --force origin main`", FORCE),
    ("J9", "diff <(git push --force origin main) /dev/null", FORCE),
    ("J10", "echo a | tee >(git push --force origin main)", FORCE),
    ("J11", 'echo "${x:-$(git push --force origin main)}"', FORCE),
    ("J12", 'echo "$(( $(git push --force origin main) + 1 ))"', FORCE),
    ("J13", "cat <<EOF\n$(git push --force origin main)\nEOF", FORCE),
    ("J14", 'git log --format="$(git add -A)"', ADD_ALL),
    ("J15", "echo \"$(git commit -m 'feat: x')\"", FORM),
    ("J16", 'ls > "$(git push --force origin main)"', FORCE),
    ("J17", 'echo "$(echo `git add -A`)"', ADD_ALL),
    ("J18", "echo \"`echo \\\"'\\\" $(git add -A)`\"", ADD_ALL),
    ("J19", "cat ${x:-<(git push --force origin main)}", FORCE),
    ("J20", 'echo a&<"$(git push --force origin main)"', FORCE),
    ("J21 a backslash with its own backslash", "cat <<EOF\n\\\\$(git push --force origin main)\nEOF", FORCE),
    ("J22 $$ in front of a substitution", 'echo "$$$(git push --force origin main)" $$$(git push --force origin main)', FORCE),
]
SHELL_TEXT = [
    ("S1", "bash <<'EOF'\ngit push --force origin main\nEOF", FORCE),
    ("S2", "sh <<'EOF'\ngit log --format=\"$(git add -A)\"\nEOF", ADD_ALL),
    ("S3", "cat <<'EOF' | sh\necho \"$(git add -A)\"\nEOF", ADD_ALL),
    ("S4", "bash <<'EOF'\necho \"$(git commit -m 'feat: x')\"\nEOF", FORM),
    ("S5", "cat > n.md <<'EOF'\ndon't\nEOF\ngit push --force origin main # don't", FORCE),
    ("S6", "cat > f.sh <<'EOF'\necho \"$(git add -A)\"\nEOF\n./f.sh", ADD_ALL),
    ("S7 ssh", "ssh host <<'EOF'\ncd app\nout=\"$(git push origin main 2>&1)\"\nEOF", PUSH),
    ("S8 ksh", "ksh <<'E'\necho \"$(git add -A)\"\nE", ADD_ALL),
    ("S9 fish", "fish <<'E'\necho \"$(git add -A)\"\nE", ADD_ALL),
    ("S10 source", "source /dev/stdin <<'E'\necho \"$(git add -A)\"\nE", ADD_ALL),
    ("S11 eval", "eval $(cat <<'E'\necho \"$(git add -A)\"\nE\n)", ADD_ALL),
    ("S12 zsh", "zsh <<'E'\necho \"$(git add -A)\"\nE", ADD_ALL),
    ("S13 dash", "dash <<'E'\necho \"$(git add -A)\"\nE", ADD_ALL),
    ("S14 a substitution that the outer shell leaves", "bash <<EOF\nout=\"\\$(git commit -m msg)\"\nEOF", FORM),
    ("S15 the same with a push", "bash <<EOF\nout=\"\\$(git push --force)\"\nEOF", FORCE),
    ("S16 the same with backticks", "bash <<EOF\nout=\"\\`git push --force\\`\"\nEOF", FORCE),
    ("S17 the same through two shells", "bash <<EOF\nbash <<F\nout=\"\\\\\\$(git push --force)\"\nF\nEOF", FORCE),
    ("S17b one that the inner shell leaves too", "bash <<EOF\nout=\"\\\\\\$(git push --force)\"\nEOF", NOTHING),
    ("S18 the same for cat", "cat <<EOF\nout=\"\\$(git push --force)\"\nEOF", NOTHING),
    ("S19 a shell in >( )", "cat <<'END' > >(bash)\nout=\"$(git commit -m msg)\"\nEND", FORM),
    ("S20 the same with a push", "cat <<'END' > >(bash)\nout=\"$(git push --force)\"\nEND", FORCE),
    ("S21 the same one level deeper", "cat <<'END' > >(cat > >(bash))\nout=\"$(git push --force)\"\nEND", FORCE),
    ("S22 no shell in >( )", "cat <<'END' > >(cat)\nout=\"$(git push --force)\"\nEND", NOTHING),
    ("S23 a line join that the outer shell leaves", "bash <<EOF\ngi\\\\\nt push --force\nEOF", FORCE),
    ("S24 the same in a backtick pair", "echo `sh <<'E'\ngi\\\\\nt push --force\nE\n`", both(FORCE, NO_PARSE)),
    ("S25 the same for cat", "cat <<EOF\ngi\\\\\nt push --force\nEOF", NOTHING),
]
BEHIND = [
    ("B1", "$(true) git add -A", ADD_ALL),
    ("B2", "$(true)git add -A", ADD_ALL),
    ("B3", "`true` git add -A", ADD_ALL),
    ("B4", "git -C $(pwd) push --force origin main", FORCE),
    ("B5", "X=$(date).log git push --force origin main", FORCE),
    ("B6", "git push$(true) --force origin main", NO_READ),
    ("B7", "git $(true) push --force origin main", both(NO_READ, FORCE)),
    ("B8", "git push origin $(git rev-parse HEAD):refs/heads/x", PUSH),
    ("B9", "/usr/bin/git push origin $(x):refs/heads/y", PUSH),
    ("B10 the value of an option", 'git --no-pager -C "$(pwd)" grep commit', NOTHING),
    ("B11", 'git --no-pager -C "$(pwd)" grep push', NOTHING),
    ("B12 the same with no quotes", "git --no-pager -C $(pwd) grep commit", NOTHING),
    ("B13", "git --no-pager -C $(pwd) grep push", NOTHING),
    ("B14 the value of -c", 'git --no-pager -c "$(x)" grep push', NOTHING),
    ("B15 a value that can be nothing", "git -C $(true) . add -A", ADD_ALL),
]
```

`J21`: the substitution runs, because the first backslash takes the second one. So the scanner must read the text of the heredoc as it is written. `S5` is item 11 of D66 in 040. `S14` to `S17`: in a heredoc with an unquoted end word the outer shell takes the backslash away, and the inner shell runs the substitution. `S23`, `S24`: the same with a line join. The generator found it with the seed 1798357528. `B8` is the twin that must not turn into a deny: a mark is taken out of a word only in front of `git`. `B10` to `B14`: a mark that is the value of an option stays, else `grep` becomes the value and `commit` the command. `B15`: it goes away when no plain command word stands behind the value.

## C3. The scanner gives up (US1, FR-009, FR-010)

Each row has `git add -A` in a substitution. A scanner that reads the form by mistake gives `ADD_ALL`, and one that stays silent gives `NOTHING`. So each row fails when its reason is not there. `a` is the row inside `echo`, `b` the row inside a read-only git command.

```python
GIVE_UP = [
    ("G1a open quote", "echo \"$(git add -A)\" 'x", NO_PARSE),
    ("G1b", "git log \"$(git add -A)\" 'x", NO_PARSE),
    ("G1c open substitution", 'echo "$(git add -A)" $(ls', NO_PARSE),
    ("G1d open backtick", 'echo "$(git add -A)" `ls', NO_PARSE),
    ("G2a heredoc with no end", 'echo "$(git add -A)" <<E\nx', NO_PARSE),
    ("G2b", 'git log "$(git add -A)" <<E\nx', NO_PARSE),
    ("G2c with no line behind it", 'echo "$(git add -A)" <<E', NO_PARSE),
    ("G3a end word that it cannot read", 'echo "$(git add -A)" <<"a b"\nx\na b', NO_PARSE),
    ("G3b", 'git log "$(git add -A)" <<"a b"\nx\na b', NO_PARSE),
    ("G4a number in front", 'echo "$(git add -A)" 0<<E\nx\nE', NO_PARSE),
    ("G4b", 'git log "$(git add -A)" 0<<E\nx\nE', NO_PARSE),
    ("G5a {fd} in front", 'echo "$(git add -A)" {fd}<<E\nx\nE', NO_PARSE),
    ("G5b", 'git log "$(git add -A)" {fd}<<E\nx\nE', NO_PARSE),
    ("G6a number behind (", '(0<<E echo "$(git add -A)"\nx\nE\n)', both(NO_READ, NO_PARSE)),
    ("G6b", '(0<<E git log "$(git add -A)"\nx\nE\n)', both(NO_READ, NO_PARSE)),
    ("G7a end from a line join", 'echo "$(git add -A)" <<true\ntr\\\nue\nls\ntrue', NO_PARSE),
    ("G7b", 'git log "$(git add -A)" <<true\ntr\\\nue\nls\ntrue', NO_PARSE),
    ("G8a << in ((", 'echo "$( ((n=1 << 2)); git add -A)"', NO_PARSE),
    ("G8b", 'git log "$( ((n=1 << 2)); git add -A)"', NO_PARSE),
    ("G9a << in $((", 'echo "$((1 << 2))$(git add -A)"', NO_PARSE),
    ("G9b", 'git log "$((1 << 2))$(git add -A)"', NO_PARSE),
    ("G10a << in $[", 'echo $[1 << E ] "$(git add -A)"\nls\nE', NO_PARSE),
    ("G10b", 'git log $[1 << E ] "$(git add -A)"\nls\nE', NO_PARSE),
    ("G11a << in a subscript", 'a[1 << E ]=2; echo "$(git add -A)"\nls\nE', NO_PARSE),
    ("G11b", 'a[1 << E ]=2; git log "$(git add -A)"\nls\nE', NO_PARSE),
    ("G12a heredoc in arithmetic", 'echo "$(( $(cat <<E\n1\nE\n) + 1 ))$(git add -A)"', NO_PARSE),
    ("G12b", 'git log "$(( $(cat <<E\n1\nE\n) + 1 ))$(git add -A)"', NO_PARSE),
    ("G13a case", 'echo "$(case x in x) git add -A;; esac)"', NO_PARSE),
    ("G13b", 'git log --format="$(case x in x) git add -A;; esac)"', NO_PARSE),
    ("G14a quote in a quoted ${}", "echo \"${x:-'$(git add -A)'}$(true)\"", NO_PARSE),
    ("G14b", "git log \"${x:-'$(git add -A)'}$(true)\"", NO_PARSE),
    ("G14c in heredoc text", 'cat <<E\n${x:-"$(git add -A)"}\nE', NO_PARSE),
    ("G15a ${ cmd; }", 'echo "${ git add -A; }"', NO_PARSE),
    ("G15b", 'git log "${ git add -A; }"', NO_PARSE),
    ("G15c with a |", 'echo "${| git add -A; }"', NO_PARSE),
    ("G15d with a tab", 'echo "${\tgit add -A; }"', NO_PARSE),
    ("G15e with a line break", 'echo "${\ngit add -A; }"', NO_PARSE),
    ("G16a line join in a word", 'echo a\\\nb "$(git add -A)"', NO_PARSE),
    ("G16b", 'git log a\\\nb "$(git add -A)"', NO_PARSE),
    ("G16c with only a <(", "diff a\\\nb <(git push --force origin main)", NO_PARSE),
    ("G16d with no guarded command", "echo a\\\ncat; x=$(date); git status", NO_PARSE),
    ("G17a line join in quotes", 'echo "a\\\nb $(git add -A)"', NO_PARSE),
    ("G17b", 'git log "a\\\nb $(git add -A)"', NO_PARSE),
    ("G17c with only a backtick pair", 'echo "a\\\nb" `git add -A`', NO_PARSE),
    ("G18a control character", 'echo "\x9a0\x9b $(git add -A)"', NO_PARSE),
    ("G18b", 'git log "\x9a0\x9b $(git add -A)"', NO_PARSE),
    ("G19a 41 levels", 'echo "' + "$(" * 41 + "git add -A" + ")" * 41 + '"', NO_PARSE),
    ("G19b", 'git log "' + "$(" * 41 + "git add -A" + ")" * 41 + '"', NO_PARSE),
    ("G20a end word with a ) behind it", "echo $(cat <<'E'\nx\nE)\necho \"$(git add -A)\"\nE\n)", NO_PARSE),
    ("G20b", "git log $(cat <<'E'\nx\nE)\necho \"$(git add -A)\"\nE\n)", NO_PARSE),
    ("G21 a give-up inside a heredoc for a shell", "bash <<'E'\necho \"$(case x in x) git add -A;; esac)\"\nE", NO_PARSE),
    ("G25a # behind )", 'echo *(N)#x "$(git add -A)"', NO_PARSE),
    ("G25b", 'git log *(N)#x "$(git add -A)"', NO_PARSE),
    ("G26a # in parentheses", '(ls # x\n); echo "$(git add -A)"', both(NO_READ, NO_PARSE)),
    ("G26b", '(ls # x\n); git log "$(git add -A)"', NO_PARSE),
    ("G27a # in $[", 'echo $[ 1 # x\n] "$(git add -A)"', both(NO_READ, NO_PARSE)),
    ("G27b", 'git log $[ 1 # x\n] "$(git add -A)"', both(NO_READ, NO_PARSE)),
    ("G28a heredoc in parentheses", '(cat <<E\nx\nE\n); echo "$(git add -A)"', NO_PARSE),
    ("G28b", '(cat <<E\nx\nE\n); git log "$(git add -A)"', NO_PARSE),
    ("G29a git in arithmetic", 'echo $((git)) "$(git add -A)"', NO_PARSE),
    ("G29b", 'git log $((git)) "$(git add -A)"', NO_PARSE),
    ("G30a an array with an operator", 'x=(a;b); echo "$(git add -A)"', NO_PARSE),
    ("G30b", 'x=(a;b); git log "$(git add -A)"', NO_PARSE),
    ("G31a a word on an array", 'x=(a)b echo "$(git add -A)"', NO_PARSE),
    ("G31b", 'x=(a)b git log "$(git add -A)"', NO_PARSE),
    ("G32a a line break in parentheses behind <<", 'cat <<E =(ls\n)\nx\nE\necho "$(git add -A)"', NO_PARSE),
    ("G32b", 'cat <<E =(ls\n)\nx\nE\ngit log "$(git add -A)"', NO_PARSE),
    ("G38 a quote in arithmetic", "echo $(( '1' )) \"$(git add -A)\"", NO_PARSE),
    ("G39 $(( that is two parentheses", 'echo "$((ls) ; (ls))" "$(git add -A)"', NO_PARSE),
]
NOT_GIVEN_UP = [
    ("G19c 40 levels", 'echo "' + "$(" * 40 + "git add -A" + ")" * 40 + '"', ADD_ALL),
    ("G23 no git word", 'echo "$(case x in x) ls;; esac)"', NOTHING),
    ("G24 no substitution", "echo 'x' 0<<E\ngit is a word here\nE", NOTHING),
    ("G33 # in a word", 'echo a#b "$(git push --force origin main)"', FORCE),
    ("G34 <<<", 'cat <<<a "$(git add -A)"', ADD_ALL),
    ("G35 <<-", 'cat <<-E "$(git add -A)"\n\tx\n\tE', ADD_ALL),
    ("G36 <<\\E", "cat <<\\E\necho \"$(git add -A)\"\nE", NOTHING),
    ("G37 case outside a substitution", 'case x in x) echo "$(git add -A)";; esac', ADD_ALL),
    ("G40 an escaped quote in backticks in quotes", 'echo "`echo \\"a; git push --force; echo b\\"`"', NOTHING),
    ("G41 the same with git", 'echo "`git log --format=\\"%h\\"`"', NOTHING),
    ("G42 a line join behind a pipe", "echo a |\\\ncat; x=$(date); git status", NOTHING),
    ("G43 a line join behind &&", "echo a &&\\\ncat; x=$(date); git status", NOTHING),
    ("G44 {} in ${}", 'echo "$(ls "a b")" ${x:-{}} "${x:-{}}"; git status', NOTHING),
    ("G45 the process id", 'echo $$ "$$ $(git log -1)"; git status', NOTHING),
]
```

`G22`, an error of the scanner: a test loads the guard as a module ([generator.md](generator.md), G1 step 1), sets `module.scan` to a `mock.Mock(side_effect=error)`, and gives it `echo "$(git add -A)"`. For `RecursionError()` and for `IndexError()` the answer is `NO_PARSE`, and for the command `ls` it is `NOTHING`, because the scanner does not run (FR-002). For `git add -A` it is `ADD_ALL`, and the scanner does not run there either: no substitution and no `<<` (D23, FR-013).

`G24` gives up too, but it has no substitution, so today's answer stays (FR-009). `G20` is a rule of this plan (research R4). `G16d` has no guarded command: it is the twin of `G42` and `G43`, where the line join stands behind an operator. `G40`, `G41`, `G44` and `G45` are the twins of `W52` to `W59`.

## C4. Never weaker than today (US1, the list in the spec)

```python
NEVER_WEAKER = [
    ("W1", "bash <<'EOF'\ngit --no-pager add -A\nEOF", ADD_ALL),
    ("W2", "git 0<<'EOF' push --force\nEOF", NO_READ),
    ("W3", "git log --format=\"$(case 'x' in x) git add -A;; esac)\"", NO_PARSE),
    ("W4", "git log --format=$(case x in x) git add -A;; esac)", both(ADD_ALL, NO_PARSE)),
    ("W5", "cat <<true\ntr\\\nue\ngit add -A\ntrue", ADD_ALL),
    ("W6", "((n=1 << wait))\ngit add -A\nwait", both(NO_READ, ADD_ALL)),
    ("W7", "bash <<'EOF'\ngit -c user.name='A B' commit -m 'feat: x'\nEOF", FORM),
    ("W8", "bash <<'EOF'\ngit -C 'my repo' push --force\nEOF", FORCE),
    ("W9", "echo \"$\\\n(git commit -m x)\"", NO_PARSE),
    ("W9b", "echo \"$\\\n(git commit -m 'x')\"", FORM),
    ("W10", "python3 - <<'PY'\n# git " + "-" * 36 + "\nPY\ngit add -A", both(NO_READ, ADD_ALL)),
    ("W11", "echo \"$(git commit$(true) -m 'x')\"", FORM),
    ("W12", 'echo "$(git add "$(dirname README.md)")"', NO_PARSE),
    ("W13", "echo \"$(git $'commit' -m x)\"", FORM),
    ("W14", "python3 - <<'PY'\nimport subprocess\n# it's a test\nsubprocess.run(['git',\n    'add', '-A'])\nPY", NO_READ),
    ("W15", "PATH+=:/tmp/x\ncat <<'EOF'\ngit add -A\nEOF", ADD_ALL),
    ("W16 (( behind {", "{((n=1 << E ))\ngit push --force\nE\n}; echo $(true)", ALL_THREE),
    ("W17 (( behind !", "!((n=1 << E ))\ngit push --force\nE\necho $(true)", ALL_THREE),
    ("W18 # behind ((1))", "echo $(true); ((1))#>'x\ngit push --force\n#'", both(FORCE, NO_PARSE)),
    ("W19 zsh (#i)", "echo $(true); echo (#i)foo; git push --force", both(FORCE, NO_PARSE)),
    ("W20 zsh (N)#", "echo $(true); echo /*(N)#x; git push --force", both(FORCE, NO_PARSE)),
    ("W21 zsh a( #", "echo $(true) a( # $(git push --force)\n)", both(FORCE, NO_PARSE)),
    ("W22 the same behind a case", "case a in a) echo $(true) b( # $(git push --force)\n);; esac", both(FORCE, NO_PARSE)),
    ("W23 ] $[ #", "echo $(true) ] $[ # $(git push --force) ]", both(FORCE, NO_PARSE)),
    ("W24 zsh (( as two parentheses", "echo $(true)\n((;git push --force;a[1))", both(FORCE, NO_PARSE)),
    ("W24b with a mark in front of git", "echo $(true)\n((;$(true)git push --force;a[1))", both(FORCE, NO_PARSE)),
    ("W25 a heredoc in an array", "x=(\ncat <<E\ngit push --force\nE\n)", FORCE),
    ("W25b on one line", "x=(echo <<E)\ngit push --force\nE", FORCE),
    ("W26 a heredoc beside a bad array", "cat <<E; x=(echo > b)\ngit push --force\nE", FORCE),
    ("W27 a word on an array", "x=\"$(echo \"a\")\"; a=()echo git push --force", NO_PARSE),
    ("W28 zsh if ]] cmd", "x=\"$(echo \"a\")\"; if [[ a == a ]] git push --force", NO_PARSE),
    ("W29 zsh always", "x=\"$(echo \"a\")\"; { echo a } always { git push --force }", NO_PARSE),
    ("W30 zsh always behind git", "x=\"$(echo \"a\")\"; { git status } always { git push --force }", NO_PARSE),
    ("W31 zsh else", "x=\"$(echo \"a\")\"; if [[ a == b ]] { echo a } else { git push --force }", NO_PARSE),
    ("W31b zsh if { } cmd", "x=\"$(echo \"a\")\"; if { echo a} >f git push --force", NO_PARSE),
    ("W31c zsh if ... fi cmd", "x=\"$(echo \"a\")\"; if if true; then echo a; fi git push --force", NO_PARSE),
    ("W32 a mark in front of git", "x=\"$(echo \"a\")\"; time ! $(true)git push --force", both(NO_PARSE, FORCE)),
    ("W34 zsh =( and a line break behind <<", "echo $(true)\ncat <<'E' =(echo\ngit push --force\n)\nq\nE", both(FORCE, NO_PARSE)),
    ("W33 a heredoc in a substitution for a shell", "bash -c \"$(cat <<'EOF'\necho \"$(git add -A)\"\nEOF\n)\"", both(NO_READ, ADD_ALL)),
    ("W35", "git commit$(true) -m x", NO_READ),
    ("W36", 'git add "$(dirname README.md)"', NOTHING),
    ("W37", "git $'commit' -m x", NOTHING),
    ("W38 an answer from before a reset", 'git push --force origin main; echo "$(echo "$(ls "a b")" | "$y")"', both(NO_PARSE, FORCE)),
    ("W39 a text from a part with no git command", "cat <<E\nit's\nE\nx=$(cat <<'E'\nPATH[$(git push --force)]\nE\n)\necho $((x)) # it's", FORCE),
    ("W40 the same from a heredoc for a shell", "x=$(bash <<'E'\ncat <<'F'\nPATH[$(git push --force)]\nF\nE\n)\necho $((x))", FORCE),
    ("W41 a loop in a substitution", 'echo "$(for i in 1 2; do echo "$(basename "$PWD")"; git pull; cd /tmp; done)"', NO_PARSE),
    ("W42 a text that a heredoc for a shell prints", "cat <<E\nit's\nE\nbash <<'E' > f.sh\ncat <<'F'\ngit push --force\nF\nE\n. ./f.sh # it's", FORCE),
    ("W43 a comment alone gets today's answer in full", "git add -A '$(x)' # it's", NO_PARSE),
    ("W44 a branch change in a redirect target", 'git merge topic > "$(git checkout "other"; printf out)"', NO_PARSE),
    ("W45 the same behind { }", '{ git merge topic; } > "$(git checkout "other"; printf out)"', NO_PARSE),
    ("W46 the same behind a pipe", 'git merge topic 2>&1 | tee "$(git checkout "other"; printf out)"', NO_PARSE),
    ("W47 the same in front", ': >"$(git switch -q topic && printf \'%s\' /dev/null)" && git pull', NO_PARSE),
    ("W48 a line join in a heredoc for a shell", "bash <<'EOF'\ngi\\\nt commit -m msg\nEOF", FORM),
    ("W49 the same with a push", "bash <<'EOF'\ngi\\\nt push --force\nEOF", FORCE),
    ("W50 the same in a file", "cat > f.sh <<'EOF'\ngi\\\nt push --force\nEOF\nsh f.sh", FORCE),
    ("W51 the same in an argument", "git status; bash -c 'gi\\\nt push --force'; echo \"$(basename \"$PWD\")\"", NO_PARSE),
    ("W52 an escaped quote in backticks in a heredoc", 'cat <<E\n`echo \\"a; git push --force; echo b\\"`\nE', both(FORCE, NO_PARSE)),
    ("W53 the same behind git", 'cat <<E\n`git log --format=\\"%h; git add -A\\"`\nE', both(ADD_ALL, NO_PARSE)),
    ("W54 the same in a quoted ${}", 'echo "${x:-`echo \\"; git push --force; echo \\"`}"', NO_PARSE),
    ("W55 $$( in quotes", "echo \"$$(echo '$(git push --force)')\"", NO_PARSE),
    ("W56 $$( in a pattern", "[[ 1 =~ $$(echo # $(git push --force)\n) ]]", both(FORCE, NO_PARSE)),
    ("W57 zsh { in ${}", 'echo "$(ls)" ${x:-{} # }; git push --force', both(FORCE, NO_PARSE)),
    ("W58 zsh two { in ${}", 'echo "$(ls)" ${x:-{{}} # }; git push --force', both(FORCE, NO_PARSE)),
    ("W59 zsh $${ in ${}", 'echo "$(ls)" ${x:-$${y} # }; git push --force', both(FORCE, NO_PARSE)),
    ("W60 zsh a heredoc in <( ) in ${}", "echo ${x:-<(cat <<'E'\n$(git push --force)\nE\n)}", both(FORCE, NO_PARSE)),
    ("W61 zsh $${", 'echo "$(ls)" $${{} # }; git push --force', both(FORCE, NO_PARSE)),
    ("W61b with a ) behind it", 'echo "$(ls)" $${{} # }; git push --force\n: )', both(FORCE, NO_PARSE)),
    ("W62 zsh } in a redirect target", 'y="$(echo "a")"; if { echo a >f} git push --force', NO_PARSE),
]
```

`$(true) git add -A` and `$(true)git add -A` are `B1` and `B2`. `W16` to `W32` and `W34` run the push in `bash` or in `zsh` (research R7), and an earlier build of the scanner gave no question for each of them. `W33` holds two things: the heredoc is judged (FR-004), and a part whose output goes to a shell gets no proof of its own. `W35` to `W37` are the bare forms of `W11` to `W13`: today gives no question for each of them. `W36` and `W37` keep that answer (`W37` is K1 of the research). `W43` has a `$(` only in single quotes, so it is no substitution and today's answer stays in full (D9). `W44` to `W47`: the shell runs the substitution before the command, or at the same time, but the guard judges it behind the command. `W48` to `W51`: the text names git only when its line joins are out. `W52` to `W62` came from review 2 of the PR and the search behind it: each one runs the guarded command in `bash` or in `zsh`, and the scanner gave no question for it. `W59` had a question by luck: only a reader that takes `$$` as one piece gives none.

## C5. Folder and branch (US1, FR-011)

```python
FOLDER = [
    ("D1", 'echo "$(git switch b)"; git merge x', MERGE),
    ("D2", "echo `git checkout b`; git merge x", MERGE),
    ("D3", 'cd / && x="$(git merge b)"', MERGE),
    ("D4", 'x="$(cd / && git merge b)"', MERGE),
    ("D5", 'echo "$(cd /tmp && pwd)"; git merge b', NOTHING),
    ("D6", 'git merge b; echo "$(cd / && pwd)"', NOTHING),
    ("D7", 'echo `echo "$(git switch $b)"`; git merge x', MERGE),
    ("D8", 'x="$(git merge b)"; cd /', NOTHING),
]
```

## C6. Modes that need the whole command (US1, D11)

- `M1`, in `UserPushTest`, `self.fixture()`: for each `push` of `self.forms()`, the commands `echo "$(<push>)"`, `` echo `<push>` `` and `bash <<'E'\n<push>\nE` give `self.ASK`.
- `M2`, in `GitGuardTest`, `root, scratch, r = self.scratch_fixture()`: `self.scratch_run(f'echo "$(git -C {r} reset --hard)"', root)` gives `RESET`, and `self.scratch_run(f"git -C {r} reset --hard", root)` gives `NOTHING`.
- `M3`, in `WorkerPushTest`, `self.fixture()`: with `push` = `self.BASE`, the commands `echo "$(<push>)"`, `` echo `<push>` ``, `x="$(<push>)"` and `bash <<'E'\necho "$(<push>)"\nE` give `self.ASK`, and `<push>` alone gives `self.NOTHING`.
- `M4`, in `GitGuardTest`: `cd "$(dirname "sub/x")" && git add x`, `git -C "$(dirname "sub/x")" add x` and `cd "$(dirname "sub/x")" && git a'd'd x` give `NO_PARSE` with the agent type `stratum:st-build` and `NOTHING` in the main session. `git -C "$(dirname "sub/x")" status` gives `NOTHING` for the agent.
- `M5`, in `GitGuardTest`: for the first row of `FORM_DENIED`, in the repo `sub` with one staged file, the guard starts `git diff --cached` one time with `--name-status` and one time with `--stat`.

## C7. `command` with an option (US3, FR-012)

```python
COMMAND = [
    ("C1", "command -- git push --force", FORCE),
    ("C2", "command -p git push --force", FORCE),
    ("C3", "command -p -- git add -A", ADD_ALL),
    ("C4", 'echo "$(command -- git add -A)"', ADD_ALL),
    ("C5", "command -- git status", NOTHING),
    ("C6", "command -v git rebase", NOTHING),
    ("C7 behind a comment line", "# c\ncommand -- git status", NOTHING),
]
```

## C8. No question on proof (US2, FR-006, FR-007, FR-008, SC-001)

```python
QUIET = [
    ("Q1", 'for x in dir1 dir2; do echo "$x $(git -C "$x" rev-parse HEAD)"; done', NOTHING),
    ("Q2", "test \"$(git diff --numstat HEAD -- path/to/file | awk '{print $1, $2}')\" = \"3 0\" && echo ok", NOTHING),
    ("Q3", "git status --short; for a in a1 a2; do echo \"$a $(herdr agent get \"$a\" | jq -r '.status')\"; done", NOTHING),
    ("Q4", "cat <<EOF > /tmp/note.md\nDon't forget git status before committing.\nEOF", NOTHING),
    ("Q5", "cat <<'EOF' > /tmp/note.md\nRun git status, don't guess.\nEOF\ngit status --short", NOTHING),
    ("Q6", "x=\"$(cat <<'EOF'\nRun git status before committing.\nEOF\n)\"", NOTHING),
    ("Q7", "cat > a.md <<'EOF'\ngit commit -m x\nEOF", NOTHING),
    ("Q8", 'i=0; ((i++)); echo "$i $(git log -1 --format="%h")"', NOTHING),
    ("Q9", "echo a \\\n  b \"$(git -C \"$x\" status)\" # don't", NOTHING),
    ("Q10", "python3 - $(git rev-parse HEAD) <<'EOF'\nprint(1)\nEOF", NOTHING),
    ("Q11", "python3 - <<'EOF'\nif 10<=n:\n    pass\nEOF\ngit status", NOTHING),
    ("Q12", 'i=0; {((i++)); echo "$i $(git log -1 --format="%h")"; }', NOTHING),
    ("Q13", 'x=(a "b;c" $(ls)); echo "$(git -C "$x" status)"', NOTHING),
    ("Q14", "echo \"$(git status # it's\n)\"", NOTHING),
    ("Q15", 'git -C "$(echo "a")" log commit', NOTHING),
]
```

`Q1` to `Q6` are the six repro cases of the issue. `Q7` is row H2 of the 019 contract. `Q10` and `Q11` are the heredoc cost of D81 in 040.

### One condition fails, and only that one

Each pair has the same command two times. In the first one each condition holds, so there is no question. In the second one only the named condition fails, so today's answer stays. The words are harmless in both: only the proof decides. `P24` to `P27` are the loop and the function of D22. `P26`: a move at the start of a loop runs again in each round, so each move behind the first loop word counts, not only one behind the git command. `P32` to `P40`: a text that names git behind a character that the pattern for a git command does not take, and names that only have `git` in them (D23). `P41` to `P43`: `git` as the default value of a variable. `P44`: a branch change in a substitution. The quiet command of `P44b` holds a `cd`, which does not come out of a substitution (FR-011). `P45`: a text that names git only when its line join is out. `P46`: a brace expansion in a word of a git command; in `P46d`, `bash` makes `x}` and `--hard`, and `zsh` gives an error. `P47`: a branch change beside the command, at the same time. `P48`: a name of D13 that a brace expansion sets. `P49`: a glob that makes `--hard` when a file has that name. `sub` is a folder of the test repo.

```python
CONDITIONS = [
    ("P1 a substitution or a heredoc", 'echo "run git status $(true)" # it\'s', NOTHING,
     'echo "run git status" # it\'s', NO_PARSE),
    ("P2 the scan worked", "cat <<E\ngit status, don't\nE", NOTHING, "cat 0<<E\ngit status, don't\nE", NO_PARSE),
    ("P3 no option but -C", 'echo "$(git -C "$x" status)"', NOTHING, 'echo "$(git --no-pager status "x")"', NO_PARSE),
    ("P4 at most one -C", 'echo "$(git -C "$x" status)"', NOTHING, 'echo "$(git -C a -C "$x" status)"', NO_PARSE),
    ("P5 a plain command word", 'echo "$(git -C "$x" status)"', NOTHING, 'echo "$(git -C "$x" "$y")"', NO_PARSE),
    ("P6 plain arguments", 'echo "$(git -C "$x" fetch origin)"', NOTHING, 'echo "$(git -C "$x" fetch "$y")"', NO_PARSE),
    ("P7 worktree list only", 'echo "$(git worktree list "$x")"', NOTHING, 'echo "$(git worktree lock "$x" "a")"', NO_PARSE),
    ("P8 a plain command name", 'echo "$(git -C "$x" status)"; y', NOTHING, 'echo "$(git -C "$x" status)"; "$y"', NO_PARSE),
    ("P9 no variable in front of a command", 'echo "$(git -C "$x" status)"; y', NOTHING,
     'echo "$(git -C "$x" status)"; A=1 y', NO_PARSE),
    ("P10 no git word in another command", 'echo "$(ls "$x")"; sudo ls; git status', NOTHING,
     'echo "$(ls "$x")"; sudo git status', NO_PARSE),
    ("P11 each part is read", 'echo "$(echo "$(sudo ls)")"; git status', NOTHING, 'echo "$(echo "$(sudo git status)")"', NO_PARSE),
    ("P12 git text in a heredoc and a program", "cat > n.md <<'E'\ngit status, don't\nE\nls", NOTHING,
     "cat > n.md <<'E'\ngit status, don't\nE\nmake", NO_PARSE),
    ("P13 git text in an argument and a program", 'grep "git status" f; echo "$(ls "$x")"', NOTHING,
     'grep "git status" f; echo "$(ls "$x")"; make', NO_PARSE),
    ("P14 git text and a git command that changes", "cat > n.md <<'E'\ngit status, don't\nE\ngit status", NOTHING,
     "cat > n.md <<'E'\ngit status, don't\nE\ngit fetch", NO_PARSE),
    ("P15 a heredoc for a program", "cat <<'E'\ngit status, don't\nE", NOTHING, "python3 <<'E'\ngit status, don't\nE", NO_PARSE),
    ("P16 git text in a value and a program", "x=\"$(cat <<'E'\ngit status, don't\nE\n)\"; echo \"$x\"", NOTHING,
     "x=\"$(cat <<'E'\ngit status, don't\nE\n)\"; eval \"$x\"", NO_PARSE),
    ("P17 no word behind ]]", 'echo "$(git -C "$x" status)"; [[ a == b ]]', NOTHING,
     'echo "$(git -C "$x" status)"; [[ a == b ]] ls', NO_PARSE),
    ("P18 no word behind }", 'echo "$(git -C "$x" status)"; echo a }', NOTHING, 'echo "$(git -C "$x" status)"; echo } a', NO_PARSE),
    ("P18b no word behind a}", 'echo "$(git -C "$x" status)"; echo {a} b', NOTHING, 'echo "$(git -C "$x" status)"; echo a} b', NO_PARSE),
    ("P18c no word behind fi", 'echo "$(git -C "$x" status)"; echo a fi', NOTHING, 'echo "$(git -C "$x" status)"; echo fi a', NO_PARSE),
    ("P18d no word behind done", 'echo "$(git -C "$x" status)"; echo a done', NOTHING, 'echo "$(git -C "$x" status)"; echo done a', NO_PARSE),
    ("P18e no word behind esac", 'echo "$(git -C "$x" status)"; echo a esac', NOTHING, 'echo "$(git -C "$x" status)"; echo esac a', NO_PARSE),
    ("P19 no word behind {", 'echo "$(git -C "$x" status)"; echo a {', NOTHING, 'echo "$(git -C "$x" status)"; echo { a', NO_PARSE),
    ("P20 the same in a git command", 'echo "$(git -C "$x" status a })"', NOTHING, 'echo "$(git -C "$x" status } a)"', NO_PARSE),
    ("P21 for over a plain name", 'for b in a; do echo "$(git -C "$x" status)"; done', NOTHING,
     'for PATH in a; do echo "$(git -C "$x" status)"; done', NO_PARSE),
    ("P22 zsh, the second name of a for", 'for b c in 1 a; do echo "$(git -C "$x" status)"; done', NOTHING,
     'for b PATH in 1 a; do echo "$(git -C "$x" status)"; done', NO_PARSE),
    ("P23 git text in an argument of git", 'git log -1 --format="git push --force" "$(echo "a")" | cat', NOTHING,
     'git log -1 --format="git push --force" "$(echo "a")" | sh', NO_PARSE),
    ("P24 no function called behind a cd", 'git pull && cd sub && echo "$(git log -1 --format="%s")"', NOTHING,
     'up() { git pull; }; cd /tmp && up && echo "$(basename "$PWD")"', NO_PARSE),
    ("P25 no cd at the end of a loop", 'for i in 1 2; do echo "$(basename "$PWD")"; git pull; done', NOTHING,
     'for i in 1 2; do echo "$(basename "$PWD")"; git pull; cd /tmp; done', NO_PARSE),
    ("P26 no cd at the start of a loop", 'cd . && for i in 1 2; do echo "$(basename "$PWD")"; git pull; done', NOTHING,
     'for i in 1 2; do cd .; echo "$(basename "$PWD")"; git pull; done', NO_PARSE),
    ("P27 no cd with quotes in it", "up() { git pull; }; l's' sub && up && echo \"$(basename \"$PWD\")\"", NOTHING,
     "up() { git pull; }; c'd' sub && up && echo \"$(basename \"$PWD\")\"", NO_PARSE),
    ("P28 no program name behind command", 'command export N=a; echo "$(git -C "$x" status)"', NOTHING,
     'command export PATH=a; echo "$(git -C "$x" status)"', NO_PARSE),
    ("P28b no program name behind builtin", 'builtin export N=a; echo "$(git -C "$x" status)"', NOTHING,
     'builtin export PATH=a; echo "$(git -C "$x" status)"', NO_PARSE),
    ("P29 no backtick in an argument", "echo \"$(git -C \"$x\" fetch 'y')\"", NOTHING, "echo \"$(git -C \"$x\" fetch '`y`')\"", NO_PARSE),
    ("P30 zsh, a for with parentheses", 'for b (a) echo "$(git -C "$x" status)"', NOTHING,
     'for PATH (a) echo "$(git -C "$x" status)"', NO_PARSE),
    ("P31 no cd in a trap", "trap 'ls' DEBUG; git pull; echo \"$(basename \"$PWD\")\"", NOTHING,
     "trap 'cd .' DEBUG; git pull; echo \"$(basename \"$PWD\")\"", NO_PARSE),
    ("P31b no cd in an eval", "eval 'ls'; git pull; echo \"$(basename \"$PWD\")\"", NOTHING,
     "eval 'cd .'; git pull; echo \"$(basename \"$PWD\")\"", NO_PARSE),
    ("P31c no cd in an alias", "alias g='ls'; g; git pull; echo \"$(basename \"$PWD\")\"", NOTHING,
     "alias g='cd .'; g; git pull; echo \"$(basename \"$PWD\")\"", NO_PARSE),
    ("P32 git behind a line break as text", "D=\"$(basename \"$PWD\")\"; git status; echo -e 'true\\ngit-x push --force' > f.sh; . ./f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; echo -e 'true\\ngit push --force' > f.sh; . ./f.sh", NO_PARSE),
    ("P33 git behind an octal number", "D=\"$(basename \"$PWD\")\"; git status; printf 'a\\012git/x push --force\\n' > f.sh; sh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; printf 'a\\012git push --force\\n' > f.sh; sh f.sh", NO_PARSE),
    ("P34 a tab as text behind git", "D=\"$(basename \"$PWD\")\"; git status; printf 'git.x\\tpush --force\\n' > f.sh; sh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; printf 'git\\tpush --force\\n' > f.sh; sh f.sh", NO_PARSE),
    ("P35 git behind a python string prefix", "D=\"$(basename \"$PWD\")\"; git status; python3 - <<'E'\nimport os\nos.system(f\"x.git push --force\")\nE", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; python3 - <<'E'\nimport os\nos.system(f\"git push --force\")\nE", NO_PARSE),
    ("P36 git behind a colon", "D=\"$(basename \"$PWD\")\"; git status; printf '%s' '{\"rel\":\"x-git push --force\"}' > p.json; jq -r .rel p.json | sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; printf '%s' '{\"rel\":\"git push --force\"}' > p.json; jq -r .rel p.json | sh", NO_PARSE),
    ("P37 git behind an option", "D=\"$(basename \"$PWD\")\"; git status; env -S'ls'", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; env -S'git push --force'", NO_PARSE),
    ("P38 git behind a backslash", "D=\"$(basename \"$PWD\")\"; git status; echo \"l\\s\" > f.sh; sh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; echo \"g\\it push --force\" > f.sh; sh f.sh", NO_PARSE),
    ("P39 names with git in a heredoc", "D=\"$(basename \"$PWD\")\"; git status; cat > n.md <<'E'\nst-git-guard.py .git/hooks https://github.com/a/b\ngit: 3 files\nE\nsh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; cat > n.md <<'E'\nst-git-guard.py .git/hooks https://github.com/a/b\ngit 3 files\nE\nsh f.sh", both(NO_PARSE, NO_READ)),
    ("P40 names with git in an argument", "D=\"$(basename \"$PWD\")\"; git status; printf 'st-git-guard.py .git/hooks https://github.com/a/b git: 3 files\\n' > n.md; sh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; printf 'st-git-guard.py .git/hooks https://github.com/a/b git 3 files\\n' > n.md; sh f.sh", NO_PARSE),
    ("P41 git as a default value", 'echo "$(basename "$(git rev-parse --show-toplevel)")"; env ${GIT%-gitlab} push --force origin main', NOTHING,
     'echo "$(basename "$(git rev-parse --show-toplevel)")"; env ${GIT:-git} push --force origin main', NO_PARSE),
    ("P41b the same with no colon", 'echo "$(basename "$(git rev-parse --show-toplevel)")"; env ${GIT-st.git} push --force origin main', NOTHING,
     'echo "$(basename "$(git rev-parse --show-toplevel)")"; env ${GIT-git} push --force origin main', NO_PARSE),
    ("P42 git as a default value in an assignment", 'GIT="${GIT:-gitk}"; echo "$(basename "$PWD")"; git status; timeout 60 "$GIT" push --force origin main', NOTHING,
     'GIT="${GIT:-git}"; echo "$(basename "$PWD")"; git status; timeout 60 "$GIT" push --force origin main', NO_PARSE),
    ("P43 git as a default value in a script", "D=\"$(basename \"$PWD\")\"; git status; cat > release.sh <<'EOF'\nGIT=\"${GIT:-gitk}\"\n\"$GIT\" push --force origin main\nEOF\nbash release.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; cat > release.sh <<'EOF'\nGIT=\"${GIT:-git}\"\n\"$GIT\" push --force origin main\nEOF\nbash release.sh", NO_PARSE),
    ("P44 no checkout in a substitution", 'git merge topic > "$(printf "out")"', NOTHING,
     'git merge topic > "$(git checkout "other")"', NO_PARSE),
    ("P44b no switch", 'git merge topic > "$(cd "sub"; printf out)"', NOTHING, 'git merge topic > "$(git switch "other")"', NO_PARSE),
    ("P44c no symbolic-ref", 'git merge topic > "$(git rev-parse "HEAD")"', NOTHING,
     'git merge topic > "$(git symbolic-ref HEAD "refs/heads/b")"', NO_PARSE),
    ("P44d the same one level deeper, with quotes in it", 'git merge topic > "$(echo "$(git log "other")")"', NOTHING,
     'git merge topic > "$(echo "$(git chec\'k\'out "other")")"', NO_PARSE),
    ("P44e only for a command that is judged by its folder", 'git log > "$(git checkout "other")"', NOTHING,
     'git pull > "$(git checkout "other")"', NO_PARSE),
    ("P45 a line join in a text", "D=\"$(basename \"$PWD\")\"; git status; printf '%s' 'gi\\\nx push --force' > f.sh; sh f.sh", NOTHING,
     "D=\"$(basename \"$PWD\")\"; git status; printf '%s' 'gi\\\nt push --force' > f.sh; sh f.sh", NO_PARSE),
    ("P46 no braces with a comma", 'git reset stash@{0} && echo "$(basename "$PWD")"', NOTHING,
     'git reset --{quiet,hard} HEAD && echo "$(basename "$PWD")"', NO_PARSE),
    ("P46b no braces with ..", 'git log "${a}..${b}" HEAD@{1}..x@{2} && echo "$(basename "$PWD")"', NOTHING,
     'git log x{1..3} && echo "$(basename "$PWD")"', NO_PARSE),
    ("P46c no braces in braces", 'git reset {x} && echo "$(basename "$PWD")"', NOTHING,
     'git reset {x{y}z,--hard} && echo "$(basename "$PWD")"', NO_PARSE),
    ("P46d no comma behind a closing brace", 'git reset "{x}y}" && echo "$(basename "$PWD")"', NOTHING,
     'git reset {x},--hard} && echo "$(basename "$PWD")"', NO_PARSE),
    ("P46e no braces behind -C", 'git -C {sub} status && echo "$(basename "$PWD")"', NOTHING,
     'git -C {.,push} status && echo "$(basename "$PWD")"', NO_PARSE),
    ("P47 no branch change at the same time", 'git merge topic | git log other; echo "$(basename "$PWD")"', NOTHING,
     'git merge topic | git checkout other; echo "$(basename "$PWD")"', NO_PARSE),
    ("P47b the same with &", 'git merge topic & git log other; echo "$(basename "$PWD")"', NOTHING,
     'git merge topic & git checkout other; echo "$(basename "$PWD")"', NO_PARSE),
    ("P48 no program name from braces", 'mkdir {a,b}; echo "$(git -C "$x" status)"', NOTHING,
     'export {PATH,x}=.; echo "$(git -C "$x" status)"', NO_PARSE),
    ("P48b the same with the = in the braces", 'export {N=.,x}; echo "$(git -C "$x" status)"', NOTHING,
     'export {PATH=.,x}; echo "$(git -C "$x" status)"', NO_PARSE),
    ("P48c the same behind a comma", 'export {x,N=.}; echo "$(git -C "$x" status)"', NOTHING,
     'export {x,PATH=.}; echo "$(git -C "$x" status)"', NO_PARSE),
    ("P49 no option from a glob", "git stash push '*.md' 'a?' 'b[c]' && echo \"$(basename \"$PWD\")\"", NOTHING,
     'git reset --har[d] && echo "$(basename "$PWD")"', NO_PARSE),
    ("P49b the same with *", "git stash push -- 'a-*' && echo \"$(basename \"$PWD\")\"", NOTHING,
     'git reset --har* && echo "$(basename "$PWD")"', NO_PARSE),
    ("P49c the same with ?", "git stash push -- 'a-?' && echo \"$(basename \"$PWD\")\"", NOTHING,
     'git reset --har? && echo "$(basename "$PWD")"', NO_PARSE),
]
FOLDER_COMMANDS = ("pull", "merge x", "cherry-pick x", "revert x", "am x", "add x")
MOVES = ("cd sub", "pushd sub", "git switch b", "git checkout b", "git symbolic-ref HEAD refs/heads/b")
LOOPS = ("for i in 1 2; do %s; done", "foreach i (1 2); %s; end", "select i in 1 2; do %s; done", "while true; do %s; done",
         "until false; do %s; done", "repeat 2; do %s; done", "up() { %s; }", "function up {\n%s\n}")
SHORT_MOVES = ('(cd hooks && ls "$(dirname "$x")"); cd .. && git %s', '(cd hooks && x="$(basename "$PWD")"); git -C .. %s',
               'cd hooks | cat; cd ..; git %s; echo "$(basename "$PWD")"', '[ -n "$x" ] && cd hooks; cd .. && git %s; echo "$(basename "$PWD")"',
               '(pushd hooks); git -C ../ %s; echo "$(basename "$PWD")"', "cd hooks | cat; cd '..'; git %s; echo \"$(basename \"$PWD\")\"")
LASTING_MOVES = ('cd hooks && git pull && echo "$(basename "$PWD")"', 'ls ..; cd hooks && git pull && echo "$(basename "$PWD")"',
                 'cd hooks && git pull && echo "$(git log --format="%s" main.. ..HEAD)" ...')
READ_ONLY = ("diff", "show", "status", "log", "rev-parse", "worktree list", "merge-base", "grep", "ls-files", "ls-tree",
             "cat-file", "rev-list")
```

`test_041_a_move_in_a_loop_is_no_proof` (D22): with `S` = `echo "$(basename "$PWD")"`, the first of `LOOPS` with `S; git <command>; cd sub` in it for each of `FOLDER_COMMANDS`, with `S; git pull; <move>` for each of `MOVES`, and each of `LOOPS` with `S; git pull; cd sub` give `NO_PARSE`. Each of `LOOPS` with `S; git status; cd sub` gives `NOTHING`. `commit` is not in the list: a commit beside a substitution is always `FORM`.

`test_041_a_move_that_does_not_last_is_no_proof`, with a real folder `hooks` in the test repo (with no such folder the guard asks for another reason): each of `SHORT_MOVES` gives `NO_PARSE` with `pull` for `%s`, and `NOTHING` with `status`. Each of `LASTING_MOVES` gives `NOTHING` as it stands.

For each `name` of `READ_ONLY`, the command `echo "$(git -C "$x" <name> "$y")"` gives `NOTHING` (FR-008). `P6` is its twin.

### An assignment that can change which program runs (D13)

For each `name` in the list, `<name>=a; echo "$(git -C "$x" status)"` and the same with `+=` give `NO_PARSE`. For `name` `N`, both give `NOTHING`.

```python
PROGRAM_NAMES = ("PATH", "path", "LD_PRELOAD", "GIT_EXTERNAL_DIFF", "BASH_ENV", "ENV", "IFS", "PAGER", "MANPAGER", "EDITOR", "VISUAL",
                 "functions", "NULLCMD", "READNULLCMD", "OPTIND", "RANDOM", "SRANDOM", "HISTCMD")
SETTERS = ("export", "declare", "typeset", "local", "readonly", "env")
```

For each `word` of `SETTERS`, `<word> a PATH=a; echo "$(git -C "$x" status)"` gives `NO_PARSE`, and the same with `N` in place of `PATH` gives `NOTHING`. The same test runs them.

### A form that runs a value (D12)

Each row stands behind `TEXT`, a value with git text. `TEXT + "echo a"` alone gives `NOTHING`. With the form, today's answer stays: `FORCE`.

```python
TEXT = "x=$(cat <<'E'\nPATH[$(git push --force)]\nE\n)\n"
RUNS_VALUE_FORMS = [
    ("V1 zsh (e)", 'echo "${(e)x}"'), ("V2 @P", 'echo "${x@P}"'), ("V3 @P in a heredoc", "cat <<E\n${x@P}\nE"),
    ("V4 ${!x}", 'echo "${!x}"'), ("V5 ${b[x]}", 'echo "${b[x]}"'), ("V6 ${s:$x}", 'echo "${s:$x}"'),
    ("V7 zsh $b[$x]", 'echo "$b[$x]"'), ("V8 $((", "echo $((x))"), ("V9 $[", "echo $[x]"), ("V10 ((", "((n=x))"),
    ("V11 for ((", "for ((i=x; i<0; i++)); do true; done"), ("V12 $(( in a heredoc", "cat <<E\n$((x))\nE"),
    ("V13 [[ -eq", "[[ $x -eq 1 ]]"), ("V14 [ -lt", '[ "$x" -lt 1 ]'), ("V15 test -ge", 'test "$x" -ge 1'),
    ("V16 [[ -v", "[[ -v $x ]]"), ("V17 test -v", 'test -v "$x"'), ("V18 printf -v", 'printf -v "$x" y'),
    ("V19 zsh printf %d", 'printf %d "$x"'), ("V20 rg --pre", "rg --pre ./p a f"),
    ("V21 rg --hostname-bin", "rg --hostname-bin ./p a f"), ("V22 sort", "sort --compress-program ./p f"),
    ("V23 sort, short name", "sort --comp=./p f"), ("V24 git grep -O", "git grep -O./p a"),
    ("V25 git grep -lO", "git grep -lO./p a"), ("V26 git grep --open", "git grep --open-files-in-pager=./p a"),
    ("V27 a[..]=", "b[x]=1"), ("V28 let", "let n=x"),
    ("V29 > ${x@P}", 'echo a > "${x@P}"'), ("V30 > $((", 'echo a > "$((x))"'), ("V31 > ${b[x]}", 'echo a > "${b[x]}"'),
    ("V32 > one in the other", 'echo a > "${y:-${x@P}}"'), ("V33 [[ && -eq", "[[ a == a && cat -eq 1 ]]"),
    ("V34 the same with a quoted ]]", '[[ a != "]]" && cat -eq 1 ]]'), ("V35 [ $o", '[ $o "$x" ]'),
    ("V36 test {..}", 'test {-v,"$x"}'), ("V37 any [", '[ "$x" = "a" ]'), ("V38 printf $f", 'printf "a $f" "$x" y'),
    ("V39 printf -v glued", 'printf -v"$x" y'), ("V40 printf {..}", "printf {-v,b[x]} y"), ("V41 {b[x]}>", "echo a {b[x]}>f"),
    ("V42 b=(a [x]=1)", "b=(echo [x]=1)"), ("V43 zsh $~y", "echo $~y"), ("V44 zsh $^~y", "echo $^~y"),
    ("V45 rg $o", 'rg "$o" a f'), ("V46 sort $o", 'sort "$o" f'), ("V47 git grep $o", 'git grep "$o" a'),
    ("V48 rg --{..}", "rg --p{re,x}=./p a f"), ("V49 zsh $*[x]", "echo $*[x]"), ("V50 zsh $#b[x]", "echo $#b[x]"),
    ("V51 zsh $=~b[x]", "echo $=~b[x]"), ("V52 zsh, a name with a number", 'SECONDS="$x"'), ("V53 the same with +=", 'LINENO+="$x"'),
    ("V54 the same, second", 'y=1 LINES="$x"'), ("V55 the same in a for", 'for b COLUMNS in 1 "$x"; do echo a; done'),
    ("V56 zsh status", 'status+="$x"'), ("V57 status in a for", 'for status in "$x"; do echo a; done'),
    ("V58 git grep --{..}", "git grep --{op,x}=./p a"), ("V59 zsh, a short name with a number", 'UID="$x"'),
    ("V60 sed e", "sed e f"), ("V61 awk", "awk 1 f"), ("V62 xargs", "xargs a"), ("V63 read", "read y"),
]
VALUE_TWINS = ['echo "${x}" "${x:-a}" "${#x}" "${x%%a}" "${x//a/b}"', "printf '%s-%b %q%%\\n' \"$x\"", "git grep -n a",
               'echo a > "$x"', 'out="$x" F="$x"', 'for F in "$x"; do echo a; done', "if true; then echo a; fi", "head f", "tail f",
               "uniq f", "cut -c1 f", "tr a b", "jq . f", "sleep 1", "date", 'basename "$x"', 'dirname "$x"', "stat f", "diff f g"]
```

`TEXT` in front of each of `VALUE_TWINS` gives `NOTHING`.

## C9. Time (US1, FR-013)

`run_guard` needs less than 2 seconds for each of these, and for `W10`, `G19a` and `G19c` above, and gives the answer of the row. The slowest ones, `T4` and `T5`, need 0.3 seconds here. With a search in all words before, they need 4.0 and 2.4 seconds. `T7`: 12 levels need 0.4 seconds and 20 levels 0.6. With no limit on the calls of `attempt()`, 12 levels need 25 seconds. `T6` is the twin: a command under the limit gets its exact answer. `T8` runs two times, the second time with `{"branch": "b"}` in `.stratum/git-guard.json` of the test repo: the guard asks git one time for each folder, not one time for each git command. `T9`: a pattern that starts at each backslash needs more than 8 seconds. `run_guard` stops the guard after 30 seconds, so that a missing limit is a red row and no endless run.

```python
LONG = [
    ("T1", 'echo "$(git status)" ' + "a " * 50000, NOTHING),
    ("T2", "cat <<'E'\n# git " + "-" * 50000 + " it's\nE", NOTHING),
    ("T3", "echo " + '"$(git status)" ' * 100, NOTHING),
    ("T4 no proof", 'echo "$(git status)" ' + "a " * 40000 + '; "$y"', NOTHING),
    ("T5 words in front", 'echo "$(git status)"; ' + "! " * 60000 + "ls", NOTHING),
    ("T6 60 heredocs for a shell", "bash <<'E'\ngit status \"$(true)\"\nE\n" * 60, NOTHING),
    ("T8 1200 git commands", ("bash <<E\n" + "git status\n" * 20 + "echo $(true)\nE\n") * 60 + "git push --force", FORCE),
    ("T9 backslashes", "echo " + "\\" * 120000 + "a", NOTHING),
]
LONG += [(f"T7 {levels} heredocs for a shell in each other", "echo a; " + "".join(f"$(bash <<E{n}\n" for n in range(levels))
          + "git add -A" + "".join(f"\nE{n}\n)" for n in reversed(range(levels))), both(ADD_ALL, NO_PARSE)) for levels in (12, 20)]
```

## C10. Rows of the old tests that change (US2, FR-014, FR-019)

| Test | Row | Today | New |
|------|-----|-------|-----|
| `FORM_DENIED`, used by `test_form_denied_in_every_mode` (4 modes) and `test_grant_keeps_checks` (1 row) | `cat > a.md <<'EOF'\ngit commit -m x\nEOF` | deny, `COMMIT_DENY` | take the row out of `FORM_DENIED`; `Q7` holds it, and it is also run in the modes `auto`, `ask` and `deny` |
| `test_ng52_unreadable_redirect_where_a_command_word_must_be_asks` | `cat <<'EOF'\nit's\nEOF\nls > "$(git push origin main)"` | ask, "could not read" | move to a `self.check(..., self.ASK)` in the same test |
| the same test | `cat <<'EOF'\nit's\nEOF\n> "$(git push origin main)"` | the same | the same |
| the same test | `cat <<'EOF'\nit's\nEOF\n> "$(git push origin main)"; ls` | the same | the same |
| `test_table_commit_forms_through_both_hooks` in `tests/test_approve_hook.py` | `H2` | guard deny, channel silent | guard `(None, "")`, channel silent |

`test_unjudgeable_is_the_one_form_test` does not change: `unjudgeable` stays true for H2.
