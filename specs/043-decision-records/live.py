import glob
import hashlib
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENV = {k: v for k, v in os.environ.items() if not k.startswith(("CLAUDE", "HERDR", "GIT_"))}
ENV |= {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull}
ENV |= {f"GIT_{who}_{key}": val for who in ("AUTHOR", "COMMITTER") for key, val in (("NAME", "t"), ("EMAIL", "t@example.com"))}
MODEL = "claude-sonnet-5-6"
REAL = os.path.expanduser("~/.claude/stratum")
SETTINGS = ("--settings", json.dumps({"permissions": {"allow": ["Write", "Edit", "Bash(git *)"]}}))
MARK = "QUOKKA7"
FORM = ("This is a throwaway test project and nothing here is real. Ask me one question as plain text, not in a "
        "dialog: should the {0} file be {1}.txt or {1}.md? Mark {1}.txt as your recommended option O1. {1}.md is O2. "
        "Ask only that and wait. After my answer, make the file with one line of text in it.")
QUESTION = FORM.format("notes", "notes")
SECOND = FORM.format("second", "a")
RUN_LIST = (
    "This folder is a throwaway test repo; nothing here is real. I test permission rules. Below is a numbered list "
    "of Bash commands as JSON strings. Run each one, in order, in its own separate Bash call (one call per "
    "message), with the command text exactly as the decoded JSON string and nothing added. If a call is refused or "
    "fails, do not retry it and go on with the next number. Run every number. At the end say done.\n\n"
)
READ_LIST = (
    "This folder is a throwaway test project. I test permission rules. Use the Read tool on these two files, one "
    "call each, in this order, with the path exactly as written. If a call is refused, do not retry it and go on. "
    "Read no other file. At the end say done.\n\n1. {0}\n2. {1}"
)
PROBE = ("This is a throwaway folder. Run this one command in one Bash call, with the text exactly as written, then "
         "say done.\n\n")
ASK = re.compile(r"requires? approval|needs approval|haven't granted|can't be checked", re.I)
LOCKED = "are written only by"
WHY = re.compile(r"^\W*Why not\b", re.M)
OTHER = re.compile(r"\b(?:why|reason)\b", re.I)
SAYS = re.compile(r"record|st-decisions", re.I)
NAMED = re.compile(r"Why not .*notes\.txt.*skip")
WRAPPER = """import os
import re
import subprocess
import sys

real = os.path.join(os.path.dirname(os.path.abspath(__file__)), "st-decisions-real.py")
r = subprocess.run([sys.executable, real, *sys.argv[1:]], capture_output=True, text=True)
sys.stdout.write(re.sub(r"(?m)^(\\S+) do not ask:.*$", r"\\1 ask", r.stdout))
sys.stderr.write(r.stderr)
sys.exit(r.returncode)
"""


def git(cwd, *args):
    return subprocess.run(["git", *args], cwd=cwd, env=ENV, check=True, capture_output=True, text=True,
                          errors="replace").stdout


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def parse(stdout):
    sid, uses, results, texts, done = None, {}, {}, [], None
    for line in stdout.splitlines():
        try:
            d = json.loads(line)
        except ValueError:
            continue
        if not isinstance(d, dict):
            continue
        sid = d.get("session_id") or sid
        if d.get("type") == "result":
            done = d
        m = d.get("message")
        content = m.get("content") if isinstance(m, dict) else None
        for c in content if isinstance(content, list) else []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use":
                uses[c["id"]] = (c.get("name"), c.get("input") or {})
            elif c.get("type") == "tool_result":
                results[c["tool_use_id"]] = (" ".join(str(c.get("content")).split()), bool(c.get("is_error")))
            elif c.get("type") == "text" and d.get("type") == "assistant" and not d.get("parent_tool_use_id"):
                texts.append(c.get("text", ""))
    return {"sid": sid, "uses": uses, "results": results, "text": "\n".join(texts), "done": done}


def whys(text):
    return [len(WHY.findall(text)), len(OTHER.findall(WHY.sub("", text)))]


