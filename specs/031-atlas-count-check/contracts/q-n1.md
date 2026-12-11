# Contract: Q-N1 resolved

The `r` text (data.mjs, a single-quoted JS string, no apostrophe in it). The same text, alone on one line, is in [r-text.txt](r-text.txt) for `grep -Ff`:

```text
2026-12-11: the <code>.ps1</code> copy is gone. ponytail-activate.js copies only <code>ponytail-statusline.sh</code> (<code>hooks/ponytail/ponytail-activate.js:104</code>, <code>:123</code>).
```

## data.mjs:189

Only the end of the Q-N1 item changes. The `q` text stays.

- Before: `... Add the file or drop the copy?' },`
- After: `... Add the file or drop the copy?', r: '<r text>' },`

The anchor `Add the file or drop the copy?' }` occurs once in data.mjs.

## atlas.html:161 (`const NODES = `)

The builder writes `JSON.stringify(NODES)`. Only the Q-N1 item changes.

- Before: `... Add the file or drop the copy?"}`
- After: `... Add the file or drop the copy?","r":"<r text>"}`

The anchor `Add the file or drop the copy?"}` occurs once in atlas.html. `JSON.stringify` keeps `<` and `>` as they are, so `<r text>` goes in unchanged.

Proof: the one-time check in [quickstart.md](../quickstart.md) Q1 prints `same`.

## SYSTEM.md

Three lines, exact, in [system-md-lines.txt](system-md-lines.txt):

1. Line 5, the status line (builder `buildSystemMd`, status line form).
2. Line 318, the structure list line, builder form `- ~~**${id}** ${md(c.q)}~~ ✓ ${md(c.r)}`. The q text starts with `<b>Q-N1</b>`, so `**Q-N1**` shows twice, as today.
3. Line 440, the index line, builder form `- ~~**${id}**~~ (${code}) ✓ ${md(c.r)}`.

Line 9 (onePara) changes only `Its 10 open questions` to `Its 9 open questions`. data.mjs:9 gets the same change.

Q-N2 (data.mjs:190, SYSTEM.md:319 and :441) does not change.
