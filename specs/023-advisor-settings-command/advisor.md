## plan | 2026-11-30T13:38:44Z | sha256 3d86535f9fcb5b085022cd98359d2957681eda8567d2314513d0390ed39532be | REVISE
summary: The plan can simplify how the command asks for missing information, how its parity tests demonstrate a mismatch, and when the full quickstart runs.
- [MEDIUM] specs/023-advisor-settings-command/contracts/skill-and-docs.md:29: Let the script decide when a question is needed. The skill can translate explicit wording into arguments, pass ambiguous values through, and ask the question returned on exit 3. Evidence: K3 step 1 asks the skill to detect a bare value before calling the script. Step 4 already handles the same value when the script returns `ask: which key`. Using that reply gives both command syntax and plain-language requests one clarification path.
- [MEDIUM] specs/023-advisor-settings-command/tasks.md:36: Test the parity comparison with a known disagreement between reader and writer outcomes, and keep the real scripts for the value table. Evidence: T001 requires the test to copy the writer and rewrite its effort regex so that `hi1` produces a mismatch. The real-script rows already exercise both programs. Passing one deliberately mismatched pair through the same comparison demonstrates that it flags disagreement without tying the test to the spelling of the writer’s regex.
- [LOW] specs/023-advisor-settings-command/tasks.md:49: Use the script, parity and skill test groups for the Phase 2 checkpoint. Run the full quickstart once in T007. Evidence: The Phase 2 checkpoint calls for quickstart sections 2 and 3 while the `init` and `readme` groups are still red. T007 repeats both sections after the documentation and harness tasks, when the full run can serve as the release check.

## plan | 2026-11-30T13:58:02Z | sha256 b395d1765ed5b68605a7a2b3690fdb9c1ca9d1cd565c3c19c3fc9ced60dc035a | WAIVED
reason: Inspect fixes only: test rows, wording, commit line path, quickstart steps; no story, task or design choice changed

## decisions | 2026-11-30T14:34:22Z | /advisor
summary: /advisor: accept S1-S3, S6-S11; keep ok() (S4, plan D-1); fix S12 next() default; fix S5 makedirs inside the try, with a red test row first and a contract line

## diff | 2026-11-30T14:39:11Z | /advisor
summary: /advisor: no blocking finding on 98a28a9..HEAD; makedirs inside try after the mode-ask exit; accept empty .stratum leftover on a failed write and the unreachable next() default
