#!/usr/bin/env bash
# CLAUDE_CONFIG_DIR overrides ~/.claude, matching where the hooks write the flag (issue #34)
flag=$(node -e '
const fs = require("fs"), os = require("os"), path = require("path"), { createHash } = require("crypto");
let ws = {};
try { ws = JSON.parse(fs.readFileSync(0, "utf8")).workspace || {}; } catch (e) {}
const dir = String(ws.project_dir || ws.current_dir || "").trim();
const base = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude");
console.log(dir ? path.join(base, "ponytail-modes", createHash("sha256").update(path.normalize(dir)).digest("hex")) : path.join(base, ".ponytail-active"));
')
[ -f "$flag" ] || exit 0

mode=$(head -n1 "$flag" | tr -d '[:space:]')

# ultra is the high-intensity mode; flag it amber so it stands out from the
# default green at a glance. The level is still in the text, so color is a
# redundant cue, not the only one.
color=108
[ "$mode" = "ultra" ] && color=173

if [ -z "$mode" ] || [ "$mode" = "full" ]; then
    printf '\033[38;5;%sm[PONYTAIL]\033[0m' "$color"
else
    printf '\033[38;5;%sm[PONYTAIL:%s]\033[0m' "$color" "$(printf '%s' "$mode" | tr '[:lower:]' '[:upper:]')"
fi
