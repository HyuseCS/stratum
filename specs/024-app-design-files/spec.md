# Feature Specification: app design files

**Feature Branch**: `stratum-118`

**Created**: 2026-11-30

**Status**: Draft

**Input**: User description: "Issue #118: the Design lane finds the design file of each app in a monorepo, not only `design/app.figcraft`. In a monorepo with several apps, each app needs its own design file in its own folder, for example `apps/<app>/design/<app>.figcraft`. Today the lane opens or makes `design/app.figcraft` at the project root, so a second app's screens go into the first app's file. Done when a screen of an app in `apps/<app>/` opens and saves `apps/<app>/design/<app>.figcraft`, and a project with only `design/app.figcraft` works as before. Grill decisions D59 to D62 in `decisions.md`."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A screen of an app uses that app's design file (Priority: P1)

A user runs the Design lane's custom mode for a screen of an app in a monorepo. The screen's
files are, or will be, under `apps/<app>/`. The lane finds that app's design file in
`apps/<app>/design/`. It opens it, draws and changes the screen's page in it, and saves it there.
When the app has no design file yet, the lane makes `apps/<app>/design/<app>.figcraft`. The
read files of the screen and the old one-screen file that Draw imports also live in the app's
design folder. The commit adds the app's design file, not `design/app.figcraft`.

**Why this priority**: This is the issue. Today a second app's screens go into the first app's
file at the project root.

**Independent Test**: In a project with `apps/web/` and `apps/admin/`, run the custom mode for a
screen whose files are under `apps/admin/`. Check that the saved design is
`apps/admin/design/admin.figcraft`, that the read files are under `apps/admin/design/.read/`, and
that `design/app.figcraft` did not change.

**Acceptance Scenarios**:

1. **Given** a screen whose files are under `apps/admin/` and no `*.figcraft` file in `apps/admin/design/`, **When** the lane draws and saves it, **Then** it makes and saves `apps/admin/design/admin.figcraft`.
2. **Given** a screen whose files are under `apps/admin/` and exactly one `*.figcraft` file in `apps/admin/design/`, **When** the lane draws, changes, saves and reads it, **Then** every step uses that one file.
3. **Given** two `*.figcraft` files in `apps/admin/design/`, **When** the lane needs the design file, **Then** it asks the user one time which file to use, and uses the answer for the rest of the run.
4. **Given** a screen of an app, **When** the lane reads the saved design, **Then** the read files are in `apps/<app>/design/.read/<screen>/` and are never committed.
5. **Given** a screen of an app with no page yet and an old `apps/<app>/design/<screen>.figcraft` (or, with none there, an old `design/<screen>.figcraft` at the root), **When** the lane draws, **Then** it imports that old file into the app's design file and removes the old file in the screen's commit.

---

### User Story 2 - FigCraft can write into every design folder (Priority: P1)

The lane starts FigCraft so that it can save into the project's `design/` folder and into each
`apps/*/design/` folder. FigCraft still writes only into design folders. When FigCraft already
runs for this project but was started before a design folder existed, Start tells the user to
close FigCraft and start it again.

**Why this priority**: Without it, FigCraft refuses to save a file in an app's design folder, so
User Story 1 cannot work.

**Independent Test**: In a project with `apps/web/design/` and `apps/admin/design/`, run Start.
Check that FigCraft gets one write root for `design/` and one for each app's design folder, and
no write root outside a design folder. Then make a new app design folder and run Start again:
it prints the restart line of scenario 4.

**Acceptance Scenarios**:

1. **Given** a project with `apps/web/design/` and `apps/admin/design/`, **When** Start launches FigCraft, **Then** FigCraft gets a write root for `<project>/design`, `<project>/apps/admin/design` and `<project>/apps/web/design`, and no other write root.
2. **Given** a project with no `apps/` folder, **When** Start launches FigCraft, **Then** the launch is the same as today: one write root, `<project>/design`.
3. **Given** FigCraft runs for this project with its write roots, **When** Start runs again and no new design folder exists, **Then** it says FigCraft is running, as today.
4. **Given** FigCraft runs for this project and a design folder now exists that it has no write root for, **When** Start runs, **Then** it prints `FigCraft on port <port> has no write root for <dir>. Close it, then say go.` and exits 1.

---

