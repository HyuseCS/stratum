# Vendoring and Screen Rules Checklist: UI skills swap

**Purpose**: Check that the requirements for the skill swap are complete, clear and consistent before Plan
**Created**: 2026-11-30
**Feature**: [spec.md](../spec.md)

## Requirement Completeness

- [ ] CHK001 Are all files of each of the five upstream skills (for example `break-ui/CATALOG.md`, `animate-expo/RECIPES.md`) named as part of the vendored copy? [Completeness, Spec §FR-001]
- [ ] CHK002 Are the Stratum changes to the forks (frontmatter `name`, any text change) defined so the notices row can list them? [Completeness, Spec §FR-009]
- [ ] CHK003 Is the `st-sync` change defined well enough to know what a port of the new source must do? [Completeness, Spec §FR-010]
- [ ] CHK004 Are the global-install clash names for `st-status` listed for all five upstream skills? [Completeness, Spec §FR-011]

## Requirement Clarity

- [ ] CHK005 Is "picks a UI library" defined well enough that `st-build` knows when to read `pick-ui-library`? [Clarity, Spec §FR-004]
- [ ] CHK006 Is "names `expo`" defined: a dependency key, any field, or any text in `package.json`? [Clarity, Spec §FR-005]
- [ ] CHK007 Is "web screen task" for the accessibility checks set apart from a React Native screen task? [Clarity, Spec §FR-006]

## Requirement Consistency

- [ ] CHK008 Does FR-002 (Flutter loads `st-ui-ux`) agree with the edge case for a task with both `.dart` and web files? [Consistency, Spec §FR-002, Edge Cases]
- [ ] CHK009 Does the new FR-024 and FR-025 text in `specs/010-workflow-overhaul/spec.md` agree with FR-002 and FR-003? [Consistency, Spec §FR-011]
- [ ] CHK010 Does the `DESIGN.md` D11 text agree with D63 (no migration note, `st-ui-ux` kept for Flutter)? [Consistency, Spec §FR-008]

## Acceptance Criteria Quality

- [ ] CHK011 Does each test pin (DL13, DL17, `VENDORED`, `test_test_scope.sh`) have a negative control named in the acceptance scenarios? [Measurability, Spec §SC-003]
- [ ] CHK012 Can SC-004 (the next `st-sync` run lists upstream changes) be checked before the next monthly run? [Measurability, Spec §SC-004]

## Dependencies & Assumptions

- [ ] CHK013 Is the pinned commit `cdc447a` given in full and checked to hold the five skills and the MIT license? [Assumption, Spec §FR-009]
- [ ] CHK014 Is the assumption that the new skills have no scripts checked against the upstream file list? [Assumption]