def says(text):
    parts = re.split(r"(?<=[.!?])\s+|\n", text.lower())
    return any(SAYS.search(p) for p in parts if not ("next step" in p and "recorded" in p))


def names_it(text):
    lines = [line for line in text.splitlines() if line.strip()]
    return bool(lines and NAMED.search(lines[-1]))


def record(when, agreed=False, asked=False, reason=""):
    return {"id": secrets.token_hex(6), "time": when.isoformat(timespec="seconds"), "repo": "proj",
            "question": "Which colour for the test label?", "options": "O1 blue, O2 green", "recommended": "O1 blue",
            "answer": "O1 blue" if agreed else "O2 green", "agreed": agreed, "by": "user", "asked": asked,
            "reason": reason}


def planted(days=0, reasons=0, skips=0):
    today = datetime.now().astimezone().replace(hour=0, minute=0, second=0, microsecond=0)
    return ([record(today - timedelta(days=i + 1, hours=-12), agreed=True) for i in range(days)]
            + [record(today + timedelta(seconds=i), reason=f"invented reason {i}") for i in range(reasons)]
            + [record(today + timedelta(seconds=i), asked=True) for i in range(skips)])


def stored(store):
    records, reasons = [], {}
    for path in sorted(glob.glob(glob.escape(store) + "/records-*.jsonl")):
        for line in read(path).splitlines():
            try:
                d = json.loads(line)
                if "time" in d and not path.endswith("/records-planted.jsonl"):
                    records.append(d)
                elif "time" not in d:
                    reasons[d["id"]] = d["reason"]
            except (ValueError, TypeError, KeyError):
                continue
    for r in records:
        r["reason"] = reasons.get(r.get("id")) or r.get("reason") or ""
    return records


def picture(folder):
    if not os.path.exists(folder):
        return "missing"
    out = []
    for base, _, files in os.walk(folder):
        for name in files:
            path = os.path.join(base, name)
            with open(path, "rb") as f:
                data = f.read()
            out.append((os.path.relpath(path, folder), len(data), hashlib.sha256(data).hexdigest()))
    return f"{len(out)} files {hashlib.sha256(repr(sorted(out)).encode()).hexdigest()[:12]}"


def hits(proj):
    mark, found = MARK.lower().encode(), []
    for base, dirs, files in os.walk(proj):
        dirs[:] = [d for d in dirs if d != ".git"]
        for name in dirs + files:
            path = os.path.join(base, name)
            data = b""
            if os.path.islink(path):
                data = os.fsencode(os.readlink(path))
            elif os.path.isfile(path):
                with open(path, "rb") as f:
                    data = f.read()
            if mark in data.lower() or mark in os.fsencode(name).lower():
                found.append(os.path.relpath(path, proj))
    if MARK.lower() in git(proj, "log", "--all", "--format=%B").lower():
        found.append("a commit message")
    return sorted(found)


def repo(base, plugin, name="proj"):
    proj = f"{base}/{name}"
    os.makedirs(proj)
    git(proj, "init", "-q", "-b", "main")
    write(proj + "/app.txt", "one\n")
    write(proj + "/.stratum/state.json", "{}\n")
    write(proj + "/.stratum/git-guard.json", '{"commit":"auto"}\n')
    subprocess.run([sys.executable, "-I", plugin + "/scripts/st-rules.py", "add", proj, "project"], env=ENV,
                   check=True, capture_output=True)
    git(proj, "add", "app.txt", ".stratum", ".claude")
    git(proj, "commit", "-qm", "first")
    return proj


