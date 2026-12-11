# Quickstart: 033 audit decisions

Run every command from the worktree root `/home/hyuse/Desktop/stratum-143`. No dev server, no network, no operator gate. The worker pane loads the plugin from the main checkout, so these tests are the only proof of the hook and script changes.

## 1. Risk per checkout (US1)

```bash
python3 tests/test_phase_hook.py
bash tests/test_advisor_matrix.sh
```

Expected: both exit 0. The phase hook tests show that a risk line in a linked worktree writes the worktree file and leaves the main checkout's file byte-identical (SC-002). With no readable worktree file, no file changes. The matrix prints `ok   (m) ...` for two lines: the worktree says low and the main checkout says high, and the first line is `advisors: none (plan, risk low)`. With no risk in the worktree file, the first line is `risk not set: normal`.

```bash
! grep -qF 'reads `risk` from the main' DESIGN.md && grep -qF 'reads `risk` from the same checkout' DESIGN.md && ! grep -qF 'writes `risk` to the main' DESIGN.md && grep -qF 'writes `risk` to its own checkout' DESIGN.md && bash tests/test_local_files.sh
```

Expected: exit 0 (FR-005).

## 2. st-pr existing PRs (US2)

```bash
bash tests/test_pr_skill.sh && bash tests/test_test_scope.sh && bash tests/test_on_demand.sh && bash tests/test_pin_unique.sh test_pr_skill.sh test_test_scope.sh test_on_demand.sh
```

Expected: exit 0, with an `ok` line for each `033-FR-006` pin. Each pin is on one line of `skills/st-pr/SKILL.md` (SC-004).

## 3. Flutter stack only (US3)

```bash
python3 -B skills/st-ui-ux/scripts/search.py "const widget rebuild" --stack flutter --json
python3 -B skills/st-ui-ux/scripts/search.py "const widget rebuild" --stack react; echo "exit $?"
ls skills/st-ui-ux/data/stacks
bash tests/test_screen_rules.sh
```

Expected: the first prints JSON with `"count": 3`. The second prints `invalid choice: 'react'`, no `Traceback`, and `exit 2`. `ls` prints only `flutter.csv`. The test exits 0.

## 4. Removals (US4)

```bash
test ! -e docs/lessons.md && test ! -e specs/003-session-mods/spikes && ! grep -qF 'Project Pool move' DESIGN.md && sed -n 7p DESIGN.md
```

Expected: prints `Agreed with the owner in a grilling session on 2026-10-03. First project: Project Pool.`

After the commit, SC-003:

```bash
git ls-files specs/003-session-mods/spikes docs/lessons.md skills/st-ui-ux/data/stacks
```

Expected: one line, `skills/st-ui-ux/data/stacks/flutter.csv`.

## 5. Final gate (FR-010, SC-001)

```bash
f=0; for t in tests/*.sh; do bash $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.py; do python3 $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; for t in tests/*.mjs; do node $t </dev/null >/dev/null 2>&1 || { echo FAIL $t; f=1; }; done; exit $f
```

Expected: no `FAIL` line, exit 0.
