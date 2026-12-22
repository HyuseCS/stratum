# Security Requirements Checklist: Approve-hook test allow list

**Purpose**: Unit tests for the security requirements of spec.md (reviewer-owned)
**Created**: 2026-12-22
**Feature**: [spec.md](../spec.md)

## Completeness

- [ ] CHK001 Does the spec name every path by which a non-test Bash command can be approved for an autonomous worker (hook request, commit request, pane dialog)? [Completeness, Spec §Context, FR-005, FR-009, FR-010]
- [ ] CHK002 Is every writer of the stored test named (start local, start remote, adopt, followup), and is the worker excluded as a writer? [Completeness, FR-001, FR-002, Key Entities]
- [ ] CHK003 Is the behavior defined when the stored test is missing, empty or has two lines? [Edge Case, FR-007]
- [ ] CHK004 Is the behavior defined when an approve request times out and the dialog shows? [Edge Case, Spec §Edge Cases, FR-010]

## Clarity

- [ ] CHK005 Is "equals the stored test" defined as an exact string match, and is the lock form defined by its exact shell words? [Clarity, FR-005]
- [ ] CHK006 Is the guard on the stored test (FR-006) stated with its proof (pins that go red when lock 2 is removed) and its known limit (a text check, not a wall: shell tricks get past it, for example run-time paths, escape codes, brace splits, interpreters, a glob after a `cd`, a `~` path through a symlink, and a rename or copy of the whole `.stratum` folder, D19, D20)? [Clarity, FR-006, D13, D19, D20]
- [ ] CHK007 Is it clear that the hook never answers "deny" and only stays silent? [Clarity, FR-008]

## Consistency

- [ ] CHK008 Do README, the worker skill, the monitor agent and its contract, and 010 FR-019 all say "only the round's test command" after the change? [Consistency, FR-012]
- [ ] CHK009 Is the never list still applied before the test match, so a test command can never approve a never-list action? [Consistency, FR-005, US1 scenario 9]

## Coverage

- [ ] CHK010 Are remote (`--machine`) workers covered for the store and the dialog refusal? [Coverage, Spec §Edge Cases]
- [ ] CHK011 Does each new rule have a pin that is red on main before the change? [Measurability, SC-001]
- [ ] CHK012 Is the limit stated that the list bounds the command line, not the code a test runs? [Assumption, D8]
- [ ] CHK013 Does FR-013 rule out removing any existing guard (data loss, push, history rewrite, `.env`, outside audience)? [Coverage, FR-013]
