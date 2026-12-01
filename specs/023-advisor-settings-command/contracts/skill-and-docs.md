# Contract: skill and doc text

`tests/test_advisor_config.sh` greps each quoted line below (the `K` and `D` rows). Keep each quoted line on one line in its file.

## K. `skills/st-model/SKILL.md`

K1. The `description:` line stays one line and keeps `.stratum/models.json` and its three examples. It adds: `Also shows or sets the Codex advisor's mode, model and effort in .stratum/advisor.json: "advisor model gpt-5 effort high", "put the advisor on low effort".`

K2. A route line on its own, after the paragraph `Take the agent and values from the arguments or the user's words. ...` and before the line that starts with `1. Unknown agent`:

```
`advisor` is not an agent. When the first word is `advisor`, or the user asks to see or set the Codex advisor's mode, model or effort, follow only the section Target `advisor` below, not steps 1 to 6.
```

K3. A section at the end of the file, after step 6, so steps 1 to 6 stay under no new heading:

```
## Target `advisor`

| Words after `advisor` | Effect on `.stratum/advisor.json` |
|-----------------------|-----------------------------------|
| none | show the mode, the Codex model and the Codex effort in use |
| `mode auto`, `mode codex`, `mode both`, `mode off` | set `mode` |
| `model <name>` | set `model` |
| `effort <level>` | set `effort` |
| `model default`, `effort default` | remove that key |
| `default` | remove `model` and `effort`, keep `mode` |

1. Turn only explicit wording into key words ("set the effort to low" is `effort low`). Pass a value with no clear key word through as it is, with no key word: the script asks. Never guess the key from the value. Ask no question of your own.
   Pass each value as the user wrote it: never change its case or spelling. Give each word as its own single-quoted argument.
2. From the root of this checkout, run `bash <plugin root>/scripts/st-advisor-config.sh <words>`.
3. Exit 0 or 1: show its output word for word and stop.
4. Exit 3, line `ask: which key`: show the forms line, ask the user that question, then run step 2 again with the key word. The user names no key: change nothing and stop.
   Exit 3, line `ask: no advisor.json yet`: ask the advisor mode question of `skills/st-init/SKILL.md` step 11, with its four mode options (`auto`, `codex`, `both`, `off`) and their words word for word, then run step 2 again with `mode <answer>` first. No answer: write nothing.
5. Never commit. This target does not change the Claude Code `/advisor` model.
```

Rows check that the K2 line comes before the line `1. Unknown agent` and the K3 heading comes after the line that starts `6. `, and grep these exact parts: `` `advisor` is not an agent. ``, `follow only the section Target \`advisor\` below, not steps 1 to 6.`, `run \`bash <plugin root>/scripts/st-advisor-config.sh <words>\``, `Pass a value with no clear key word through as it is, with no key word: the script asks. Never guess the key from the value. Ask no question of your own.`, `Pass each value as the user wrote it: never change its case or spelling. Give each word as its own single-quoted argument.`, `Exit 0 or 1: show its output word for word and stop.`, `ask the advisor mode question of \`skills/st-init/SKILL.md\` step 11, with its four mode options (\`auto\`, \`codex\`, \`both\`, \`off\`) and their words word for word, then run step 2 again with \`mode <answer>\` first. No answer: write nothing.`, `Never commit. This target does not change the Claude Code \`/advisor\` model.`, and the `default` table row.

K4. Steps 1 to 6 for agents do not change (FR-016). `tests/test_model_files.sh` and `tests/test_model_hook.py` hold them.

## D. Docs

D1. `skills/st-init/SKILL.md` step 11: the sentence `Say how to change it later: edit the file.` becomes `Say how to change it later: run \`/stratum:st-model advisor\`, for example \`/stratum:st-model advisor model <name> effort <level>\`.` Step 11 (from `11. ` to `12. `) no longer holds `edit the file`. The other step 11 sentences stay word for word (`tests/test_on_demand.sh` rows `#18 FR-015 init` and `#18 FR-014 init`, `tests/test_lane_steps.sh` row 20).

D2. `README.md` command table, the `st-model` row becomes:

```
| `st-model <agent> <value>...`, `st-model advisor [<key> <value>]...` | Set an agent's model or effort for this project. Plain words work too: "make st-close use opus". With `advisor`: show or set the Codex advisor's mode, model and effort in `.stratum/advisor.json`. |
```

D3. `README.md` Advisor bullet: after the line that starts `Optional \`model\` and \`effort\` keys in the same file`, add the line `Run \`/stratum:st-model advisor\` to see the mode, the model and the effort, and \`/stratum:st-model advisor mode <mode>\`, \`model <name>\`, \`effort <level>\` or \`default\` to set them. It checks each value with the rules of \`scripts/st-advisor.sh\` and never writes a file that a point would block. It does not commit: commit \`.stratum/advisor.json\` to share it.` (two spaces of indent, as the bullet's other lines).

D4. `README.md` Tests block: the line `bash tests/test_advisor_config.sh`, after `bash tests/test_advisor.sh`.

D5. `DESIGN.md` does not change: FR-014 names only `skills/st-init/SKILL.md` and `README.md`.

D6. `skills/st-status/SKILL.md` does not change (FR-015). The row checks it holds no `advisor` word.