### User Story 3 - A project with one design file works as before (Priority: P1)

A project with only `design/app.figcraft` and no app folders keeps the behavior of today. Every
step uses `design/app.figcraft`, and the read files stay in `design/.read/`.

**Why this priority**: The issue's second done line. Every project today has this form.

**Independent Test**: Run the existing Design lane and FigCraft tests with no `apps/` folder.
Check that the launch line, the paths and the outputs are the same as before.

**Acceptance Scenarios**:

1. **Given** a project with no `apps/` folder, **When** the lane draws, saves and reads a screen, **Then** it uses `design/app.figcraft` and `design/.read/<screen>/` as today.
2. **Given** a monorepo and a screen with no files under `apps/` (for example a shared page at the root), **When** the lane needs the design file, **Then** it uses `design/app.figcraft`.

---

### User Story 4 - The lane asks when it cannot tell the app (Priority: P2)

When the lane cannot tell which app a screen belongs to, it asks the user one time and does not
guess.

**Why this priority**: A wrong guess puts a screen into the wrong app's file, which is the bug of
the issue. The ask is rare.

**Independent Test**: Give the lane a screen whose files are under two apps. Check that it asks
one question that names both apps, and draws nothing before the answer.

**Acceptance Scenarios**:

1. **Given** a screen whose files are under `apps/web/` and `apps/admin/`, **When** the lane picks the design file, **Then** it asks the user one time which app the screen belongs to.
2. **Given** a new screen with no files yet and a task that names no app, in a project with an `apps/` folder, **When** the lane picks the design file, **Then** it asks the user one time.
3. **Given** a new screen with no files yet and a task that names the app, **When** the lane picks the design file, **Then** it uses that app's design file and asks nothing.

---

### User Story 5 - Screens of different apps can build at the same time (Priority: P3)

The plan marks two screen tasks `[P]` (can run at the same time) unless they change the same
design file. Two screens of the same app, or two screens that use `design/app.figcraft`, are
never `[P]` together. Screens of different design files can be, but only when both design folders exist before Start, in the same checkout.

**Why this priority**: A speed gain only. The lane works without it.

**Independent Test**: Read the Files rule of the design tool. Check that it ties the `[P]` rule to
the same design file, not to `design/app.figcraft` only.

**Acceptance Scenarios**:

1. **Given** two screen tasks of the same app, **When** the plan marks parallel tasks, **Then** they are not `[P]` together.
2. **Given** a screen task of `apps/web/` and one of `apps/admin/`, **When** the plan marks parallel tasks, **Then** they can be `[P]` together, when both design folders exist before Start, in the same checkout.

---

### User Story 6 - st-update moves old app screens into their app files (Priority: P2)

A monorepo that used the lane before this change keeps the screens of its apps in
`design/app.figcraft`. After this change the lane looks for them in each app's own file. A
one-time migration in `/stratum:st-update` finds the app screens in `design/app.figcraft` and,
after the user's yes, moves each app's screens into `apps/<app>/design/<app>.figcraft`. The root
file stays as it is, so no data is lost.

**Why this priority**: Without it, the hand edits of old app screens stay in the root file, and
the lane redraws those screens from code (Inspect F1).

**Independent Test**: In a project with `design/app.figcraft` that has pages for screens of
`apps/web/` and `apps/admin/`, run st-update. Check that it lists the screens per app, asks
before any change, and after yes each app file holds its screens' pages and the root file is
unchanged.

**Acceptance Scenarios**:

1. **Given** `design/app.figcraft` with pages of screens whose files are under `apps/web/`, **When** st-update runs, **Then** it lists those screens under `web` and asks the user before it changes any file.
2. **Given** the user says yes, **When** the migration runs, **Then** `apps/web/design/web.figcraft` holds those pages with their variables, and `design/app.figcraft` is byte for byte the same as before.
3. **Given** the user says no, **When** st-update ends, **Then** no design file changed.
4. **Given** a project with no app screens in `design/app.figcraft`, or no `design/app.figcraft`, **When** st-update runs, **Then** it shows no migration row and asks nothing about it.
5. **Given** an app that already has any saved design (a `*.figcraft` file directly in `apps/<app>/design/`), **When** the migration runs, **Then** it moves no page into it, changes no page of it, and lists it as `has its own saved design` (D2).

