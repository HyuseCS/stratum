---
name: st-inspect
description: Full-lane Inspect phase. Run st-inspect (cross-artifact analysis and validate checks in one pass), bring decisions to the user, and stop at the gate "user OKs the build".
---

# /stratum:st-inspect

You are the orchestrator. You route and verify.
Plugin root (`<plugin root>`) is two levels up from this skill's base directory.

## 0. Start

1. Read `<project>/.stratum/state.json`. If there is no `feature_directory`, stop and tell the
   user to run `/stratum:st-define`.
2. From the project root, run `bash <plugin root>/scripts/check-prerequisites.sh --require-spec --require-plan --require-tasks`.
   On a non-zero exit, show its `ERROR:` line and stop: do not start the agent.

## Steps

1. Note `git status --porcelain` and `git diff -- <feature>/plan.md`.
   Start the `st-inspect` subagent (`stratum:st-inspect`) with absolute paths: plugin root, project root, feature dir.
   After it returns, run `git status --porcelain` again: only `plan.md` may change.
   Run `git diff -- <feature>/plan.md` again and compare it with the noted diff: it touches only its `## Validate` section.
   Any other change is a finding.
2. **Findings.** Check each finding against the source and drop the false ones (see `/stratum:st`).
   Big decisions go to the user, one at a time, each with your recommendation.
   Small ones you fix and list at the gate.
   Fixes to spec, plan or tasks go to the `st-plan` subagent (resume it with `SendMessage` if it is still alive); then commit them yourself, as `<plugin root>/skills/st/commit.md` says.
3. If any CRITICAL finding was fixed, run `st-inspect` once more. It replaces its older `## Validate` section.
4. If a fix removed or renamed a task in step 2, grep each old ID from the fix's diff of `tasks.md` in the `## Validate` section of `plan.md`; on any hit run `st-inspect` once more.

## Gate: user OKs the build

Run `bash <plugin root>/scripts/st-advisor.sh check plan <feature dir>` and show its line; `advisor approval is stale` counts as no approval: run the plan point (`st-plan` step 4) once more, as a round, before the gate.
If the plan changed at Inspect only by fixes of findings, with no approach change, run `bash <plugin root>/scripts/st-advisor.sh waive plan <feature dir> "<reason>"` in place of the plan point.
Skip the waive, and `check plan`, when the plan point printed `advisors: none` or a `no advisor` line.
Commit `<feature dir>/advisor.md` the same way if it changed.
Show in short form: coverage, remaining findings by severity, small fixes made,
findings dropped, and the verdict.
At "OK to build?", show the `WAIVED` line and its reason.
With no advisor at the plan point, say so in place of the `WAIVED` line.
Ask: "OK to build?" Offer two answers: "yes", or "yes, commit auto" (no second answer when the hook says `Stratum: commit mode is auto.`). Start `/stratum:st-build` only on either answer.
Under auto gates (`/stratum:st` section 4), the `check plan` line is the review: only an approval passes the gate, unless a stop applies. A `WAIVED` line does not pass it: skip the waive and run the plan review for real first. An Inspect verdict BLOCKED and a stale approval stop it. Write the auto gates line.

## Always

- Never skip the commit guard. If a commit is blocked, tell the user; do not work around it.
- Push only when the user says "push".
