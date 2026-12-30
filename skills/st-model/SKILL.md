---
name: st-model
description: "Set the model or effort a Stratum agent uses in this project, saved in .stratum/models.json. Use for \"make st-close use opus\", \"put st-test on high effort\", \"put st-close back on its default\". Also shows or sets the Codex advisor's mode, model and effort in .stratum/advisor.json: \"advisor model gpt-5 effort high\", \"put the advisor on low effort\". Also shows or sets how many reviews one PR may get before st-pr asks, in .stratum/review-limit: \"set the review limit to 3\". Also shows or sets when Stratum stops asking why you went against a recommendation, for you in all repos: \"stop asking me why\"."
---

# /stratum:st-model <agent> <value>...

Plugin root is two levels up from this skill's base directory.

Agents: `st-build`, `st-close`, `st-design`, `st-fast`, `st-git`, `st-impeccable`, `st-inspect`, `st-monitor`,
`st-plan`, `st-ponytail-audit`, `st-ponytail-debt`, `st-quick`, `st-research`, `st-review`, `st-test`, `st-triage`, `st-worker`.

| Value | Effect on the agent's entry |
|-------|-----------------------------|
| `sonnet`, `opus`, `haiku`, `fable` | set `model` |
| `low`, `medium`, `high`, `xhigh`, `max` | set `effort` |
| `model default` | remove `model` |
| `effort default` | remove `effort` |
| `default` | remove the whole entry |

Take the agent and values from the arguments or the user's words. "Its default" with no key
named means `default`.

`advisor` is not an agent. When the first word is `advisor`, or the user asks to see or set the Codex advisor's mode, model or effort, follow only the section Target `advisor` below, not steps 1 to 6. `reviews` is no agent either: for that first word, or when the user asks to see or set the review limit, follow only Target `reviews`. `why` is no agent either: for that first word, or when the user asks to see, stop or start the "why" question, follow only Target `why`.

1. Unknown agent, unknown value, no value, or conflicting values (two models, two efforts, or
   `default` with another value): change nothing, show the agents, models, efforts and `default`
   forms above, and stop.
2. `<project>/.stratum/models.json` exists but is not valid JSON or not an object: change nothing,
   show the error, and stop. Never overwrite it.
3. File missing: start from templates/models.json. Copy `<plugin root>/templates/models.json`,
   then apply the change in step 4. If `<project>/.gitignore` lacks the line
   `.stratum/models.json`, add it (repos set up before 0.1.26 do not have it).
4. If the agent's entry exists and is not an object: change nothing, say why, and stop. Else apply
   the values to the entry. Remove the entry if it is left as `{}`. Keep every other entry and key.
5. Write the file.
6. From the project root, run `echo '{"tool_input":{"subagent_type":"stratum:st-inspect"}}' | python3 <plugin root>/hooks/st-models.py`.
   If it prints a deny, show its reason instead of "Applies on the next start." and the worker sentence below.
   If it prints a `systemMessage` warning, show it too: an agent whose own entry it names will not start until that entry is fixed.
   If step 3 copied the template, say so and list its entries. Then reply in one line:
   `<agent>: model <model or "default (<frontmatter model>)">, effort <effort or "default">.
   Applies on the next start. A worker that already started keeps its copy.` The frontmatter model is the `model:` line in
   `<plugin root>/agents/<agent>.md`; for `st-worker` it is `default (the user's claude default)`.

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

## Target `reviews`

The limit is how many reviews one PR may get before `st-pr` asks. Run from the root of this checkout:

- `reviews` shows it: `bash <plugin root>/scripts/st-pr-loop.sh limit`
- `reviews <n>` sets it: `bash <plugin root>/scripts/st-pr-loop.sh limit <n>`, with `<n>` as the user wrote it, in single quotes.

Show the output word for word and stop. Make no commit.

## Target `why`

When the user goes against a recommendation, the session asks one time why. This target shows or sets when that asking stops, for this user in all repos.

- `why` shows it: `python3 '<plugin root>/scripts/st-decisions.py' setting`
- `why on`, `why off`, `why default`, `why days <n>`, `why reasons <n>` and `why skips <n>` set it: the same command with the words after `why` behind it, such as `setting days '5'`, with `<n>` as the user wrote it, in single quotes.

Show the output word for word and stop. Make no commit.
