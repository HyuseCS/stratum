# Decisions: 024-app-design-files (#118)

A line that starts with WITHDRAWN or CHANGED is history: build from the decision it names, not from its own text.

- D59 (Q10): O15. FigCraft Start passes one `--automation-write-root` for each design folder: `<project>/design` and each `<project>/apps/*/design` (`figcraft --help` shows the flag can repeat). FigCraft still writes only into design folders. When FigCraft already runs without a design folder that now exists, Start says to close FigCraft and start it again. Rejected: O16 (the whole project as the write root).
- D60 (Q11): O17. A screen belongs to the app whose `apps/<app>/` folder holds, or will hold, its files (the same rule as `agents/st-close.md` uses for lessons). A screen with no files under `apps/` uses `design/app.figcraft`. When the lane cannot tell (files in two apps, or a new screen with no app named), it asks the user one time. Rejected: O18 (the user names the app in each request).
- D61 (Q12): O19. No setting. Exactly one `*.figcraft` in `apps/<app>/design/`: use it. None: make `apps/<app>/design/<app>.figcraft`. More than one: ask the user which file. Rejected: O20 (a `.stratum/` setting that maps app folders to design files).
- D62 (small, orchestrator): every path that hangs off the design file follows it into the app's design folder: `.read/<screen>/` and the old `<screen>.figcraft` import of Draw. Two screen tasks are never `[P]` together only when they change the same design file; screens of different apps can be `[P]`. A project with only `design/app.figcraft` works as before.