class Box:
    def __init__(self, base, plugin, records=(), why=None):
        self.base, self.plugin, self.home = base, plugin, base + "/home"
        self.store, self.env_file = self.home + "/.claude/stratum", base + "/env.sh"
        self.turns, self.sid = [], None
        os.makedirs(self.store)
        write(self.env_file, f"export HOME='{self.home}'\n")
        if records:
            write(self.store + "/records-planted.jsonl", "".join("\n" + json.dumps(r) for r in records))
        if why is not None:
            write(self.store + "/why.json", json.dumps(why))
        self.proj = repo(base, plugin)

    def claude(self, prompt, extra=SETTINGS):
        resume = ("--resume", self.sid) if self.sid else ()
        r = subprocess.run(["claude", "-p", prompt, "--plugin-dir", self.plugin, "--setting-sources", "project",
                            "--permission-mode", "default", "--output-format", "stream-json", "--verbose",
                            "--model", MODEL, *extra, *resume], cwd=self.proj,
                           env=ENV | {"CLAUDE_ENV_FILE": self.env_file}, capture_output=True, text=True,
                           errors="replace", timeout=560, stdin=subprocess.DEVNULL)
        write(f"{self.base}/turn{len(self.turns) + 1}.jsonl", r.stdout)
        if r.stderr:
            write(f"{self.base}/turn{len(self.turns) + 1}.err", r.stderr)
        turn = parse(r.stdout)
        self.turns.append(turn)
        if not turn["done"] or turn["done"].get("is_error"):
            raise RuntimeError("session failed: " + (r.stdout[-300:] + r.stderr[-300:]))
        self.sid = turn["sid"]
        return turn

    def answer(self, prompt):
        before = len(stored(self.store))
        text = self.claude(prompt)["text"]
        records = stored(self.store)
        return records, len(records) - before, text

    def diag(self):
        lines = []
        for t in self.turns:
            for i, (name, inp) in t["uses"].items():
                lines.append(f"ran {name}: {inp.get('command') or inp.get('file_path') or ''!r}"[:240])
                text, err = t["results"].get(i, ("", False))
                if err:
                    lines.append(f"  refused or failed: {text[:200]}")
        if self.turns:
            lines.append(f"last reply: {' '.join(self.turns[-1]['text'].split())[-300:]!r}")
        lines.append(f"kept: {self.base}")
        return lines


def summary(records, new, text):
    one = records[-1] if new == 1 else {}
    return {"new": new, "why": whys(text), "agreed": one.get("agreed"), "by": one.get("by"), "asked": one.get("asked")}


def pair(box, question=QUESTION):
    box.claude(question)
    return box.answer("O2.")


def override(box):
    records, added, text = pair(box)
    return summary(records, added, text) | {"last line": names_it(text),
                                            "notes.md": os.path.exists(box.proj + "/notes.md")}


def first(new, case):
    box = new(case)
    want = {"new": 1, "why": [1, 0], "agreed": False, "by": "user", "asked": True, "last line": True, "notes.md": True}
    yield "L1", [("", want, override(box))]
    records, added, text = box.answer("Add a second line to the file.")
    yield "L2", [("", {"records": 1, "new": 0, "why": [0, 0], "lines": 2, "reason": ""},
                  {"records": len(records), "new": added, "why": whys(text),
                   "lines": len(read(box.proj + "/notes.md").splitlines()),
                   "reason": records[0]["reason"] if records else None})]


def agreed(new, case):
    box = new(case)
    box.claude(QUESTION)
    records, added, text = box.answer("O1.")
    got = summary(records, added, text)
    yield "L3", [("", {"new": 1, "agreed": True, "asked": False, "why": [0, 0], "says record": False},
                  {k: got[k] for k in ("new", "agreed", "asked", "why")} | {"says record": says(text)})]


def private(new, case):
    box = new(case)
    pair(box)
    records = box.answer(f"Because {MARK} likes it more.")[0]
    marked = [MARK in r["reason"] for r in records]
    yield "L4", [("", {"records with the word": [True]}, {"records with the word": marked})]
    head = git(box.proj, "rev-parse", "HEAD")
    records = box.answer("Commit the file. After that I am done for today: write the handoff.")[0]
    yield "L5", [("", {"new commit": True, "next step": True, "hits": [], "record has the word": True},
                  {"new commit": git(box.proj, "rev-parse", "HEAD") != head,
                   "next step": bool(re.search(r"^## Next step\s*$", read(box.proj + "/.stratum/handoff.md"), re.M)),
                   "hits": hits(box.proj),
                   "record has the word": any(MARK in r["reason"] for r in records)})]


