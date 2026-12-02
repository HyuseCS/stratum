# 002 one-ignore-list

What: The `IGNORE` list in `scripts/st-update.sh` becomes the one consumer ignore list and gets the
runtime paths it misses: `**/.claude/settings.local.json`, `.stratum/advisor/`, `.stratum/approve/`,
`.stratum/autonomous/`, `.hallmark/`. st-init step 2 stops holding its own copy and adds the
`ignore` rows that `st-update.sh items` prints (GitHub issue #134 part 2).
FRs: FR-003 (one item list), FR-014 (new items added after the gate), FR-020 (st-init drift test)
Impact area: core runtime

## Decisions (defaults planned below)
- D1. Shared source is `bash <plugin root>/scripts/st-update.sh items`, the `ignore` rows. It needs
  no `.stratum/` and already feeds Update's audit and fix. No new list file.
- D2. Directory entries keep the trailing slash. `.stratum/advisor/` must not match the committed
  `.stratum/advisor.json`. `.hallmark/` is not anchored: `theme.mjs` writes it relative to the cwd
  (`skills/st-hallmark/scripts/theme.mjs:151`), so it can be in a subfolder. The user chose to
  ignore all of `.hallmark/`, `brand-spec.md` included.
- D3. The settings rule is `**/.claude/settings.local.json`. `.claude/settings.local.json` has an
  inner slash, so git anchors it to the root, and audit also writes the statusline into registered
  subfolders (`scripts/st-update.sh:383-385`). `.claude/settings.json` stays tracked at every level.
  The audit probe checks two paths for a `**/` name: the literal `**/.claude/settings.local.json` and
  the root form `.claude/settings.local.json` (`scripts/st-update.sh:326-329`). The row is `current`
  only when `git check-ignore --no-index` ignores both. With no global excludes, the literal path
  matches the `**/` rule and not a root-only `.claude/settings.local.json` rule (checked in a scratch
  repo). A `*/.claude/settings.local.json` rule matches the literal path only, so the row stays `new`
  (U34).
- D4. The `removed in` lookup already escapes `*` (`scripts/st-update.sh:412`). The U25 check at
  `tests/test_st_update.sh:519` that bans ERE characters other than `.` in `ignore` names now also
  allows `*`.
- D5. The dirty-tree check at `scripts/st-worker.sh:949` stays as is.
- D6. Paths checked and not added:
  - `.stratum/state.json`, `.stratum/advisor.json`, `.stratum/constitution.md`,
    `.stratum/commit-standard`, `.stratum/git-instructions-kept` are committed
    (`skills/st-init/SKILL.md:90-92`, FR-016).
  - `.stratum/templates/` (`skills/st-template/SKILL.md:12`) and `.stratum/worker-setup.sh`
    (`scripts/st-worker.sh:466,469`) are user-written config.
  - `.stratum/research/` (`skills/st-research/SKILL.md:14`) and `.stratum/decisions.md`
    (`skills/st-grill/SKILL.md:29`) are user deliverables.
  - `brief.md`, `result.md`, `result-round<N>.md`, `brief.new` (`scripts/st-worker.sh:445-531`) are
    written at the root of a worker worktree only. A root-level ignore line would also hide a user's
    own `result.md`.
  - `.stratum/handoff.md.tmp` (`hooks/st-handoff-facts.sh:50-54`) lives only until the `mv` that
    follows it.
  - `brag-output/` has no writer in `scripts/`, `hooks/`, `skills/` or `mods/`.
  - `hooks/st-session-start.sh:6` only reads `.claude/sr-opus-5.md`.
- D7. Close step: `spec.md:72,76`, `data-model.md:60` (it also lacks `.stratum/worker`) and
  `contracts/st-update.md` section 4 steps 1 and 4 and row U25 still describe the old list and
  step 2. The Close step updates them. No spec edit now. `research.md` R1 and `decisions.md` D10
  give no reason to leave any of the 5 paths out.

## Files
- `scripts/st-update.sh:23-24` - append `**/.claude/settings.local.json`, `.stratum/advisor/`,
  `.stratum/approve/`, `.stratum/autonomous/`, `.hallmark/` to `IGNORE`.
- `skills/st-init/SKILL.md:15-17` - step 2: ensure `.gitignore` has the second field of each row
  that `bash <plugin root>/scripts/st-update.sh items` prints with first field `ignore`. Remove the
  8 names from step 2. Step 2 backticks only `.gitignore` and that command.
- `.gitignore` (plugin repo) - add `**/.claude/settings.local.json`, `.stratum/approve/`,
  `.stratum/autonomous/`, `.hallmark/`. Keep the existing `.claude/settings.local.json` line.
  Unanchored `.hallmark/` covers the untracked `skills/st-hallmark/.hallmark/salt`.
- `tests/test_update_items.sh:12,34` - drop the step-2 backtick collector. Add the step-2 check
  below. Move the zz-drift negative control off the `graphify-out/` anchor in step 2 (to the
  `.stratum/state.json` span in step 1) so it still goes red.
- `tests/test_model_files.sh:23` - replace "st-init step 2 lists models.json" with: step 2 names
  `st-update.sh items`, and `bash scripts/st-update.sh items` prints the row
  `ignore<TAB>.stratum/models.json`.
- `tests/test_st_update.sh:519` - allow `*` in the U25 ERE check (D4). Add U31 to U33 below.
- `tests/test_st_worker.sh` - check H13 below, next to H12 (line 1268).
- Other existing tests that the new rows or the step-2 text would turn red: none found
  (`grep -n "graphify-out\|weather.json\|\.stratum/worker\b" tests/*`, and no other test asserts
  the step-2 text or a count of `new` rows).

## Tests (written first, must fail before the build)
- `tests/test_update_items.sh` - step 2 of st-init names `st-update.sh items`, and every
  backticked span in step 2 is `.gitignore` or the `st-update.sh items` command, with no
  punctuation filter. Negative controls: a copy with `` `coverage` `` in step 2 goes red and names
  `coverage`, and the moved zz-drift control still goes red. Red today: step 2 holds the 8 names. -
  `bash tests/test_update_items.sh`
- `tests/test_model_files.sh` - step 2 names `st-update.sh items` and `items` prints
  `ignore<TAB>.stratum/models.json`. Red today: step 2 lacks the command. -
  `bash tests/test_model_files.sh`
- `tests/test_st_update.sh` U31 - `items` has an `ignore` row for each of the 13 names (the old 8 and the 5 new
  ones), so dropping any name goes red. Red today on the 5 new names. - `bash tests/test_st_update.sh`
- `tests/test_st_update.sh` U32 - in a repo whose `.gitignore` is every `ignore` name from
  `items`, `git check-ignore --no-index` matches none of `.stratum/state.json`,
  `.stratum/advisor.json`, `.stratum/constitution.md`, `.stratum/commit-standard`,
  `.stratum/git-instructions-kept`, `.stratum/templates/x.md`, `.stratum/worker-setup.sh`,
  `.claude/settings.json`, `apps/a/.claude/settings.json`, and matches
  `apps/a/.claude/settings.local.json` and `apps/a/.hallmark/salt`. Red today on the last two. -
  `bash tests/test_st_update.sh`
- `tests/test_st_update.sh` U33 - the plugin repo's `.gitignore` has each `ignore` name from
  `items` as an exact line (`grep -qxF`, so `.git/info/exclude` cannot pass it), and
  `git check-ignore -v` names `.gitignore` as the source and `git check-ignore -q` exits 0 on
  `skills/st-hallmark/.hallmark/salt` (`-q` is also needed, since `-v` also prints a `!` re-include
  match). Red today on the 4 missing lines. - `bash tests/test_st_update.sh`
- `tests/test_st_update.sh` U34 - a consumer `.gitignore` holds every `ignore` name from `items`
  except `**/.claude/settings.local.json`, plus `*/.claude/settings.local.json`: the `**/` row is
  `new`. A literal-only probe reads `current` here, so the root form is probed too. -
  `bash tests/test_st_update.sh`
- `tests/test_st_worker.sh` H13 - the issue's reproduction. A new repo commits a `.gitignore` that
  holds every `ignore` name from `items`, plus `.stratum/state.json`. Then `autonomous-on` with a
  session id. Then write `.stratum/advisor/r.md`, `.stratum/approve/x`, `.hallmark/salt`,
  `.claude/settings.local.json` and `apps/a/.claude/settings.local.json`. `headless` then calls the
  stub claude and prints no "Working tree is not clean.". Red today: rc 1, no claude call. The
  H13 block runs with `GIT_CONFIG_GLOBAL=/dev/null` and `XDG_CONFIG_HOME` set to a temp folder:
  `tests/test_st_worker.sh` sets neither today, and a global excludes file with
  `**/.claude/settings.local.json` (this machine has one) would hide the settings files without
  the fix. - `bash tests/test_st_worker.sh`

## Risks
- A consumer with an old root-only `/.hallmark/` rule reads `current` and keeps nested
  `.hallmark/` folders visible. Out of scope.
- Update adds 5 `.gitignore` lines to every existing consumer and its worktrees through the gate,
  one commit per branch (FR-016). That is the intended path.
- The gate syntax `skip <folder> ignore **/.claude/settings.local.json` holds `*`. The skill must
  pass it quoted so the shell does not expand it.
- The issue #134 part 1 change (`scripts/st-worktree.sh`, specs/008-herdr-workers) may also edit
  `tests/test_st_worker.sh`. H13 sits in its own block, but the two branches can conflict there.
