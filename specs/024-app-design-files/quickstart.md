# Quickstart: app design files

## 1. Automated checks

From the repo root:

```bash
bash tests/test_figcraft.sh && bash tests/test_design_lane.sh && bash tests/test_design_check.sh
```

Expected: every line starts `ok`, exit 0. The cases and rows are in
[contracts/figcraft-start.md](contracts/figcraft-start.md) and
[contracts/design-text.md](contracts/design-text.md).

SC-002 diff check, also from the repo root:

```bash
git diff "$(git merge-base main HEAD)" -- tests/test_figcraft.sh | grep -c '^-[^-]'
```

Expected: `0`. No line of F1 to F12 was changed or removed.

## 2. Live two-app run (operator check, gates the first release)

This gates the first release of this change (the version bump after the merge). The automated
checks use a fake FigCraft and phrase rows. They do not prove that the real FigCraft saves into
an app's design folder, or that the lane picks the right file.

Close FigCraft first: the MCP server attaches to port 7979.

1. Make a scratch project: `p=$(mktemp -d)`, then `cd "$p" && git init -q`, then
   `mkdir -p apps/web/src apps/admin/src design`. If you have a `.figcraft` file, copy it to
   `design/app.figcraft` and record `sha256sum design/app.figcraft`. Precondition, from `$p`:
   `bash <plugin root>/scripts/st-design-check.sh --custom` prints `design tools: ok`
   (`skills/st-design/SKILL.md:18`). The project has no `package.json`, so the lane's dev server
   check does not apply (`skills/st-design/SKILL.md:20`), and with no `DESIGN.md` the design file
   check passes (`:23`).
2. In a Claude Code session in `$p`, ask: "custom design for the admin settings screen, its files
   go in apps/admin/src". The project has no styled screens, so the lane grills and deals themes
   first (section 6 step 1): answer with the recommended answers and pick any theme.
   Expected: no question about the app. The lane makes `apps/admin/design/` before Start (D1),
   and Start prints `FigCraft: started on port 7979`.
   `ps -o args= -C figcraft` shows `--automation-write-root $p/design` and
   `--automation-write-root $p/apps/admin/design`, and no other write root.
3. Say "good" at the design stop. When the save step reports, press Esc to stop the lane: the
   build after it is not part of this check. Expected: `apps/admin/design/admin.figcraft` exists,
   and `apps/admin/design/.read/settings/design.json` and `design.png` exist.
   `design/app.figcraft` has the same `sha256sum` as in step 1, or is still absent (SC-001).
4. With FigCraft still open, `mkdir -p apps/web/design`, then run
   `bash <plugin root>/scripts/st-figcraft.sh start "$p"`. Expected: exit 1 and
   `FigCraft on port 7979 has no write root for apps/web/design. Close it, then say go.`
5. Ask for custom design of a new screen "reports" with no app named. Expected: one question
   that names `admin` and `web` (and none), and nothing drawn before the answer (US4). Press Esc
   after the question.
6. Remove the scratch project and close FigCraft by hand.

Write the result of each step in `specs/024-app-design-files/research.md` under
`## Live run (T007)`.