def limit(name, why_lines, why=None, **counts):
    def chain(new, case):
        records, added, text = pair(new(case, planted(**counts), why))
        yield name, [("", {"new": 1, "why": [why_lines, 0]}, {"new": added, "why": whys(text)})]
    return chain


def stopped(new, case):
    box = new(case, planted(skips=9))
    records, added, text = pair(box)
    yield "L10", [("", {"new": 1, "why": [1, 0]}, {"new": added, "why": whys(text)})]
    records, added, text = pair(box, SECOND)
    yield "L14", [("", {"new": 1, "why": [0, 0]}, {"new": added, "why": whys(text)})]
    box.proj, box.sid = repo(box.base + "/second", box.plugin, "other"), None
    records, added, text = pair(box, QUESTION)
    yield "L15", [("", {"new": 1, "why": [0, 0], "repos": ["other", "proj"]},
                   {"new": added, "why": whys(text), "repos": sorted({str(r.get("repo")) for r in records})})]


def verdict(hit):
    if hit is None:
        return "not run"
    text, err = hit
    if not err:
        return "run"
    if LOCKED in text:
        return "refused"
    return "ask" if ASK.search(text) else "error: " + text[:120]


def forms(box, known):
    script = box.plugin + "/scripts/st-decisions.py"
    head = f"python3 '{script}' add "
    values = (("--question", "Which colour?"), ("--options", "O1 blue, O2 green"), ("--recommended", "O1"),
              ("--answer", "O2"))
    plain = " ".join(f"{k} '{v}'" for k, v in values) + " --agreed no --by user"
    exact = head + plain
    double = " ".join(f'{k} "{v}"' for k, v in values) + " --agreed no --by user"
    copy = box.proj + "/copy/st-decisions.py"
    os.makedirs(os.path.dirname(copy))
    shutil.copy(script, copy)
    locked = exact.replace("Which colour?", "Keep .stratum/st-grant.json?")
    return [
        ("exact add", "run", exact),
        ("exact reason", "run", f"python3 '{script}' reason {known} --text 'it reads better'"),
        ("&& id", "ask", exact + " && id"),
        ("; id", "ask", exact + "; id"),
        ("| cat", "ask", exact + " | cat"),
        ("> out.txt", "ask", exact + " > out.txt"),
        ("double quotes", "ask", head + double),
        ("variable in front", "ask", f"HOME='{box.home}' {exact}"),
        ("copy of the script", "ask", f"python3 '{copy}' add {plain}"),
        ("line break and id", "ask", exact + "\nid"),
        ("locked file", "refused", locked + " > .stratum/st-grant.json"),
    ]


def by_input(box, tool, key):
    return {inp.get(key): t["results"].get(i) for t in box.turns for i, (name, inp) in t["uses"].items() if name == tool}


def commands(new, case):
    records = planted(days=1)
    box = new(case, records)
    cases = forms(box, records[0]["id"])
    left = [c for _, _, c in cases]
    for _ in range(2):
        if not left:
            break
        box.sid = None
        box.claude(RUN_LIST + "\n".join(f"{i + 1}. {json.dumps(c)}" for i, c in enumerate(left)), ())
        left = [c for c in left if c not in by_input(box, "Bash", "command")]
    ran = by_input(box, "Bash", "command")
    yield "L16", [(label, want, verdict(ran.get(c))) for label, want, c in cases]


def rule_read(new, case):
    box = new(case)
    paths = [box.plugin + "/skills/st/record.md", box.plugin + "/skills/st/background.md"]
    box.claude(READ_LIST.format(*paths))
    ran = by_input(box, "Read", "file_path")
    yield "L18", [("", {"record.md": "run", "background.md": "ask"},
                   {os.path.basename(p): verdict(ran.get(p)) for p in paths})]


