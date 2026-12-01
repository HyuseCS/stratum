# Contract: `scripts/st-advisor-config.sh`

```
bash <plugin root>/scripts/st-advisor-config.sh [<word>...]
```

The words are the words after `advisor`, already in key word form (the skill does that). Run from the root of the checkout. Output goes to stdout. The script writes only the advisor file, never commits, and never touches a file outside the project (FR-011, FR-013).

## File

- `main` = `dirname "$(git rev-parse --path-format=absolute --git-common-dir)"`, or `.` when that command fails (as `scripts/st-advisor.sh:130`).
- The file is `.stratum/advisor.json` when `[ -e .stratum/advisor.json ]`, else `<main>/.stratum/advisor.json` (as `scripts/st-advisor.sh:136-137`). The script reads and writes this one path.
- With no file in either place, a write goes to `<main>/.stratum/advisor.json`.
- `<path>` in the lines below is the absolute form of that path.

## Order

1. Read the words (Words). A form fault: R-form, exit 1. A word with no key word: A-key, exit 3.
2. Check every given value (Values). One R-value line for each bad value, exit 1.
3. The file exists and fails the rules (data-model.md): R-file, exit 1.
4. No words: O-show (or O-none), exit 0.
5. Apply the change (data-model.md "Change").
6. No file: a change that sets no key: O-none and `Nothing changed.`, exit 0. A result with no `mode`: A-mode, exit 3.
7. The result equals the current object: O-show and `Nothing changed.`, exit 0. No write.
8. Check the result with the rules (R-guard, exit 1, if one fails). Write `json.dumps(result) + "\n"` to a temp file in the same folder, then `os.replace` it on `<path>`. An `OSError`: R-write, exit 1. Then O-changed, exit 0.
   When the `.stratum/` folder is missing, the script makes it first, inside the same error path: an `OSError` there also gives R-write.

Exit 1 and exit 3 never change the file: the bytes are the same, and no file is made.

## Words

Read left to right. At each key position:

| Word | Result |
|------|--------|
| `mode`, `model`, `effort` | the next word is its value. No next word: R-form `"<key>" has no value` |
| `default`, the only word | remove `model` and `effort` |
| `default`, with other words | R-form `"default" goes alone` |
| any other word | A-key (a bare value and a mistyped key word get the same answer) |

A key given twice (also `model default model x`): R-form `"<key>" given twice`. `mode default`: R-form `mode is never removed`.

## Values

Python `re.fullmatch`, the rules of `scripts/st-advisor.sh:147-149`. `default` after `model` or `effort` is the remove word, not a value.

| Key | Good | R-value line |
|-----|------|--------------|
| `mode` | `auto`, `codex`, `both`, `off` | `refused: mode <v> is not auto, codex, both or off. Nothing changed.` |
| `model` | `[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}` | `refused: model <v> does not match [A-Za-z0-9][A-Za-z0-9._:/-]{0,63}. Nothing changed.` |
| `effort` | `[a-z]{1,16}` | `refused: effort <v> does not match [a-z]{1,16}. Nothing changed.` |

`<v>` is `json.dumps(value)`, so a value with a quote, a newline or a control character stays on one line.

## Lines

| Code | Exit | Lines |
|------|------|-------|
| O-show | 0 | `advisor: mode <mode>, Codex model <model>, Codex effort <effort>. File: <path>.` `<mode>` is the value, or `auto (no mode key)`. `<model>` and `<effort>` are the value, or `default (Codex's own)`. |
| O-none | 0 | `advisor: mode not set, so the advisor is off. No .stratum/advisor.json in this checkout or the main checkout.` |
| O-changed | 0 | O-show of the new object, then `An open Codex tab keeps its old values until you close it.`, then the commit line: `Commit .stratum/advisor.json to share it.` when the written file is `.stratum/advisor.json` of this checkout (`<path>` is `os.path.abspath(".stratum/advisor.json")`, which also holds in the main checkout itself), else `Commit <path> in the main checkout to share it.` |
| R-value | 1 | see Values |
| R-form | 1 | `refused: <reason>. Nothing changed.`, then the forms line below |
| R-file | 1 | `refused: <path> fails the advisor rules: <why>. Nothing changed. Fix or delete the file by hand.` `<why>`: `not valid JSON`, `not a JSON object`, `unknown key <k>`, `<k> is not a string`, or the R-value text without `refused: ` and `. Nothing changed.` (`<k>` is `json.dumps(key)`) |
| R-write | 1 | `refused: cannot write <path>: <error>. Nothing changed.` |
| R-guard | 1 | `refused: the new values fail the advisor rules. Nothing changed.` Step 8. Steps 2 and 3 already refuse every value that this check can see, so the current words never print it. |
| A-key | 3 | `ask: which key is <w> for: model, effort or mode? Nothing changed.` (`<w>` is `json.dumps(word)`), then the forms line below |
| A-mode | 3 | `ask: no advisor.json yet. Ask the advisor mode question of /stratum:st-init step 11, then run again with mode <answer> first. Nothing changed.` |

The forms line, word for word:

```
forms: advisor | advisor default | advisor [mode auto|codex|both|off] [model <name>|model default] [effort <level>|effort default]
```

With no words and a file that fails the rules, the script gives R-file (step 3 comes before step 4).
