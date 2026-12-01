# Quickstart: app design files

## 1. Automated checks

From the repo root:

```bash
bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh
bash tests/test_st_update.sh && bash tests/test_update_rules.sh && bash tests/test_test_scope.sh && bash tests/test_lane_steps.sh
```

Expected: every line starts `ok`, exit 0. The cases and rows are in
[contracts/figcraft-start.md](contracts/figcraft-start.md),
[contracts/design-text.md](contracts/design-text.md) and
[contracts/update-text.md](contracts/update-text.md).

SC-002 diff check, also from the repo root:

```bash
git diff "$(git merge-base main HEAD)" -- tests/test_figcraft.sh | grep -c '^-[^-]'
```

Expected: `0`. No line of F1 to F12 was changed or removed.

## 2. Live two-app run of the lane (operator check, gates the first release)

Sections 2 to 4 gate the first release of this change (the version bump after the merge). The
automated checks use a fake FigCraft and phrase rows. They do not prove that the real FigCraft
saves into an app's design folder, or that the lane picks the right file.

Close FigCraft first: the MCP server attaches to port 7979. In each step that asks the lane for
a screen, the lane grills first when the project has no styled screens (section 6 step 1):
answer with the recommended answers and pick any theme. "Esc" means: press Esc to stop the lane
after the named point; the build after it is not part of this check.

1. Make a scratch project: `p=$(mktemp -d)`, then `cd "$p" && git init -q`, then
   `mkdir -p apps/web/src apps/admin/src design src/landing`. If you have a `.figcraft` file,
   copy it to `design/app.figcraft` and record `sha256sum design/app.figcraft`. Precondition, from
   `$p`: `bash <plugin root>/scripts/st-design-check.sh --custom` prints `design tools: ok`
   (`skills/st-design/SKILL.md:18`). The project has no `package.json`, so the lane's dev server
   check does not apply (`skills/st-design/SKILL.md:20`), and with no `DESIGN.md` the design file
   check passes (`:23`).
2. US1 scenario 1. In a Claude Code session in `$p`, ask: "custom design for the screen
   `settings` of the admin app; its files go in apps/admin/src/settings". Expected: no question
   about the app. The lane makes `apps/admin/design/` before Start (D1), and Start prints
   `FigCraft: started on port 7979`. `ps -o args= -C figcraft` shows
   `--automation-write-root $p/design` and `--automation-write-root $p/apps/admin/design`, and no
   other write root.
3. Say "good" at the design stop. Esc when the save step reports. Expected:
   `apps/admin/design/admin.figcraft` exists, and `apps/admin/design/.read/settings/design.json`
   and `design.png` exist. `design/app.figcraft` has the same `sha256sum` as in step 1, or is
   still absent (SC-001).
4. US1 scenario 2. Ask: "custom design for the screen `profile` of the admin app". Expected: no
   question; it opens `apps/admin/design/admin.figcraft`, which after the save holds the pages
   of `settings` and `profile` (`figcraft-cli info apps/admin/design/admin.figcraft`). Esc after the save.
5. US1 scenario 3. `cp apps/admin/design/admin.figcraft apps/admin/design/old.figcraft`. Ask:
   "custom design for the screen `billing` of the admin app". Expected: one question that names
   `admin.figcraft` and `old.figcraft`, and nothing drawn before the answer. Esc after the
   question, then `rm apps/admin/design/old.figcraft`.
6. US1 scenario 5. Make an old one-screen file `apps/admin/design/audit.figcraft` with one page:
   write `apps/admin/design/.read/mk.json` as `[{"command": "page.rename", "params": {"name": "audit"}}]`
   and run `figcraft-cli run apps/admin/design/.read/mk.json --out apps/admin/design/audit.figcraft`.
   Ask: "custom design for the screen `audit` of the admin app". Expected: the page `audit` of the
   old file is imported into `admin.figcraft` and named for the screen; `audit.figcraft` is not
   the saved design (the count rule sees two files: answer `admin.figcraft` if asked). Esc after
   the save.
7. US3 scenario 2. Ask: "custom design for the screen `landing`; its files go in src/landing".
   Expected: no question; the saved design is `design/app.figcraft`. Esc after the save.
