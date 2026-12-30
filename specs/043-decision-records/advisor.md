## plan | 2026-12-30T21:34:04Z | sha256 d2178a2df10d3d4163de1acbed0634d1bd3b3dafc7da88302ea5b6949de3c725 | REVISE
summary: Two small changes would reduce work during normal recording and shorten the live checks without changing the agreed behavior.
- [LOW] specs/043-decision-records/contracts/decisions-script.md:25-48: Defer reading and counting record history until an answer is eligible for the why question. Evidence: The add contract reads every record before checking six conditions that can independently rule out asking. Check those conditions first, including reading the setting for the FR-009 fault message. Only load history when a limit could affect the result. This saves a full scan for agreed answers, supplied reasons and other ineligible answers.
- [LOW] specs/043-decision-records/contracts/live-check.md:41-48: Run only the relevant live cases against control copy B. Evidence: The control repeats the entire live suite on both copies, although copy B has expected failures only for L7, L9, L11, L13, L14 and L15. Select those cases and retain L10 as the prerequisite for L14 and L15. This cuts account usage and execution time while retaining every expected failure.
session: 01a2c8df-6162-77e2-8739-8ebac7249233

## plan | 2026-12-30T22:09:06Z | sha256 7e09572961dfd9bc60a109ca526f8f97e55ce794176010b17351e5004c38e21e | WAIVED
reason: Only fixes of Inspect and review findings: wording, error cases, more test rows, one more relation line. Same tasks, same files, same design.
