# 001 wildcard-needs-stratum-path

What: The grant lock refuses harmless Bash commands with a wildcard. After this change a wildcard counts only in a word that has a slash and a part that starts with `.st`. On 78,491 saved commands the refusals go from 490 to 98 (the user's measure, not run again here).
FRs: FR-013 (contract C5)
Impact area: core runtime. The user keeps this change in the Fast lane.

## Files

### hooks/st-approve.py

`grant_glob`, old:

```
def grant_glob(word, stratum):
    parts = word.split("/")
    if len(parts) == 1:
        return stratum and any(fnmatch.fnmatchcase(n, word) for n in GRANT_NAMES)
    return any(fnmatch.fnmatchcase(".stratum", d) and (fnmatch.fnmatchcase("typed", n) or i == len(parts) - 2
```

New (the line after it does not change):

```
def grant_glob(word):
    parts = word.split("/")
    return "/.st" in "/" + word and any(fnmatch.fnmatchcase(".stratum", d) and (fnmatch.fnmatchcase("typed", n) or i == len(parts) - 2
```

A word with no slash gives no pair in `zip(parts, parts[1:])`, so it is false with no test of its own.

`grant_lock`, the only caller. Take out these two lines:

```
        parts = [p for w in words for p in re.split(r"[=/]", w.lower())]
        stratum = any(stratum_part(p) for p in parts)
```

Old: `any(grant_glob(p, stratum) for p in w.lower().split("="))`
New: `any(grant_glob(p) for p in w.lower().split("="))`

Keep `stratum_part()`: `lock2()` uses it. Keep `GRANT_NAMES`: `grant_glob()` uses it. Add no comment. The comments above `guard_write` and `lock2` speak of their own checks and stay true.

### tests/test_approve_hook.py, `test_grant_lock_globs`

Denied rows, old:

```
                        "cd .stratum && echo x > st-g*", "rm .stratum/typ?d/*", "rm .stratum/st-*.json",
                        "rm .stratum/*", "rm ./.st*/ST-GAT?S.JSON", "sort --output=.stratum/st-g* x",
                        "rm .stratum/*/s1.json", "cd .stratum && rm *", "cd .st* && echo x > s*"):
```

New:

```
                        "rm .stratum/typ?d/*", "rm .stratum/st-*.json",
                        "rm .stratum/*", "rm ./.st*/ST-GAT?S.JSON", "sort --output=.stratum/st-g* x",
                        "rm .stratum/*/s1.json"):
```

"GL6 not locked" rows, old end:

```
                        "rm * && echo x > s*", "sed -n 1p f | grep -v \"^\\s*\\*\\s*$\" | sort"):
```

New end:

```
                        "rm * && echo x > s*", "sed -n 1p f | grep -v \"^\\s*\\*\\s*$\" | sort",
                        "cd .stratum && echo x > st-g*", "cd .stratum && rm *", "cd .st* && echo x > s*",
                        "cp .stratum/state.json /tmp/x && wc -l src/*/*.json | sort",
                        "find . -path '*/typed' -not -path './.stratum/x' | sort",
                        "rm -r build/**/typed", "git add src/*/*", "rm .s*/st-g*", "git add src.stuff/*/*.json"):
```

### specs/037-goal-loop-batch3/contracts/interfaces.md, C5

C5 never stated the wildcard rule. After the "- Bash: denied when a word" bullet add:

```
- Bash wildcards: a word with `*`, `?`, `[` or `]` is also denied, unless `guard_read(command)` is true, when one of its pieces (the word split on `=`, so `--output=.stratum/st-g*` counts) has a slash, a part that starts with `.st`, and a folder part that fits `.stratum` followed by a part that fits `typed`, or by a last part that fits one of the three file names (`fnmatch`, lower-cased; `grant_glob`; D81, D84). So `rm .stratum/*` and `echo x > .stratum/*/test` are denied, and `src/*/*.json` and `*/typed` are not.
```

"Accepted limits" bullet. Old start: `- Accepted limits (D36, D52): the Bash check`
New start: `- Accepted limits (D36, D52, D84): the Bash check`
Add at the end of the bullet:

```
 A wildcard after a `cd` into `.stratum` passes (`cd .stratum && rm *`), and so does a wildcard path with no part that starts with `.st` (`rm [.]stratum/*`, `rm .[s]tratum/*`, `rm .s*/*`, `rm */*`). As before change 001, a wildcard path passes with an empty part or a `.` part after the folder (`rm .stratum//*`, `rm .stratum/./*`), or with a `{` or `,` at the folder name (`rm {.stratum/*,x}`).
```

### specs/037-goal-loop-batch3/decisions.md

D81, old: ``(`st-gran[t].json`, `st-g*`, `.stratum/typ?d`), by `fnmatch` on the word and its basename (major; built paths``
New: ``(`.stratum/st-gran[t].json`, `.stratum/st-g*`, `.stratum/typ?d`), by `fnmatch` on the parts of a word that has a slash and a part that starts with `.st` (corrected by D84; major; built paths``

Add after D83:

```
- D84 (2026-12-29, user, change 001): Corrects D81. In the C5 lock a wildcard counts only in a word that has a slash and a part that starts with `.st`. Why: on 78,491 saved commands the lock refused 490, nearly all false, because a word such as `*`, `*/*` or `**/typed` counted; with this rule it refuses 98. Known limits: a wildcard after a `cd` into `.stratum` (`cd .stratum && rm *`) and a wildcard path with no part that starts with `.st` (`[.]stratum/*`, `.[s]tratum/*`, `.s*/*`, `*/*`) pass. The full names stay denied in every form of today.
```

### specs/038-approve-test-list/contracts/interfaces.md:39

`grant_lock()` no longer uses `stratum_part()`.
Old: ``with `stratum_part(p)`, the same test `grant_lock()` uses (`stratum_part()` in `hooks/st-approve.py`, shared by `lock2()` and `grant_lock()`): it holds``
New: ``with `stratum_part(p)` (`hooks/st-approve.py`): it holds``

### Read, no edit

- specs/037-goal-loop-batch3: spec.md (FR-013, line 119), plan.md (D-4, F6), tasks.md (lines 20, 243 to 262), research.md, data-model.md and quickstart.md do not state the wildcard rule. What they say stays true.
- specs/038-approve-test-list: decisions.md D14 and tasks.md T005 tell how that build was made. They are history. The TL11 lines stay true.
- specs/040-pr-review-loop: GF7 stays true. D47 and D48 are about `git-guard.json`.
- README.md:291 ("matches text, so a path built at run time passes") stays true. DESIGN.md does not state the rule.
- docs/harness: `model/hooks.c4`, `atlas/data.mjs`, `atlas/SYSTEM.md` and `README.md` do not state the rule, so nothing is made again. (`README.md` comes from the `.c4` files by `likec4 export markdown`, `atlas/SYSTEM.md` from `atlas/data.mjs`; `tests/test_harness_model.sh` compares `README.md`.)
- No shell test pins any of the changed text.

## Tests (written first, must fail before the build)

- tests/test_approve_hook.py, `test_grant_lock_globs` - the nine new "GL6 not locked" rows are silent - `python3 tests/test_approve_hook.py -k test_grant_lock_globs`
  Red now: 9 failures, one for each new row: the three moved rows and the six new commands. Seven are proved on 2026-12-29 in a scratch copy with the hook of today. The last two came with the Codex review: they pin that a part must start with `.st`.
- Unit command: `python3 tests/test_approve_hook.py`. In a scratch copy with the full change: 137 tests, OK (about 105 s). GF7 (`rm .stratum/*`), TL11 (`echo x > .stratum/*/test`), `test_grant_lock_bash` and `test_grant_lock_typed_session` pass with no edit.

## Risks

- R1: `cd .stratum && rm *` can now remove the grant and gate files with no refusal, in a worker session too. The user accepts this (D84).
- R2: `rm .s*/*`, `rm .?tratum/st-*.json` and `rm */*` pass too. They follow from the same rule.
- R3: unit A3 changes the same two files. Build it after this unit.
