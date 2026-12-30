import fnmatch
import json
import os
import re
import secrets
import subprocess
import sys
import tempfile
from datetime import date, datetime

USAGE = ("usage: st-decisions.py add --question <text> --options <text> --recommended <text> --answer <text> "
         "--agreed yes|no --by user|relay|unsure [--reason <text>] [--why]\n"
         "st-decisions.py reason <id> --text <text>\n"
         "st-decisions.py setting [on|off|default|days <n>|reasons <n>|skips <n>]")
FOLDER = os.environ.get("ST_DECISIONS_DIR") or os.path.expanduser("~/.claude/stratum")
OWN = os.path.join(FOLDER, f"records-{os.uname().nodename}.jsonl")
IGNORE = os.path.join(FOLDER, ".gitignore")
SETTING = os.path.join(FOLDER, "why.json")
DEFAULT = {"asking": True, "days": 30, "reasons": 60, "skips": 10}
CHANGES = {(): {}, ("on",): {"asking": True}, ("off",): {"asking": False}, ("default",): DEFAULT}
NAMES = {"days": "working days", "reasons": "reasons", "skips": "skips in a row"}
TEXTS = ("question", "options", "recommended", "answer")
SETTING_FAULT = (f'fault: the setting file {SETTING} cannot be read. No "why" question comes until it is repaired: '
                 "/stratum:st-model why default")
RECORD_FAULT = f'fault: a record file in {FOLDER} cannot be read. No "why" question comes until it is repaired'


def stop(code, text):
    print(text, file=sys.stderr)
    sys.exit(code)


def flags(words, needed, optional=()):
    found, words = {}, iter(words)
    for word in words:
        name = word[2:]
        value = "yes" if name == "why" else next(words, None)
        if word[:2] != "--" or name not in needed + optional or name in found or value is None:
            stop(2, USAGE)
        found[name] = value if value.strip() else ""
    if not all(found.get(name) for name in needed):
        stop(2, USAGE)
    return {**dict.fromkeys(optional, ""), **found}


def replace(path, text):
    fd, tmp = tempfile.mkstemp(dir=FOLDER)
    try:
        with os.fdopen(fd, "w") as fh:
            fh.write(text)
        os.replace(tmp, path)
    except BaseException:
        os.remove(tmp)
        raise


def prepare():
    os.makedirs(FOLDER, 0o700, exist_ok=True)
    try:
        with open(os.open(IGNORE, os.O_RDONLY | os.O_NOFOLLOW), "rb") as fh:
            if fh.read().splitlines() != [b"*"]:
                raise OSError("its .gitignore has other content")
    except FileNotFoundError:
        replace(IGNORE, "*\n")
    os.chmod(FOLDER, 0o700)


def append(line):
    prepare()
    data = b"\n" + json.dumps(line).encode()
    fd = os.open(OWN, os.O_WRONLY | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o600)
    try:
        os.fchmod(fd, 0o600)
        if os.write(fd, data) != len(data):
            raise OSError("the line was cut")
    finally:
        os.close(fd)


def usable(line):
    try:
        found = json.loads(line.decode())
        if not isinstance(found, dict) or not isinstance(found.get("id"), str):
            return None
        if "time" in found and datetime.fromisoformat(found["time"]).utcoffset() is None:
            return None
    except (ValueError, TypeError, RecursionError):
        return None
    return found


def load_records():
    records, reasoned = {}, set()
    try:
        names = sorted(os.listdir(FOLDER))
    except FileNotFoundError:
        names = []
    for name in fnmatch.filter(names, "records-*.jsonl"):
        with open(os.path.join(FOLDER, name), "rb") as fh:
            for found in filter(None, map(usable, fh)):
                if "time" in found:
                    records[found["id"]] = found
                if found.get("reason"):
                    reasoned.add(found["id"])
    return records, reasoned


def load_setting():
    try:
        with open(SETTING, "rb") as fh:
            found = json.load(fh)
    except FileNotFoundError:
        return DEFAULT
    except (OSError, ValueError, RecursionError):
        return None
    if not isinstance(found, dict):
        return None
    found = {**DEFAULT, **found}
    good = type(found["asking"]) is bool and all(type(found[key]) is int and found[key] > 0 for key in NAMES)
    return found if good else None


