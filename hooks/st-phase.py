#!/usr/bin/env python3
import functools
import hashlib
import importlib.util
import json
import os
import re
import sys
import tempfile
import time

try:
    import fcntl
except ImportError:
    fcntl = None

BEFORE = {"plan": "define", "inspect": "plan", "build": "inspect", "close": "build"}
LABEL = {p: f"[Full lane | {p.title()}]" for p in ("define", "plan", "inspect", "build", "close")}
LABEL.update(fast="[Fast lane]", quick="[Quick lane]", design="[Design lane]")
PHASES = ("define", "plan", "inspect", "build", "close", "fast", "quick", "full")
HELD = ("build", "worker")
NO_LABEL = ("ponytail", "ponytail-help", "shape", "theme", "model")
NAME = re.compile(r"/stratum:st-([a-z][a-z-]*)(?:\s|$)")
SKILLS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "skills")
PRE = r"^(?:\[[^\]\n]*\][ \t]*)?(?:- )?(?:\*\*|`)?"
RISK = re.compile(PRE + r"Lane: ([A-Za-z]+), risk ((?i:high|normal|low|none))\b", re.M)
HEADER = re.compile(RISK.pattern + r"\.?(?:\*\*|`)?[ \t]*$", re.M)
ASK = re.compile(r"\s*risk (high|normal|low|none)\s*", re.I)
DONE = re.compile(PRE + r"Phase: done\.?(?:\*\*|`)?[ \t]*$", re.M)
CLEAR = re.compile(PRE + r"Build done\.?(?:\*\*|`)?[ \t]*$", re.M)
SPEC = re.compile(r"[A-Za-z0-9._-]+")
OWN = re.compile(r"[A-Za-z0-9_-]{1,128}")
START = "\x00lane"
STARTS = re.compile(START + "([a-z-]*)")
INPUT = "\x00input"
TOOLS = re.compile(f"^.*(?:{START}[a-z-]*|{INPUT})$", re.M)
CODERS = ("stratum:st-build", "stratum:st-quick")
GATE_MARK = 'Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.'
OFFER = '"yes", or "yes, commit auto"'
TASK = re.compile(r"\s*/stratum:st(?:-full|-fast|-define)?[ \t]+\S.*?[ \t]"
                  r"((?:auto[ \t]+gates|commit[ \t]+auto)(?:[ \t]+(?:auto[ \t]+gates|commit[ \t]+auto))?)\s*", re.I)
LANE = re.compile(r"\s*/stratum:st(?:-full|-fast|-quick|-define|-design)?(?:\s|$)")
YES = ("yes", "yes, commit auto", "yes commit auto")
GRILL = ("auto gates", "commit auto", "auto gates commit auto", "commit auto auto gates")
FIELD = {"auto gates": "gates", "commit auto": "commit"}
BOTH = ("commit", "gates")
NOT_TYPED = ("<command-name>", "<local-command-stdout>", "<local-command-stderr>", "<local-command-caveat>")
WINDOW = 30  # ponytail: a stamp older than 30 s gives no grant, raise the window if a typed grant is lost
try:
    _spec = importlib.util.spec_from_file_location(
        "st_approve", os.path.join(os.path.dirname(os.path.realpath(__file__)), "st-approve.py"))
    _approve = importlib.util.module_from_spec(_spec)
    _spec.loader.exec_module(_approve)
    worker_session = _approve.worker_session
except Exception:
    worker_session = None


def norm(p):
    return " ".join(p.split()).lower().rstrip(".!")


def load(path):
    try:
        value = json.load(open(path, "rb"))
    except Exception:
        return None
    return value if isinstance(value, dict) else None


def typed(stamp, data, prompt):
    t = stamp.get("time") if stamp else None
    return not data.get("agent_id") and bool(stamp) and bool(data.get("session_id")) \
        and stamp.get("session") == data.get("session_id") \
        and stamp.get("sha256") == hashlib.sha256(prompt.encode("utf-8", "replace")).hexdigest() \
        and isinstance(t, (int, float)) and abs(time.time() - t) <= WINDOW


def lane_start(b):
    i = b.get("input")
    m = b.get("type") == "tool_use" and b.get("name") == "Skill" and isinstance(i, dict) \
        and isinstance(i.get("skill"), str) and NAME.match("/" + i["skill"])
    return m.group(1) if m and (m.group(1) in PHASES or m.group(1) == "design") else None


