# 008 triage-obsolete-drop

What: Issue #161 L2. In `/stratum:st`, a verified `obsolete` issue drops out with no stop. When no issue is left, the orchestrator reports the verdicts and ends the turn with no lane and no state write. If the hook wrote a grant this turn, the orchestrator waits behind the Refused gate line instead and says that `yes` keeps the grant for the next task, so a carried grant is the user's explicit choice.
FRs: FR-028 (amended), FR-031 (test first)
Impact area: core runtime (orchestrator routing and the use of the run grant)

## Files
- skills/st/SKILL.md - replace line 18 with the two lines below and change no other line. The Refused gate line is referred to by name and its text is not written again.
  > `still valid` and `partly built` issues go on to lane selection. An `obsolete` issue drops out with no stop only when it is verified: no `unchecked` claim, each claim `confirmed` or `rejected` with a checked cite, no cite dropped or corrected in `/stratum:st-triage` step 6, a clean `/stratum:st-triage` step-5 check, and `Blocker: none`. For an `obsolete` issue, a real blocker, a failed check or an unverified verdict: tell the user and wait for their word before you pick the lane. If triage stops, tell the user and wait for their word before you pick the lane.
  > When every issue drops out and the task names no other work, show the verdicts and end the turn: no `Lane:` line, no lane, no state write. Never write `Phase: done`: the hook also sets this checkout's phase to done and would end another feature's Build. If the hook said `Stratum: grant written:` in the turn that ran triage, wait instead: say that no issue is left and that `yes` keeps the run grant (commit auto, auto gates) for your next task in this session until a new typed lane command, and end the reply with the Refused gate line (section 4). Any answer except `yes`, `yes, commit auto` or `yes commit auto` ends the unused grant. A yes answer keeps it under the usual end rules. Never close, label or comment on the issue.
- agents/st-triage.md:49 - the Blocker report line gets "With no blocker, write `Blocker: none`." (user OK, 2026-12-21). The line keeps "user must provide." for the tests/test_on_demand.sh:197 pin.
- README.md:49 - replace the second sentence with: "A verified obsolete issue drops out with no stop. If every issue drops out, it shows the verdicts and ends with no lane; when a run grant was just written, it asks first whether to keep the grant. For an obsolete issue, a real blocker, a failed check or an unverified verdict makes it wait for your word before it picks the lane. Stratum never closes, labels or comments on the issue."
- specs/010-workflow-overhaul/spec.md:370 (FR-028) - replace the clause after "only the issue numbers;" with the same rule: `still valid` and `partly built` issues go on to lane selection; a verified `obsolete` issue drops out with no stop; for an `obsolete` issue, a real blocker, a failed check or an unverified verdict waits for the user, and so does a triage stop. Nothing left, and no other work named, means the verdicts, no lane, no state write and no `Phase: done`; with a grant written in the turn that ran triage, it waits at the Refused gate line and `yes` keeps the grant for the next task. It never closes, labels or comments on the issue. Also change :213 (US6 scenario 1), which has the same old sentence, so the spec does not contradict itself.
- specs/010-workflow-overhaul/decisions.md - append `- D<next free number at build time> (#161 L2): ...` with the rule above. Rejected: write `Phase: done` when nothing is left (hooks/st-phase.py:263 ends another feature's Build); close the issue automatically (it reaches an outside audience); end the grant in the hook whatever the answer (user picked opt-in wording, 2026-12-21). Worker 009 also appends a decision; whoever merges second renumbers.
- tests/test_triage_rules.sh - new pins and one negative pin (see Tests).

## Tests (written first, must fail before the build)
All rows go in tests/test_triage_rules.sh. Command: `bash tests/test_triage_rules.sh && bash tests/test_pin_unique.sh && bash tests/test_harness_model.sh`
- TP5 drop rule - skills/st/SKILL.md has `go on to lane selection`, `drops out with no stop`, ``For an `obsolete` issue,`` and `If triage stops, tell`.
- TP10 verified - skills/st/SKILL.md has ``no `unchecked` claim``, `with a checked cite`, `no cite dropped or corrected`, `step-5 check` and `` and `Blocker: none` ``.
- TP6 nothing left - skills/st/SKILL.md has ``no `Lane:` line`` and ``Never write `Phase: done` ``.
- TP7 grant wait - skills/st/SKILL.md has `the Refused gate line` and `for your next task`.
- TP8 issue untouched - skills/st/SKILL.md has `Never close, label or comment`.
- TP9 README - README.md has `drops out with no stop` and `ends with no lane`.
- TP11 triage none - agents/st-triage.md has `With no blocker, write`.
- Negative pin - `check "gone triage wait" '! grep -qF -- "an issue is done or not valid" "$root/skills/st/SKILL.md" "$root/README.md"'`.
- Red on base: no new phrase is in skills, agents, README.md or tests today, and the old phrase is on skills/st/SKILL.md:18 and README.md:49. Each prose pin has 5 words or fewer and is on one line only in the new text.
- Builder: run the command after the test edit and before the text edits. Expect FAIL on TP5 to TP11 and on "gone triage wait".
- test_harness_model.sh does not read skill text. It needs no change.
- Manual traces for the orchestrator, not run by the build. Only these prove "no state write", "no `Phase: done`" and the grant end:
  1. `/stratum:st #<obsolete>` alone: the verdict shows, the turn ends with no `Lane:` line, and `.stratum/state.json` does not change.
  2. `/stratum:st #<obsolete> #<open>` with `Blocker: none` on the open issue: one issue drops out, and a `Lane:` line is given for the other.
  3. `/stratum:st #<obsolete> commit auto` while another feature is in Build, then answer "ok": `.stratum/st-grant.json` shows `"ended_by": "refused"`, and `state.json` keeps `phase` at the Build value.
  4. `/stratum:st #<obsolete>` with a file changed during triage (step-5 check not clean): the orchestrator waits for the user; no drop.
  5. Trace 3 again, answer "yes": the grant stays `on`, and `state.json` keeps the Build value. The hook's yes path is already pinned in tests/test_phase_hook.py:734.

## Risks
- The hook ends the grant on an answer that is not yes only when `live()` and `valid()` are true (hooks/st-phase.py:284). `live()` does not need a bound lane (:193), so trace 3 should pass. Only the live run proves it.
- After a `yes` with nothing left, the unbound grant binds to the next skill start (tests/test_phase_hook.py:705). This is the user's opt-in, said in the wait reply.
- A non-yes answer ends the grant only when the hook sees a typed reply (hooks/st-phase.py:284, tests/test_phase_hook.py:750); an unstamped answer leaves it as is.
- contracts/phrases.md:185 quoted the old line 18. Close removed that bullet and added rows TP5 to TP11. No test reads that file.