8. FR-002. With FigCraft still open, `mkdir -p apps/web/design`, then run
   `bash <plugin root>/scripts/st-figcraft.sh start "$p"`. Expected: exit 1 and
   `FigCraft on port 7979 has no write root for apps/web/design. Close it, then say go.`
9. US4 scenario 1. `touch apps/web/src/reports.ts apps/admin/src/reports.ts`. Ask: "custom design
   for the existing screen `reports`". Expected: one question that names `admin` and `web` (and
   none), and nothing drawn before the answer. Esc after the question.
10. US4 scenario 2. Ask: "custom design for a new screen `help`". Expected: one question that
    names `admin` and `web` (and none). Esc after the question.
11. Inspect F2. `mkdir -p /tmp/st-ext && ln -s /tmp/st-ext apps/ext`. Ask: "custom design for the
    screen `home` of the ext app". Expected: `apps/ext/design is a link. Make it a folder, then
    say go.` and the lane stops before Start. Then `rm apps/ext` and `rm -r /tmp/st-ext`.
12. Remove the scratch project and close FigCraft by hand.

Not run here: the FR-009 commit (`git rm` of `apps/admin/design/audit.figcraft` and the add of
`admin.figcraft` in the screen's commit). It needs the full lane through the build and the gate.
The `AD-FR-009` and `C-FR-009` rows pin its text. T011 names it as not run.

## 3. Live st-update migration (US6, operator check, gates the first release)

1. Make a scratch Stratum project: `q=$(mktemp -d)`, `cd "$q" && git init -q`, run
   `/stratum:st-init` there, and `mkdir -p apps/web/src apps/admin/src design`.
   `touch apps/admin/src/settings.ts apps/web/src/booking.ts`.
2. Make `design/app.figcraft` with four pages, then delete the first, so page ids differ from
   page places (Inspect F15). Write `design/.read/mk.json` as
   `[{"command": "page.rename", "params": {"name": "old"}}, {"command": "page.add", "params": {"name": "Admin / settings"}}, {"command": "page.add", "params": {"name": "Rider / booking"}}, {"command": "page.add", "params": {"name": "landing"}}]`
   and run `figcraft-cli run design/.read/mk.json --out design/app.figcraft`. Write
   `design/.read/del.json` as
   `[{"command": "page.select", "params": {"id": 1}}, {"command": "page.delete", "params": {}}]`
   and run `figcraft-cli run design/.read/del.json --in design/app.figcraft --out design/app.figcraft`.
   `figcraft-cli info design/app.figcraft` lists pages 2, 3 and 4. Commit the file. Record
   `sha256sum design/app.figcraft`.
3. Run `/stratum:st-update`. Expected: the moves are listed: `admin` gets `Admin / settings`
   (screen `settings`, found as `apps/admin/src/settings.ts`), `web` gets `Rider / booking`,
   `landing` stays. Exactly one question, the migration's, and no "OK to update all" question
   when no other row needs it (Inspect F16). Answer no. Expected: no file changed
   (`git status --short` shows nothing new under `design/` or `apps/`).
4. Run `/stratum:st-update` again. Expected: the same moves and the same one question (a no asks
   again, DM8). Answer yes. Expected: `figcraft-cli info` of
   `apps/admin/design/admin.figcraft` lists only `Admin / settings`, and of
   `apps/web/design/web.figcraft` only `Rider / booking`. `sha256sum design/app.figcraft` is the
   same as in step 2. `git log -1 --stat` shows the migration's own commit with both app files.
5. Run `/stratum:st-update` a third time. Expected: no migration row and no question (one-time:
   both apps now have their own saved design, DM-d, MV-f and DM6).
6. Remove the scratch project.

## 4. FigCraft version (US7)

1. In any Stratum project on this machine (`figcraft-cli 0.18.1`, Install line v0.16.0), run
   `/stratum:st-update`. Expected: no FigCraft version row and no question (acceptance 2). The
   `outdated` case is covered by FV-a and FV-d of `tests/test_st_update.sh`.
2. Maintainer, in the Stratum repo: run `/stratum:st-sync`. Expected: its step 4 reports the
   newest FigCraft release (v0.19.0 on 2026-11-30) and the supported v0.16.0, and asks. Answer
   no. Nothing changes.

Write the result of each step of sections 2 to 4 in `specs/024-app-design-files/research.md`
under `## Live run (T011)`.