def lane_input(b):
    i = b.get("input")
    if lane_start(b):
        words = i.get("args")
    elif b.get("type") == "tool_use" and b.get("name") == "Agent" and isinstance(i, dict) \
            and i.get("subagent_type") in CODERS:
        words = i.get("prompt")
    else:
        return []
    said = isinstance(words, str) and HEADER.match(words.lstrip())
    return [f"Lane: {said[1]}, risk {said[2]}{INPUT}"] if said else []


def block_text(b):
    if b.get("type") == "text":
        return [b["text"]] if isinstance(b.get("text"), str) else []
    return lane_input(b) + ([START + lane_start(b)] if lane_start(b) else [])


def turn_text(path, pid, skip=None):
    texts = []
    mine = 0
    reply = skip is not None
    try:
        with open(path, "rb") as f:
            pos = end = f.seek(0, 2)
            rest = b""
            # ponytail: a turn past 16 MiB loses its oldest replies, raise the cap if real turns get that long
            while pos and end - pos < 16 << 20:
                n = min(1 << 16, pos)
                pos -= n
                f.seek(pos)
                lines = (f.read(n) + rest).split(b"\n")
                rest = lines.pop(0) if pos else b""
                for raw in reversed(lines):
                    try:
                        line = json.loads(raw)
                        kind, content = line.get("type"), line["message"]["content"]
                    except Exception:
                        continue
                    if line.get("isSidechain") is True:
                        continue
                    if kind == "user" and pid and line.get("promptId") == pid:
                        mine = len(texts)
                    if kind == "user" and pid and line.get("promptId") and line["promptId"] != pid:
                        return "\n".join(reversed(texts[:mine]))
                    if kind == "user" and line.get("isMeta") is not True and (isinstance(content, str) or (
                            isinstance(content, list) and any(not isinstance(b, dict) or b.get("type") != "tool_result"
                                                              for b in content))):
                        words = content if isinstance(content, str) else "".join(
                            b.get("text", "") for b in content if isinstance(b, dict) and b.get("type") == "text")
                        origin = line.get("origin")
                        if reply and (isinstance(origin, dict) and origin.get("kind") not in (None, "human")
                                      or words.lstrip().startswith(NOT_TYPED)):
                            continue
                        if skip is not None and not texts and words == skip:
                            skip = None
                            continue
                        return "\n".join(reversed(texts))
                    if kind == "assistant" and isinstance(content, list):
                        texts += [t for b in reversed(content) if isinstance(b, dict) for t in reversed(block_text(b))]
    except Exception:
        return ""
    return "\n".join(reversed(texts))


def folders(root):
    try:
        return [e.name for e in os.scandir(os.path.join(root, "specs"))
                if os.path.isfile(os.path.join(e.path, "spec.md"))]
    except OSError:
        return []


def save(path, state):
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".state-")
    with os.fdopen(fd, "w") as f:
        f.write(json.dumps(state, indent=2) + "\n")
    os.replace(tmp, path)


def root(d):
    while not os.path.isdir(os.path.join(d, ".stratum")) and not os.path.exists(os.path.join(d, ".git")) \
            and os.path.dirname(d) != d:
        d = os.path.dirname(d)
    return d


def gates_on(rec, state, sid):
    lane, phase = state.get("lane"), state.get("phase")
    return rec is not None and bool(sid) and rec.get("session") == sid and rec.get("gates") == "on" \
        and rec.get("lane") == lane and lane not in (None, "quick", "design") \
        and rec.get("feature") in (None, state.get("feature_directory")) and phase not in ("close", "done") \
        and state.get("session") in (None, sid)


def gates():
    d = root(os.getcwd())
    sid = os.environ.get("CLAUDE_CODE_SESSION_ID", "")
    state = load(os.path.join(d, ".stratum", "state.json"))
    on = OWN.fullmatch(sid) and state is not None and gates_on(load(os.path.join(d, ".stratum", "st-grant.json")),
                                                               state, sid)
    print("auto gates on" if on else "auto gates off")


