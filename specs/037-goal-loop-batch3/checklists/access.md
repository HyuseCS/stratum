# Access Requirements Checklist: Goal loop batch 3

**Purpose**: Unit tests for the access and approval requirements of the commit grant and "auto gates"
**Created**: 2026-12-16
**Feature**: [spec.md](../spec.md)

`[x]` means a reviewer judged the requirement well written. It does not mean the work is built. `st-build` reads this file and does not change its markers.

## Grant source

- [ ] CHK001 - Is "typed by a person" defined by a host fact the model cannot produce, not by message text? [Clarity, Spec §FR-001, Assumptions]
- [ ] CHK002 - Is every non-typed source listed (subagent report, other session, wakeup, Skill args, worker pane prompt)? [Coverage, Spec §US3, §FR-014]
- [ ] CHK003 - Is the exact position of each phrase defined, so a quote or a pasted issue grants nothing? [Clarity, Spec §FR-002]
- [ ] CHK004 - Is it defined what happens when the host fact cannot be read (no grant)? [Edge Case, Spec §Edge Cases]

## Grant scope and end

- [ ] CHK005 - Are session, feature and branch limits each stated with the case that ends the grant? [Completeness, Spec §FR-004]
- [ ] CHK006 - Is the guard required to check expiry on read, given no actor can delete the record? [Consistency, Spec §FR-004, D32]
- [ ] CHK007 - Is the relation to plugin-wide `auto` stated (no change, no offer)? [Consistency, Spec §FR-006, D11, D26]
- [ ] CHK008 - Is every still-ask case of the S-P8 acceptance row in the spec? [Coverage, Spec §US1 scenario 3]

## Gate stops

- [ ] CHK009 - Is the floor list fixed and separate from the user-set list? [Clarity, Spec §FR-009, §FR-010]
- [ ] CHK010 - Is the default of each user-set stop stated, and the behavior with a missing or broken settings file? [Completeness, Spec §FR-010, §Edge Cases]
- [ ] CHK011 - Is the record of each auto choice and its undo path defined? [Completeness, Spec §FR-011]
- [ ] CHK012 - Is the live trace that proves a prompt-only rule named as a success criterion? [Measurability, Spec §SC-004]

## Write locks

- [ ] CHK013 - Does the lock cover the main session, not only subagents and workers? [Coverage, Spec §FR-013]
- [ ] CHK014 - Is the Bash string-match limit written as an accepted limit? [Assumption, Spec §Assumptions]
