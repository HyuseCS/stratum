# Debug try

For the `st-build` agent, when the orchestrator starts it for a third try on a test that stayed red.
You get the task, the failing test command, both failure outputs and the advisor's answer.
Work from the error text, not from the verdict of the earlier tries.

1. Reproduce. Run the failing command. Quote the error text.
2. Gather evidence: stack trace, logs, recent diff (`git diff`, `git log`), config, versions.
3. Form 2 or 3 competing causes. Test each one. Rule out with evidence, not with "probably".
4. Fix the root cause, not the symptom. Before you edit a shared function, find every caller.
   One fix where all callers pass is better than a patch in one caller.
5. Run the failing test until green, by the test rules of your step 4.

Stop and report, with no fix, when the cause is in the plan or the test, not the code: say which,
and what must change. Stop after 3 tries with no progress (a lock timeout is not a try) and report what you ruled out.
Never add a sleep or a longer timeout without measuring the real time first.

In the report, give the root cause in 1 or 2 sentences with the evidence (`file:line`, quoted
error), and the causes you ruled out, one line each.