def main():
    try:
        data = json.load(sys.stdin.buffer)
        event = data.get("hook_event_name")
        tool = data.get("tool_name")
        prompt = event == "UserPromptSubmit"
        m = None
        if prompt or tool == "Skill":
            m = NAME.match(data.get("prompt").lstrip() if prompt else "/" + (data.get("tool_input") or {}).get("skill"))
        if m and m.group(1) not in PHASES and not os.path.isfile(os.path.join(SKILLS, "st-" + m.group(1), "SKILL.md")):
            m = None
    except Exception:
        return
    d = root(data.get("cwd") or os.getcwd())
    sid = data.get("session_id")
    locked = True
    try:
        fcntl.flock(os.open(os.path.join(d, ".stratum"), os.O_RDONLY), fcntl.LOCK_EX)
    except (OSError, AttributeError):
        locked = not os.path.isdir(os.path.join(d, ".stratum"))
    grant_path = os.path.join(d, ".stratum", "st-grant.json")
    rec = load(grant_path)
    before = dict(rec) if rec is not None else None

    def live():
        return rec is not None and bool(sid) and rec.get("session") == sid and "on" in (rec.get("commit"),
                                                                                         rec.get("gates"))

    def stop(fields, by):
        hit = [f for f in fields if rec.get(f) == "on"] if live() else []
        for f in hit:
            rec[f] = "ended"
        if hit:
            rec["ended_by"] = by

    def bind(key, value, by):
        if live() and rec.get(key) is None:
            rec[key] = value
        elif live() and rec.get(key) != value:
            stop(BOTH, by)

    def keep():
        if rec is not None and rec != before:
            rec["time"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
            save(grant_path, rec)

    if not locked:
        stop(BOTH, "lock")
    stamp = None
    if (prompt or event == "SessionEnd") and isinstance(sid, str) and OWN.fullmatch(sid):
        own = os.path.join(d, ".stratum/typed", sid + ".json")
        stamp = load(own)
        try:
            os.remove(own)
        except OSError:
            pass
    if event in ("SessionEnd", "SessionStart"):
        if event == "SessionEnd" or data.get("source") in ("resume", "clear"):
            stop(BOTH, "session")
        keep()
        return
    path = os.path.join(d, ".stratum", "state.json")
    try:
        state = json.load(open(path, "rb"))
        old = state.get("phase")
        loaded = dict(state)
    except Exception:
        if prompt:
            stop(BOTH, "state")
        if not os.path.isdir(os.path.join(d, ".stratum")) and not os.path.isfile(os.path.join(d, ".git")):
            return
        state = None
    text = ""
    if not data.get("agent_id") and (event == "Stop" or tool == "Agent" or (tool == "Skill" and event == "PreToolUse")):
        text = turn_text(data.get("transcript_path"), data.get("prompt_id"))
        last = data.get("last_assistant_message")
        if event == "Stop" and isinstance(last, str) and not ("\n" + TOOLS.sub("", text).rstrip()).endswith(
                "\n" + last.rstrip()):
            text += "\n" + last
        if event == "PreToolUse":
            text = "\n".join([text] + lane_input({"type": "tool_use", "name": tool, "input": data.get("tool_input")}))
    ask = prompt and ASK.fullmatch(data["prompt"])
    found = RISK.findall(text)
    said = found[-1][0].lower() if found else None
    risk = [ask.group(1)] if ask else [r for _, r in found]
    done, clear = DONE.search(text.rpartition(START)[2]), CLEAR.search(text)
    if done:
        stop(BOTH, "done")
    if clear:
        stop(("commit",), "build")
    if state is None:
        keep()
        return
    if risk:
        state["risk"] = risk[-1].lower()
    if done:
        state["phase"] = "done"
    if clear:
        state["skill"] = ""
    old = state.get("phase")
    seen = state.get("define_before")
    if event == "PostToolUse" and old == "define" and isinstance(seen, list):
        found = [n for n in folders(d) if n not in seen and SPEC.fullmatch(n)]
        if found:
            state["feature_directory"] = "specs/" + max(found)
            del state["define_before"]
            bind("feature", state["feature_directory"], "feature")
    extra = []
    if prompt:
        p = data["prompt"]
        n = norm(p)
        valid = functools.cache(lambda: typed(stamp, data, p))
        reply = functools.cache(lambda: TOOLS.sub("", turn_text(data.get("transcript_path"), None, p)))
        gate = state.get("phase") == "inspect" or state.get("lane") == "fast" and state.get("phase") == "fast"
        if LANE.match(p) and live() and rec.get("prompt_id") != data.get("prompt_id"):
            stop(BOTH, "new run")
        if n not in YES and live() and valid() and (GATE_MARK in reply() or OFFER in reply() and gate):
            stop(BOTH, "refused")
        task = "\n" not in p and TASK.fullmatch(p)
        names, need, where = [], [], reply
        if task:
            names = [k for k in FIELD if k in norm(task.group(1))]
        elif n in YES[1:] and gate:
            names, need = ["commit auto"], [OFFER]
        elif n in GRILL and state.get("phase") == "define":
            names = [k for k in FIELD if k in n]
            need = [f'"{k}"' for k in names]
            where = lambda: next((s for s in reversed(reply().splitlines()) if "Last question: answer " in s), "")
        if names and locked and valid() and all(q in where() for q in need) and (task or state.get("session") in (None, sid)) \
                and worker_session is not None \
                and not worker_session(data.get("cwd") or d):
            feature = state.get("feature_directory") if n in YES or not task and "define_before" not in state \
                else None
            lane = None if task else state.get("lane")
            if not (live() and "ended" not in (rec.get("commit"), rec.get("gates"))
                    and (rec.get("feature") is None or feature is None or rec.get("feature") == feature)):
                rec = {"session": sid, "prompt_id": None, "feature": None, "lane": None, "commit": None,
                       "gates": None, "ended_by": None, "time": None}
            rec.update({FIELD[k]: "on" for k in names}, prompt_id=data.get("prompt_id"))
            rec["feature"] = rec.get("feature") or feature
            rec["lane"] = rec.get("lane") or lane
            extra.append(f"Stratum: grant written: {', '.join(names)}.")
    notes = []
    name = m and m.group(1)
    started = True
    if name in HELD and (old not in LABEL or old == "design" and not (
            name in PHASES and state.get("feature_directory"))):
        state.update(lane="none", skill="st-" + name, skill_session=sid)
        if old == "design":
            state["phase"] = None
    elif name == "design" and (prompt or said == "design" or not (old == "build" or (
            state.get("lane") == "none" and state.get("skill") and state.get("skill_session") == sid))):
        state.update(phase="design", lane="design")
        bind("lane", "design", "lane")
    elif name in PHASES and (name in ("define", "fast", "quick", "full") or state.get("feature_directory")
                             or name == "build" and state.get("lane") == "fast"):
        phase = name
        if phase != "full":
            state["phase"] = phase
            if phase == "close":
                stop(("commit",), "build")
        elif old in ("fast", "quick", "design"):
            state["phase"] = None
        if phase == "define":
            desc = data["prompt"].lstrip()[m.end():] if prompt else (data.get("tool_input") or {}).get("args")
            if isinstance(desc, str) and HEADER.sub("", desc.lstrip(), count=1).strip():
                state["define_before"] = sorted(folders(d))
            else:
                state.pop("define_before", None)
        if phase in ("fast", "quick"):
            state["lane"] = phase
            bind("lane", phase, "lane")
        elif phase in ("define", "full") or state.get("lane") in (None, "", "none", "design") \
                or state.get("lane") == "fast" and phase in ("plan", "inspect", "build"):
            state["lane"] = "full"
            bind("lane", "full", "lane")
        if phase in BEFORE and old not in (BEFORE[phase], phase):
            notes.append(f"Stratum: phase {phase} started out of order (was {old}, expected "
                         f"{BEFORE[phase]} or {phase}). Warn the user once in one line, then run.")
    elif tool == "Agent" and said == "quick" \
            and set(STARTS.findall(text[[*RISK.finditer(text)][-1].end():])) <= {"quick"}:
        if state.get("lane") != "quick":
            state.update(phase=None, lane="quick")
        bind("lane", "quick", "lane")
    else:
        started = False
    if state != loaded or started and not data.get("agent_id"):
        state["session"] = sid
        if rec is not None and rec.get("session") != sid and "on" in (rec.get("commit"), rec.get("gates")):
            rec.update({f: "ended" for f in BOTH if rec.get(f) == "on"}, ended_by="session")
    if state != loaded:
        save(path, state)
    keep()
    lane, phase = state.get("lane"), state.get("phase")
    label = None
    if phase in LABEL:
        label = LABEL[lane] if lane in ("fast", "quick") else LABEL[phase]
    elif name and name not in PHASES and name not in NO_LABEL:
        label = f"[st-{name}]"
    elif lane == "none" and state.get("skill") and state.get("skill_session") == sid:
        label = f"[{state['skill']}]"
    if prompt and label:
        notes.insert(0, f"Start your reply with {label}.")
    project = root(os.environ.get("CLAUDE_PROJECT_DIR") or d)
    mode = (load(os.path.join(project, ".stratum", "git-guard.json")) or {}).get("commit")
    if mode not in ("auto", "ask", "deny"):
        mode = os.environ.get("CLAUDE_PLUGIN_OPTION_COMMIT", "").strip()
    on = gates_on(rec, state, sid)
    if prompt and not data.get("agent_id") and on:
        extra.append("Stratum: auto gates on.")
    elif event == "PreToolUse" and started and not data.get("agent_id"):
        extra.append(f"Stratum: auto gates {'on' if on else 'off'}.")
    if prompt and mode == "auto":
        extra.append("Stratum: commit mode is auto.")
    notes += extra
    if notes:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": event, "additionalContext": " ".join(notes)}}))


if __name__ == "__main__":
    gates() if sys.argv[1:] == ["--gates"] else main()
