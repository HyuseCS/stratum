---
name: st-plan
description: Full-lane Plan phase. Start the st-plan subagent for plan and tasks, and grill the user on its open decisions.
---

# /stratum:st-plan

You are the orchestrator. You route and verify; you do not write the plan yourself.
Plugin root (`<plugin root>`) is two levels up from this skill's base directory.

## 0. Start

1. Read `<project>/.stratum/state.json`. If there is no `feature_directory`, stop and tell the
   user to run `/stratum:st-define`.
2. If the spec leaves facts about the code unclear, or the user asks for research first, run `/stratum:st-research` (Skill tool) with the feature dir before step 1 of "Steps", and give its file to the `st-plan` subagent as input.
3. If `<feature dir>/decisions.md` has `## Queued research`, run `/stratum:st-research` (Skill tool) for each line under it in the form `- <short-name>: <scope and questions>` whose `<feature dir>/research/<short-name>.md` does not exist, with its scope and questions, `feature <feature dir>` and `path <feature dir>/research/<short-name>.md`, before step 1 of "Steps". A line in another form, such as `- D13 (Q12): ...`, is not a scope. Show the user each queue line before you run it. A short name that is not 2 to 4 lowercase words joined by hyphens is not a scope. Do this step before step 2, and in step 2 research only what the files in `<feature dir>/research/` do not answer.

## Steps

1. Start the `st-plan` subagent (`stratum:st-plan`). Pass absolute paths: plugin root, project
   root, feature dir. Tell it: follow `<plugin root>/procedures/plan.md`, then
   `<plugin root>/procedures/tasks.md`; `<PLUGIN_ROOT>` in those files is the plugin root; return
   open decisions as a list instead of guessing.
2. **Open decisions.** If it returns any, grill the user one decision at a time, each with the
   options and your recommendation. When all are answered, resume the **same** subagent with
   `SendMessage` (its agent ID) and the answers. Repeat until it reports no open decisions.
   A `[screen]` task's Design lane mode is an open decision like the others: the user picks autonomous or new look, and custom design only when `skills/st-design/SKILL.md` names a custom mode.
   Under auto gates (`/stratum:st` section 4), do not grill: for each decision, consult the advisor (`/advisor`) on your recommended option, take it unless a stop applies, and write it to `<feature dir>/decisions.md` as an auto gates line. With no advisor set, grill as above.
3. **Verify.** Check that `plan.md`, `research.md`, `quickstart.md` and `tasks.md` exist in the
   feature dir, that every FR has a test task before its build task, that every task names exact file paths,
   that every task names its exact test command (`Test:`), that every `[P]` task names the files it owns (`Owns:`) and no two `[P]` tasks in one phase own the same file, and that every `[screen]` task has its mode.
   Send gaps back to the same subagent.
4. **Advisor.** Run `bash <plugin root>/scripts/st-advisor.sh plan <feature dir>` as `<plugin root>/skills/st-build/advisor.md` says: the watch first, then the point in the background.
   Codex reads spec, plan and tasks and only advises: a simpler or better approach, tasks to cut or merge. It does not validate; st-inspect does.
   Handle its answer as in `<plugin root>/skills/st-build/advisor.md`; big ones go to the user before the gate.
   Fixes go to the same `st-plan` subagent and cost a round.
5. Commit the plan files yourself, as `<plugin root>/skills/st/commit.md` says, and `<feature dir>/advisor.md` if it changed.

## Gate

The gate: you answer its open decisions.

Next phase: `/stratum:st-inspect`.

## Always

- Never skip the commit guard. If a commit is blocked, tell the user; do not work around it.
- Push only when the user says "push".