---

### User Story 7 - FigCraft stays on the latest supported version (Priority: P3)

Each `/stratum:st-update` run checks the installed FigCraft version. When it is older than the
latest version Stratum supports, it asks the user to update and gives the install command. In
the Stratum repo, `/stratum:st-sync` checks FigCraft for a new release, so the supported version
stays current.

**Why this priority**: The multi-root launch is proven on one FigCraft version only (Inspect F4).
Keeping users on the supported version lowers that risk.

**Independent Test**: With a fake FigCraft older than the supported version, run st-update:
it shows the version row and asks to update. In the Stratum repo, run st-sync with a newer
FigCraft release: it reports the release.

**Acceptance Scenarios**:

1. **Given** an installed FigCraft older than the latest supported version, **When** st-update runs, **Then** it asks one question of its own, "Update FigCraft <installed> to the supported <supported>?", outside the "OK to update all" gate and also when the user says no there. On yes it gives the install command for this machine. It never runs the install itself.
2. **Given** FigCraft is at the supported version or newer, or not installed, **When** st-update runs, **Then** it asks nothing about FigCraft.
3. **Given** FigCraft has a release newer than the supported version, **When** st-sync runs in the Stratum repo, **Then** it reports the new release, and on the maintainer's OK the supported version moves to it.

---

### Edge Cases

- An `apps/<app>/` folder with no `design/` folder: when the lane picks that app for a screen, it makes `apps/<app>/design/` before Start. Start then gives it a write root, or says to restart FigCraft when it already runs (User Story 2, scenario 4).
- An app name with spaces or other odd characters: the file name is the folder name as it is, `<app>.figcraft`. A name with a `'` stops the lane (FR-006), and the migration leaves its pages in the root file (FR-013).
- A `*.figcraft` file in a subfolder of `apps/<app>/design/` (for example in `.read/`): it does not count. Only files directly in `apps/<app>/design/` count.
- An old `<screen>.figcraft` that is the app's only design file: it is the design file (exactly one rule), not an import source. Draw never imports the design file into itself.
- `apps/` exists but holds no folders: the project works as one with no `apps/` folder.
- A design folder that is a symlink (for example `apps/x/design` linked outside the project): Start gives it no write root (FR-012).
- Screens of the root `design/app.figcraft` and of an app in the same run: each uses its own file.
- An app with no screens (for example `apps/api`) never gets a saved design, so in such a monorepo every st-update run shows the `design-move` row and runs the `moves` check. It asks nothing when no page moves (FR-013).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Start MUST give FigCraft one write root for `<project>/design` and one for each `<project>/apps/*/design` folder that exists, and no write root outside a design folder (D59).
- **FR-002**: Start MUST print `FigCraft on port <port> has no write root for <dir>. Close it, then say go.` and exit 1, when FigCraft runs for this project and a design folder exists that it has no write root for (D59).
- **FR-003**: With no app design folder and a root `design/` that is not a link, Start MUST launch FigCraft with the same arguments and print the same lines as today.
- **FR-004**: The lane MUST give a screen to the app whose `apps/<app>/` folder holds, or will hold, its files. A screen with no files under `apps/` MUST use `design/app.figcraft` (D60).
- **FR-005**: When the screen's files are under more than one app, or a new screen names no app in a project with an `apps/` folder, the lane MUST ask the user one time which app, or none (D60). A task names an app when its text holds `apps/<app>/` or the app's folder name as a word. A task that names more than one app gets the same question, and the answer none is the root `design/app.figcraft`.
- **FR-006**: For an app, the lane MUST use the one `*.figcraft` file directly in `apps/<app>/design/` when there is exactly one, MUST make `apps/<app>/design/<app>.figcraft` when there is none, and MUST ask the user which file when there is more than one. There is no setting (D61). The lane puts each path in single quotes, and an app whose folder name holds `'` stops the lane: it says so and stops.
- **FR-007**: Draw, Change, Save, Read and Files MUST use the screen's design file in place of `design/app.figcraft`.
- **FR-008**: The read files MUST be in `<design folder>/.read/<screen>/` and MUST never be committed. The old one-screen file that Draw imports MUST be `<design folder>/<screen>.figcraft`, or for an app screen with none there, the root `design/<screen>.figcraft`. It is never the design file itself (D62).
- **FR-009**: The commit of a custom screen MUST add the screen's design file and MUST remove the imported old file: the one in its design folder or, for an app screen that imported the root file, `design/<screen>.figcraft` (D62).
- **FR-010**: Two screen tasks MUST never be `[P]` together when they change the same design file. Screens of different design files MAY be `[P]` only when both design folders exist before Start, in the same checkout (D62).
- **FR-011**: FigCraft MUST still never write outside a design folder.
- **FR-012**: Start MUST skip each app design folder whose real path differs from its path (it is a link, or it sits under a link): it gives it no write root, and the restart check does not count it. When the root `design/` is such a folder, Start MUST say to make it a folder and exit 1, with no launch. So FigCraft never gets a write root through a link. The lane gives the same stop before Start: when `apps/<app>` or an existing `<dir>` is a link, it says `<dir> is a link. Make it a folder, then say go.` and stops.
- **FR-013**: `/stratum:st-update` MUST find pages in `design/app.figcraft` whose screens belong to an app, show them per app, and ask the user once before it changes any file (Inspect F1). A page's screen is its page name after the last ` / `. The page belongs to the one app that has a file or folder name, in its tree, that starts with the screen; both names are kept to lower-case `a-z` and `0-9`. The folders `design` and `node_modules`, and every dot folder, are not searched, and a dot folder in `apps/` is no app. A screen with no `a-z` or `0-9` belongs to no app. A page with no app, or with more than one, stays in the root file and is listed with its reason. An app folder that is a link is never searched, so it is no app. A page of an app whose `design`, `design/.read` or `design/.read/migrate` is a link also stays, and so does one whose folder name holds a quote or a control character, or that has its own saved design (FR-014).
- **FR-014**: On yes, the migration MUST write each app's pages into that app's new saved design, `apps/<app>/design/<app>.figcraft`, as a trimmed copy of `design/app.figcraft` that keeps every variable of the root file. It MUST leave `design/app.figcraft` unchanged, checked by its `sha256sum`. An app that already has a saved design (a `*.figcraft` file directly in `apps/<app>/design/`) gets no pages: its pages stay in the root file, and st-update lists it as `has its own saved design` (D2). No existing file is written over.
- **FR-015**: Each `/stratum:st-update` run MUST compare the installed FigCraft version with the latest supported version and, when it is older, ask the user to update and give the install command. It MUST never run the install.
- **FR-016**: `/stratum:st-sync` MUST check FigCraft for a release newer than the supported version, report it, and on the maintainer's OK move the supported version to it.

