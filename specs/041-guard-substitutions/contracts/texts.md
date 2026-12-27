# Contract: the texts (FR-014, FR-015, FR-016)

Task T011 makes each change below word for word. "Gone" is a text that must not be in the file after it.

## X1. `specs/019-autonomous-prompts/contracts/commit-form.md`, row H2 of the table in section 5

New row:

```text
| H2 | `cat > a.md <<'EOF'\ngit commit -m x\nEOF` | no decision (041, D7): only `cat` reads the text, so it is no commit. | refused |
```

Gone: `Accepted over-match (research P3)`.

## X2. The same file, the paragraph that starts with `D13: for every F, H2 and P row`

The first sentence becomes:

```text
D13: for every F and P row the test asserts both ways: the guard denies with the §3 text if and only if the channel sends no request. H2 is the one row where the two differ: the guard gives no decision, and the channel still sends no request (041, D7).
```

The other sentences of the paragraph stay. Gone: `D13: for every F, H2 and P row`.

## X3. `specs/040-pr-review-loop/decisions.md`, a new last line

Use the next free number. It is D105 today.

```text
- D105 (issue #187, spec 041): The guard now reads each `$( )`, backtick pair, `<( )` and `>( )`, and each heredoc that goes to a shell, as a command of its own. This closes item (9) of D66 (a git command inside `"$( )"`), item (11) of D66 (two odd apostrophes, the first in the text of a heredoc) and the heredoc cost of D81 (a heredoc behind a `$( )`, and a heredoc text with a line such as `if 10<=n:`). A python heredoc that names git itself still asks when today's reader cannot read it. It also closes the `$( )` and backtick forms of item (2) of D66. The other items of D66 stay. In item (11) one case stays: when the scanner gives up and the command has no substitution, today's answer holds.
```

## X4. `README.md`, the **Git guard** item

Behind the sentence `A command the guard cannot parse asks.` comes:

```text
A command inside `$(...)`, a backtick pair, `<(...)` or `>(...)`, or in a heredoc for a shell, gets the same answer as alone, and a `git commit` there is always blocked. A push that needs no question alone asks there, because it must be the whole command. Text that no command runs, such as a note in a `cat` heredoc, does not ask. When the guard cannot read such a command and it names git, it asks. A command with a heredoc and no substitution is the exception: there the check line by line decides alone, as before.
```

## X5. `DESIGN.md`, D17, behind the item that starts with `Always blocked:`

```text
  - A `$(...)`, a backtick pair, `<(...)`, `>(...)` and a heredoc for a shell are judged as commands of their own. The guard takes a question away
    only on proof: it read each command exactly, and no command there can run a text that names git. When it cannot read a command with git and a
    substitution in it, it asks (spec 041).
```

## X6. The check

Each line exits 0 after the change. Lines 1 to 4 exit 1 before it.

```bash
! grep -qF 'Accepted over-match (research P3)' specs/019-autonomous-prompts/contracts/commit-form.md && grep -qF 'no decision (041, D7)' specs/019-autonomous-prompts/contracts/commit-form.md && grep -qF 'D13: for every F and P row' specs/019-autonomous-prompts/contracts/commit-form.md
grep -q '^- D105 (issue #187, spec 041)' specs/040-pr-review-loop/decisions.md
grep -qF 'in a heredoc for a shell, gets the same answer as alone' README.md
grep -qF 'a heredoc for a shell are judged as commands of their own' DESIGN.md
git diff --numstat df9790c -- specs/040-pr-review-loop/decisions.md | grep -qE '^1[[:space:]]0[[:space:]]'
```

The last line shows that no old decision changed (FR-015).