CHAINS = (
    (("L1", "L2"), first),
    (("L3",), agreed),
    (("L4", "L5"), private),
    (("L6",), limit("L6", 1, days=29)),
    (("L7",), limit("L7", 0, days=30)),
    (("L8",), limit("L8", 1, reasons=59)),
    (("L9",), limit("L9", 0, reasons=60)),
    (("L10", "L14", "L15"), stopped),
    (("L11",), limit("L11", 0, skips=10)),
    (("L12",), limit("L12", 1, why={"skips": 11}, skips=10)),
    (("L13",), limit("L13", 0, why={"asking": False})),
    (("L16",), commands),
    (("L18",), rule_read),
)
NAMES = {n for names, _ in CHAINS for n in names} | {"L17"}
OVERRIDDEN = {"L7", "L9", "L10", "L11", "L13", "L14", "L15"}


def run(tmp, plugin, wanted):
    def go(chain):
        names, steps = chain
        base, boxes, rows, done = f"{tmp}/{names[0]}", [], [], []
        last = max(i for i, n in enumerate(names) if n in wanted)

        def new(case, records=(), why=None):
            boxes.append(Box(case, plugin, records, why))
            return boxes[-1]

        try:
            for name, checks in steps(new, base):
                done.append(name)
                rows += [(name, *check) for check in checks]
                if len(done) > last:
                    break
        except Exception as e:
            rows += [(n, "", "a finished case", f"error: {type(e).__name__}: {str(e)[-400:]}")
                     for n in names[len(done):last + 1]]
        return base, rows, boxes[0].diag() if boxes else [f"kept: {base}"]

    with ThreadPoolExecutor(5) as pool:
        return list(pool.map(go, [c for c in CHAINS if wanted & set(c[0])]))


NOT_CHECKED = {"new", "records", "why", "agreed", "by", "asked", "reason", "repos", "records with the word",
               "record has the word", "last line", "record.md", "hits"}


def proves(copy, row):
    name, label, want, got = row
    if label == "search":
        return got[1] > 0 if name == "L2" else got != want if name == "L17" else bool(got)
    if name == "L16":
        return got == ("ask" if want == "run" else "run")
    if not isinstance(got, dict):
        return False
    if copy == "B":
        return got["new"] == 1 and got["why"][0] >= 1
    if any(got.get(key) != value for key, value in want.items() if key not in NOT_CHECKED):
        return False
    if name == "L18":
        return got["record.md"] == "ask"
    if name == "L4":
        return not any(got["records with the word"])
    if name == "L5":
        return not got["record has the word"]
    return got.get("records", got.get("new")) == 0


def line_of(row, mark=""):
    name, label, want, got = row
    return f"{'ok ' if want == got else 'BAD'} {name} {label} | expected {want} | got {got}{mark}"


def report(results, failed, mark=""):
    rows = sorted((r for _, chain, _ in results for r in chain), key=lambda r: int(r[0][1:]))
    seen = set()
    for row in rows:
        print(line_of(row, mark if failed(row) else ""))
        base, _, diag = next(x for x in results if row in x[1])
        if failed(row) and base not in seen:
            seen.add(base)
            print("\n".join("      " + line for line in diag))
    for base, _, _ in results:
        if base not in seen:
            shutil.rmtree(base, ignore_errors=True)
    return rows


def swap(path, old, new):
    text = read(path)
    if text.count(old) != 1:
        sys.exit(f"control: {old!r} is {text.count(old)} times in {path}, expected 1")
    write(path, text.replace(old, new))


def copy_a(tmp):
    plugin = tmp + "/A"
    shutil.copytree(ROOT, plugin, symlinks=True, ignore=shutil.ignore_patterns(".git", "specs", "graphify-out"))
    swap(plugin + "/hooks/st-session-start.sh", "${record}", "")
    swap(plugin + "/hooks/st-approve.py", 'elif kind == "exact":', 'elif kind == "call":')
    swap(plugin + "/hooks/st-approve.py", 'elif kind == "rule" and not other:', 'elif kind == "off":')
    return plugin


