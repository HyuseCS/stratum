#!/usr/bin/env bash
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && main=$(dirname "$common") || main=.
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" || exit 1
af=.stratum/advisor.json
[ -e "$af" ] || af=$main/.stratum/advisor.json
exec python3 -I - "$af" "$@" <<'PY'
import json, os, re, sys

path = os.path.abspath(sys.argv[1])
words = sys.argv[2:]
keys = ("mode", "model", "effort")
forms = "forms: advisor | advisor default | advisor [mode auto|codex|both|off] [model <name>|model default] [effort <level>|effort default]"
dflt = "default (Codex's own)"


# ponytail: the advisor rule is copied from scripts/st-advisor.sh and the parity test guards it, move it into one shared file the next time it changes
def ok(s):
    return (isinstance(s, dict) and set(s) <= {"mode", "model", "effort"} and all(isinstance(v, str) for v in s.values())
        and s.get("mode", "auto") in ("auto", "codex", "both", "off")
        and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}", s.get("model", "x"))
        and re.fullmatch(r"[a-z]{1,16}", s.get("effort", "x")))


def bad(k, v):
    if k == "mode":
        return None if v in ("auto", "codex", "both", "off") else f"mode {json.dumps(v)} is not auto, codex, both or off"
    pat = r"[A-Za-z0-9][A-Za-z0-9._:/-]{0,63}" if k == "model" else r"[a-z]{1,16}"
    return None if re.fullmatch(pat, v) else f"{k} {json.dumps(v)} does not match {pat}"


def reason(s):
    if not isinstance(s, dict):
        return "not a JSON object"
    for k in s:
        if k not in keys:
            return f"unknown key {json.dumps(k)}"
    for k, v in s.items():
        if not isinstance(v, str):
            return f"{json.dumps(k)} is not a string"
    return next((b for k, v in s.items() if (b := bad(k, v))), "fails the advisor rules")


def out(code, *lines):
    print(*lines, sep="\n")
    sys.exit(code)


def form(why):
    out(1, f"refused: {why}. Nothing changed.", forms)


def show(s):
    return f"advisor: mode {s.get('mode', 'auto (no mode key)')}, Codex model {s.get('model', dflt)}, Codex effort {s.get('effort', dflt)}. File: {path}."


none = "advisor: mode not set, so the advisor is off. No .stratum/advisor.json in this checkout or the main checkout."

change = {}
if words == ["default"]:
    change = {"model": None, "effort": None}
else:
    i = 0
    while i < len(words):
        w = words[i]
        if w == "default":
            form('"default" goes alone')
        if w not in keys:
            out(3, f"ask: which key is {json.dumps(w)} for: model, effort or mode? Nothing changed.", forms)
        if i + 1 == len(words):
            form(f'"{w}" has no value')
        if w in change:
            form(f'"{w}" given twice')
        v = words[i + 1]
        if v == "default":
            if w == "mode":
                form("mode is never removed")
            v = None
        change[w] = v
        i += 2

errs = [b for k, v in change.items() if v is not None and (b := bad(k, v))]
if errs:
    out(1, *(f"refused: {b}. Nothing changed." for b in errs))

exists = os.path.exists(path)
cur = {}
if exists:
    try:
        cur = json.loads(open(path, "rb").read())
        why = None if ok(cur) else reason(cur)
    except (OSError, ValueError, RecursionError):
        why = "not valid JSON"
    if why:
        out(1, f"refused: {path} fails the advisor rules: {why}. Nothing changed. Fix or delete the file by hand.")

if not words:
    out(0, show(cur) if exists else none)

new = dict(cur)
for k in keys:
    if k in change:
        if change[k] is None:
            new.pop(k, None)
        else:
            new[k] = change[k]

if not exists:
    if not new:
        out(0, none, "Nothing changed.")
    if "mode" not in new:
        out(3, "ask: no advisor.json yet. Ask the advisor mode question of /stratum:st-init step 11, then run again with mode <answer> first. Nothing changed.")

if exists and new == cur:
    out(0, show(cur), "Nothing changed.")

if not ok(new):
    out(1, "refused: the new values fail the advisor rules. Nothing changed.")

real = os.path.realpath(path)
tmp = f"{real}.{os.getpid()}.tmp"
try:
    os.makedirs(os.path.dirname(real), exist_ok=True)
    with open(tmp, "x") as f:
        f.write(json.dumps(new) + "\n")
    os.replace(tmp, real)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    out(1, f"refused: cannot write {path}: {e.strerror or e}. Nothing changed.")

here = os.path.abspath(".stratum/advisor.json")
out(0, show(new), "An open Codex tab keeps its old values until you close it.",
    "Commit .stratum/advisor.json to share it." if path == here else f"Commit {path} in the main checkout to share it.")
PY
