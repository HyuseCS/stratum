# Access Requirements Checklist: Worker adopt, autonomous text and no-key push

**Purpose**: Test the access and safety requirements of the spec before the plan
**Created**: 2026-12-11
**Feature**: [spec.md](../spec.md)
**Focus**: who may register a worker, who may push with no question, who may write the guard file

## Requirement Completeness

- [ ] CHK001 Does the spec name every place a worker session could run `adopt`, and say each one is refused? [Completeness, FR-004]
- [ ] CHK002 Does the spec say which files `adopt` writes, and that it writes nothing else? [Completeness, FR-001]
- [ ] CHK003 Does the spec list every condition of the no-key push, with the default branch set spelled out? [Completeness, FR-008, D156]
- [ ] CHK004 Does the spec name each push case that keeps the rule of today? [Completeness, FR-009]

## Requirement Clarity

- [ ] CHK005 Is "a read" of the guard file defined well enough to tell it from a write in a Bash command? [Clarity, FR-011, D191]
- [ ] CHK006 Is "bare" defined for the allowed push forms (no prefix, wrapper or global option)? [Clarity, D189]

## Consistency

- [ ] CHK007 Do FR-012 (no agent approves a push) and the no-key push agree: the push passes the guard with no approve call at all? [Consistency]
- [ ] CHK008 Do D183 (adopt writes no push mode) and US1 agree that an adopted session's push still asks? [Consistency, Edge Case]

## Scenario Coverage

- [ ] CHK009 Is the turn-off case (autonomous build mode off) covered for the push? [Coverage, US3 scenario 2]
- [ ] CHK010 Is a changed remote URL covered? [Coverage, FR-010]
- [ ] CHK011 Is the case where the guard cannot load its helper or read a branch covered? [Edge Case]
- [ ] CHK012 Is an adopt on a saved machine covered, with its autonomous entry? [Coverage, FR-003]

## Dependencies and Assumptions

- [ ] CHK013 Is the limit of the text lock (run-time paths, globs) written as an assumption? [Assumption]
- [ ] CHK014 Is the live check that the fakes cannot give (W4, a live adopt) named as open? [Assumption]