### Key Entities

- **Design folder**: `<project>/design/` or `<project>/apps/<app>/design/`. It holds one design file, the read files and old one-screen files.
- **Design file**: the one `*.figcraft` file a screen opens and saves. `design/app.figcraft` for the root, the found or new file for an app.
- **App**: a folder `apps/<app>/` in the project. The owner of the screens whose files are under it.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In a two-app project, a screen of the second app saves into the second app's design file, and the first app's file and `design/app.figcraft` stay unchanged: 0 changed bytes.
- **SC-002**: A project with no `apps/` folder gets the same FigCraft launch and the same paths as before: every existing test passes with its exact output.
- **SC-003**: FigCraft gets 1 write root for each design folder, and 0 write roots outside design folders.
- **SC-004**: The lane asks at most 1 question to pick the app and at most 1 to pick the file for a screen, and none when the app and file are clear.

## Assumptions

- Apps live in `apps/<app>/`, one level deep, the same form `agents/st-close.md` uses for lessons. Other monorepo forms (`packages/`, `services/`) are out of scope.
- FigCraft accepts `--automation-write-root` more than one time. This is tested on 0.18.1 only (`figcraft --help`, D59). The floor stays 0.16.0. The release notes name "automation roots" since 0.8.0, which is a hint, not proof (Inspect F4).
- Old app screens in `design/app.figcraft` stay there after the update until the user runs the st-update migration. The lane redraws such a screen from code in the app file when it is not migrated. The PR text and the README say so (Inspect F1).
- The read root stays the whole project.
- The running-instance record of Start keeps the write roots FigCraft got, so a later Start can see a missing one.
- Only the custom mode uses a design file. The new-look and autonomous modes do not change.
