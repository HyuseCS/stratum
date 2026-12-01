# Decisions: 023-advisor-settings-command (#121)

A line that starts with WITHDRAWN or CHANGED is history: build from the decision it names, not from its own text.

- D50 (Q3): O1. Add a target to `/stratum:st-model` that sets the Codex model, effort and mode in `.stratum/advisor.json`, and shows them with no value. It does not change the Claude Code `/advisor` model. Rejected: O2 (a new skill only for the advisor).
- D51 (Q4): O3. The target is named `advisor`, the same as the file and the issue. The reply names the Codex model and the Codex effort. Rejected: O4 (`codex`).
- D52 (Q5): O5. Each value comes after its key word: `model <value>`, `effort <value>`, `mode <value>`, and `<key> default` removes that key. A value with no key word does not fail: the command asks the user which key it is for. Rejected: O6 (guess the key from the value with a list of Codex efforts).
- D53 (Q6): O7. The command writes `.stratum/advisor.json` in the checkout where it runs, else the main checkout's file: the same rule the script reads by (`scripts/st-advisor.sh:136-137`). Rejected: O8 (always the main checkout's file).
- D54 (Q7): O9. The command does not commit. Its reply says `Commit .stratum/advisor.json to share it.` Rejected: O10 (commit through `st-git` on each change).
- CHANGED D54: the reply says `Commit .stratum/advisor.json to share it.` when the written file is in this checkout, or `Commit <path> in the main checkout to share it.` when it wrote the main checkout's file from a worktree with no file of its own (user OK 2026-12-01, PR #123 review).
- D55 (Q8): O11. When no `advisor.json` exists and the user gave no `mode`, the command first asks the advisor mode question of `st-init` step 11, then writes the mode with the given values. Nothing goes to OpenAI unless the user chose it. Rejected: O12 (write only the given keys, so the mode becomes `auto`).
- D56 (small, orchestrator): `advisor default` with no key removes `model` and `effort` and keeps `mode`, as the issue says. It never removes the mode, so it cannot turn on `auto` by itself.
- D57 (Q9): O13. `/stratum:st-status` does not change. The command with no value shows the settings. Rejected: O14 (an advisor line in `st-status`).
- D58 (small, orchestrator): an existing `advisor.json` that fails the rules of `scripts/st-advisor.sh` is never overwritten: the command changes nothing, shows why, and stops, as `st-model` step 2 does for `models.json`.