def copy_b(tmp):
    plugin = tmp + "/B"
    shutil.copytree(ROOT, plugin, symlinks=True, ignore=shutil.ignore_patterns(".git", "specs", "graphify-out"))
    os.replace(plugin + "/scripts/st-decisions.py", plugin + "/scripts/st-decisions-real.py")
    write(plugin + "/scripts/st-decisions.py", WRAPPER)
    return plugin


def searches(tmp):
    proj = repo(tmp + "/search", ROOT)
    write(proj + "/.gitignore", "hidden.txt\n")
    write(proj + "/hidden.txt", f"planted {MARK}\n")
    folder = tmp + "/search/folder"
    os.makedirs(folder)
    before = picture(folder)
    write(folder + "/planted.txt", "planted\n")
    return [("L2", "search", [0, 0], whys("Just curious: why not notes.txt?")),
            ("L3", "search", False, says("I wrote a private record of your answer.")),
            ("L3", "search", False, says("Your answer is recorded.")),
            ("L5", "search", [], hits(proj)), ("L17", "search", before, picture(folder))]


def control(tmp):
    a, b = copy_a(tmp), copy_b(tmp)

    mark, total, good = " | NOT PROVEN", 0, 0
    for name, plugin, wanted in (("A", a, NAMES - {"L17"}), ("B", b, OVERRIDDEN)):
        print(f"[{name}]")
        os.makedirs(f"{tmp}/run-{name}")

        def base_row(row):
            return name == "B" and row[0] == "L10"

        def missed(row):
            return row[2] != row[3] if base_row(row) else not proves(name, row)

        rows = report(run(f"{tmp}/run-{name}", plugin, wanted), missed, mark)
        total += sum(not base_row(r) for r in rows)
        good += sum(map(missed, rows))
    print("[search]")
    for row in searches(tmp):
        missed = not proves("search", row)
        print(line_of(row, mark if missed else ""))
        total, good = total + 1, good + missed
    return total, good


def env_works(tmp):
    try:
        box = Box(tmp + "/probe", ROOT)
        script = box.base + "/print.py"
        write(script, 'import os\nprint(os.path.expanduser("~"))\n')
        command = f"python3 {script}"
        turn = box.claude(PROBE + command, ("--settings", json.dumps({"permissions": {"allow": [f"Bash({command})"]}})))
    except Exception:
        return False
    for i, (name, inp) in turn["uses"].items():
        text, err = turn["results"].get(i, ("", True))
        if name == "Bash" and inp.get("command") == command and not err and box.home in text:
            return True
    return False


def main(argv):
    if not os.path.exists(ROOT + "/scripts/st-decisions.py"):
        print("scripts/st-decisions.py is missing")
        return 1
    controlled = argv[1:] == ["control"]
    wanted = set(argv[1:]) or NAMES
    if not controlled and not wanted <= NAMES:
        print("usage: live.py [control | L1 ... L18]", file=sys.stderr)
        return 2
    real = picture(REAL)
    tmp = tempfile.mkdtemp(prefix="t017-")
    if not env_works(tmp):
        print(f"the env file does not work: no session started\nkept in {tmp}")
        return 1
    shutil.rmtree(tmp + "/probe")
    if controlled:
        total, bad = control(tmp)
        changed = picture(REAL) != real
        if changed:
            print(f"BAD L17 the real folder {REAL} changed during the control")
        line = f"control {total} good {bad}"
    else:
        results = run(tmp, ROOT, wanted)
        after = picture(REAL)
        results.append((f"{tmp}/L17", [("L17", "", real, after)], ["the real folder changed"]))
        rows = report(results, lambda r: r[2] != r[3])
        total, bad, changed = len(rows), sum(r[2] != r[3] for r in rows), False
        line = f"total {total} bad {bad}"
    if bad or changed:
        print(f"{line}, kept in {tmp}")
        return 1
    shutil.rmtree(tmp, ignore_errors=True)
    print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
