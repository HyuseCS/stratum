# Background runs

The session-start rule sends you here when the user asks to run a skill in the background.
`<plugin root>` is the path of this file without `/skills/st/background.md`.

For `st-impeccable` (an audit), `st-review`, `st-ponytail-audit` or `st-ponytail-debt`:

1. Note `git rev-parse HEAD` and `git status --porcelain --untracked-files=all`.
2. Start the agent of the same name (`stratum:<name>`). Pass it the plugin root, the project root
   and, for `st-impeccable`, the target.
   For `st-review`, pass the feature dir and the range, found as `/stratum:st-review` steps 1 and 2
   say (stop where they stop), and check each finding against the source before you show it.
   Step 3 of that skill holds too: each review is a new agent, never a resumed one, and its request holds no earlier findings or verdicts.
3. When its report arrives, run both again: any difference is a finding to check, since the main
   session may also have changed files.

Any other skill asked for in the background, except `st-handoff`: say in one line that it runs
only in the main session.