def count():
    records, reasoned = load_records()
    mine = [r for r in records.values() if r.get("by") == "user"]
    mine.sort(key=lambda r: datetime.fromisoformat(r["time"]))
    row = longest = 0
    for r in mine:
        if r["id"] in reasoned:
            row = 0
        elif r.get("asked"):
            row += 1
            longest = max(longest, row)
    today = date.today().isoformat()
    return {"days": len({r["time"][:10] for r in mine if r["time"][:10] < today}),
            "reasons": sum(r["id"] in reasoned for r in mine), "skips": longest}


def reached(counts, setting):
    return [f"{counts[key]} {name}, the limit is {setting[key]}" for key, name in NAMES.items()
            if counts[key] >= setting[key]]


def repo():
    try:
        out = subprocess.run(["git", "rev-parse", "--git-common-dir"], capture_output=True).stdout
    except OSError:
        out = b""
    path = os.path.abspath(os.fsdecode(out).rstrip("\n"))
    return os.path.basename(os.path.dirname(path) if os.path.basename(path) == ".git" else path)


def add(words):
    given = flags(words, (*TEXTS, "agreed", "by"), ("reason", "why"))
    if given["agreed"] not in ("yes", "no") or given["by"] not in ("user", "relay", "unsure"):
        stop(2, USAGE)
    setting = load_setting()
    faults = [] if setting else [SETTING_FAULT]
    if given["agreed"] == "yes":
        cause = "the user agreed"
    elif given["by"] != "user":
        cause = "it is not sure that the user answered"
    elif given["reason"]:
        cause = "the reason is there"
    elif not given["why"]:
        cause = "this reply has no place for the line"
    elif not setting:
        cause = "the setting file cannot be read"
    elif not setting["asking"]:
        cause = "the asking is off"
    else:
        try:
            cause = "; ".join(reached(count(), setting))
        except OSError:
            cause = "the records cannot be read"
            faults.append(RECORD_FAULT)
    rid = secrets.token_hex(6)
    append({"id": rid, "time": datetime.now().astimezone().isoformat(), "repo": repo(),
            **{name: given[name] for name in TEXTS}, "agreed": given["agreed"] == "yes", "by": given["by"],
            "asked": not cause, "reason": given["reason"]})
    print(f"{rid} do not ask: {cause}" if cause else f"{rid} ask", *faults, sep="\n")


def reason(words):
    rid = words[0] if words else ""
    text = flags(words[1:], ("text",))["text"]
    if not rid.strip():
        stop(2, USAGE)
    if rid not in load_records()[0]:
        stop(2, f"refused: there is no record {rid}")
    append({"id": rid, "reason": text})
    print(f"{rid} has the reason")


def change_setting(words):
    if len(words) == 2 and words[0] in NAMES:
        if not re.fullmatch("[1-9][0-9]{0,8}", words[1]):
            stop(2, f"refused: {words[1]} is not a whole number of 1 or more. Nothing changed.")
        change = {words[0]: int(words[1])}
    elif tuple(words) in CHANGES:
        change = CHANGES[tuple(words)]
    else:
        stop(2, USAGE)
    counts = count()
    setting = DEFAULT if change is DEFAULT else load_setting()
    if not setting:
        stop(1, SETTING_FAULT)
    if change:
        setting = {**setting, **change}
        prepare()
        replace(SETTING, json.dumps(setting) + "\n")
    print(f"asking: {'on' if setting['asking'] else 'off'}")
    for key, name in NAMES.items():
        print(f"{name}: {counts[key]} of {setting[key]}")
    for text in reached(counts, setting):
        print(f"stopped: {text}. A higher number starts the asking again.")
    print(f"folder: {FOLDER}")


commands = {"add": add, "reason": reason, "setting": change_setting}
if len(sys.argv) < 2 or sys.argv[1] not in commands:
    stop(2, USAGE)
try:
    parent, name = os.path.split(os.path.realpath(FOLDER))
    if os.environ.get("ST_DECISIONS_DIR") and not (
            parent == os.path.realpath(tempfile.gettempdir()) and name.startswith("st-decisions-")):
        stop(1, f"fault: ST_DECISIONS_DIR is only for tests: {FOLDER} is not a folder st-decisions-* "
                "in the temporary folder. Nothing was written.")
    commands[sys.argv[1]](sys.argv[2:])
except OSError as e:
    stop(1, f"fault: nothing was written in {FOLDER}: {e.strerror or e}")
