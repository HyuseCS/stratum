#!/usr/bin/env bash
width=${COLUMNS:-}
pid=$PPID
while [ -z "$width" ] && [ "${pid:-1}" -gt 1 ]; do
  tty=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
  case "$tty" in ''|'?') ;; *) width=$(stty size <"/dev/$tty" 2>/dev/null | cut -d' ' -f2); break ;; esac
  pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
done

ST_INPUT="$(cat)" ST_PLUGIN="$(cd "$(dirname "$0")/.." && pwd)" ST_WIDTH="$width" exec python3 - <<'PY'
import hashlib, json, os, re, shutil, signal, subprocess, tempfile, unicodedata

ARROW = ""
plugin = os.environ["ST_PLUGIN"]
raw = os.environ["ST_INPUT"]
try:
    data = json.loads(raw)
except ValueError:
    data = {}
cwd = data.get("workspace", {}).get("current_dir", "")
proj = data.get("workspace", {}).get("project_dir") or cwd
pdir = (proj or "").strip()
root = proj
while not os.path.isdir(f"{root}/.stratum") and not os.path.exists(f"{root}/.git") and os.path.dirname(root) != root:
    root = os.path.dirname(root)
if os.path.isdir(f"{root}/.stratum"):
    proj = root
config_dir = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")
try:
    plugins = json.load(open(os.path.join(config_dir, "settings.json"))).get("pluginConfigs") or {}
except (OSError, ValueError):
    plugins = {}
try:
    guard = json.load(open(f"{proj}/.stratum/git-guard.json"))
except (OSError, ValueError):
    guard = {}
mode = guard.get("commit") if isinstance(guard, dict) else None
if mode not in ("auto", "ask", "deny"):
    mode = next(((v.get("options") or {}).get("commit") for k, v in plugins.items()
          if k.split("@")[0] == "stratum" and isinstance(v, dict)), None)
if mode not in ("auto", "ask", "deny"):
    mode = "ask"
flag = os.path.join(config_dir, ".ponytail-active")
if pdir:
    p = os.path.normpath(pdir)
    if p.startswith("//"):
        p = p[1:]
    if pdir.endswith("/") and not p.endswith("/"):
        p += "/"
    flag = os.path.join(config_dir, "ponytail-modes", hashlib.sha256(p.encode()).hexdigest())
try:
    level = open(flag).read().strip()
except OSError:
    level = ""
level = level or "off"
try:
    common = subprocess.run(["git", "-C", data.get("cwd") or cwd, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                            capture_output=True, text=True, timeout=2).stdout.strip()
except (OSError, subprocess.TimeoutExpired):
    common = ""
folder = f"{os.path.dirname(common)}/.stratum/autonomous" if common else f"{proj}/.stratum/autonomous"
sid = data.get("session_id")
entry = f"{folder}/{sid}"
autonomous = (isinstance(sid, str) and bool(re.fullmatch(r"[A-Za-z0-9-]+", sid))
              and os.path.isdir(folder) and not os.path.islink(folder)
              and os.path.isfile(entry) and not os.path.islink(entry))



def merge(base, over):
    for k, v in over.items():
        base[k] = merge(base[k], v) if isinstance(v, dict) and isinstance(base.get(k), dict) else v
    return base


cfg = json.load(open(f"{plugin}/statusline/powerline.json"))
try:
    over = json.load(open(f"{proj}/.stratum/powerline.json"))
except (OSError, ValueError):
    over = {}
if isinstance(over, dict):
    merge(cfg, over)
themes = json.load(open(f"{plugin}/statusline/themes.json"))
theme = cfg.get("theme", "rose-pine")
custom = cfg.get("colors", {}).get("custom", {})
if theme == "custom":
    palette = {**themes["rose-pine"], **custom}
    cfg.setdefault("colors", {})["custom"] = palette
else:
    palette = {**themes.get(theme, themes["rose-pine"]), **custom}
shape = cfg.pop("shape", "arrow")
reserve = cfg.pop("reserve", 8)
logo = cfg.pop("logo", "\U000f0328")
show_weather = cfg.pop("weather", True)
cfg.setdefault("display", {}).update({"autoWrap": False, "colorCompatibility": "truecolor"})
cfg["style"] = "powerline"


def rgb(hex_color):
    h = hex_color.lstrip("#")
    return ";".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4))


line = ""
if shutil.which("bunx"):
    with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
        json.dump(cfg, f)
        f.flush()
        # ponytail: 2 s guess, a cold bunx download that needs more is killed on each refresh, so run `bunx @owloops/claude-powerline@1.30.3 --help` once by hand
        with subprocess.Popen(["bunx", "@owloops/claude-powerline@1.30.3", f"--config={f.name}"], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, start_new_session=True) as p:
            try:
                line = p.communicate(raw, timeout=2)[0]
            except subprocess.TimeoutExpired:
                os.killpg(p.pid, signal.SIGKILL)

segs = {}
for bg, fg, text in re.findall(r"\x1b\[48;2;([\d;]+)m\x1b\[38;2;([\d;]+)m([^\x1b]+)", line):
    text = text.strip()
    kind = {"✱": "model", "⎇": "git", "⧖": "time"}.get(text[:1])
    if kind:
        segs[kind] = {"bg": bg, "fg": fg, "text": text, "short": text}

label = palette.get("stratum", palette["model"])
folder = os.path.basename(cwd.rstrip("/")) or cwd
pt = palette.get("ponytail", palette["block"])
commit = palette.get("commit", {})
commit_bg = commit.get("bg", palette["git"]["bg"])
commit_fg = commit.get(mode, {"auto": palette["git"]["fg"], "ask": palette["contextWarning"]["bg"],
                              "deny": palette["contextCritical"]["bg"]}[mode])
segs["stratum"] = {"bg": rgb(label["bg"]), "fg": rgb(label["fg"]), "text": f"{logo} Stratum".strip(), "short": logo or "Stratum"}
if folder:
    home = os.path.expanduser("~")
    path = "~" + cwd[len(home):] if cwd == home or cwd.startswith(home + "/") else cwd
    segs["dir"] = {"bg": rgb(palette["directory"]["bg"]), "fg": rgb(palette["directory"]["fg"]), "text": path, "short": folder}
segs["ponytail"] = {"bg": rgb(pt["bg"]), "fg": rgb(pt["fg"]), "text": "Ponytail" if level == "full" else f"Ponytail {level}",
                    "short": "PT" if level == "full" else f"PT {level}"}
if autonomous:
    warn = palette["contextWarning"]
    segs["autonomous"] = {"bg": rgb(warn["bg"]), "fg": rgb(warn["fg"]), "text": "autonomous", "short": "auto"}
effort = (data.get("effort") or {}).get("level")
enabled = (data.get("thinking") or {}).get("enabled")
think = "off" if enabled is False else effort or ("on" if enabled else None)
if think and "model" in segs:
    segs["model"]["text"] = segs["model"]["short"] = f"{segs['model']['text']} {think}"
segs["commit"] = {"bg": rgb(commit_bg), "fg": rgb(commit_fg), "text": f"commit: {mode}", "short": mode}


SEPS = {"arrow": ("\ue0b0", "\ue0b2"), "slanted": ("\ue0bc", "\ue0ba")}
CAPS = {"rounded": ("\ue0b6", "\ue0b4"), "blocks": ("", "")}
if shape not in SEPS and shape not in CAPS and shape != "flat":
    shape = "arrow"


def fg(c):
    return f"\x1b[38;2;{c}m"


def bg(c):
    return f"\x1b[48;2;{c}m"


def render(row, right):
    if not row:
        return ""
    if shape == "flat":
        return " \x1b[2m│\x1b[22m ".join(f"{fg(segs[k]['fg'])}{segs[k]['text']}\x1b[0m" for k in row)
    if shape in CAPS:
        lcap, rcap = CAPS[shape]
        return " ".join(f"{fg(segs[k]['bg'])}{lcap}{bg(segs[k]['bg'])}{fg(segs[k]['fg'])} {segs[k]['text']} \x1b[0m"
                        f"{fg(segs[k]['bg'])}{rcap}\x1b[0m" for k in row)
    sep = SEPS[shape][1 if right else 0]
    out, prev = "", None
    if right:
        out += f"{fg(segs[row[0]]['bg'])}{sep}"
    for k in row:
        s = segs[k]
        if prev:
            out += f"{bg(prev)}{fg(s['bg'])}{sep}" if right else f"{bg(s['bg'])}{fg(prev)}{sep}"
        out += f"{bg(s['bg'])}{fg(s['fg'])} {s['text']} "
        prev = s["bg"]
    return out + "\x1b[0m" + ("" if right else f"{fg(prev)}{sep}\x1b[0m")


def cells(s):
    s = re.sub(r"\x1b\[[\d;]*m", "", s)
    return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)


try:
    limit = int(os.environ["ST_WIDTH"]) - int(reserve)
except ValueError:
    limit = 0
steps = [("dir", "short"), ("commit", "short"), ("ponytail", "short"), ("autonomous", "short"), ("time", "drop"), ("model", "drop"),
         ("stratum", "short"), ("stratum", "drop"), ("dir", "drop"), ("ponytail", "drop")]
for lkinds, rkinds in ((["stratum", "dir", "time"], ["git"]), (["model", "ponytail", "autonomous"], ["commit"])):
    left = [k for k in lkinds if k in segs]
    right = [k for k in rkinds if k in segs]
    for kind, action in steps:
        if limit <= 0 or cells(render(left, False)) + 1 + cells(render(right, True)) <= limit:
            break
        if kind in segs:
            segs[kind]["text"] = segs[kind]["short"]
            if action == "drop":
                left = [k for k in left if k != kind]
    lr, rr = render(left, False), render(right, True)
    if not lr and not rr:
        continue
    gap = limit - cells(lr) - cells(rr) if limit > 0 else 2
    print(lr + " " * max(gap, 1) + rr)


def short(n):
    for size, unit in ((1_000_000, "M"), (1_000, "k")):
        if n >= size:
            return f"{n / size:.1f}".removesuffix(".0") + unit
    return str(n)


try:
    weather = json.load(open(f"{proj}/.stratum/weather.json"))
except (OSError, ValueError):
    weather = {}
ctx = data.get("context_window") or {}
if show_weather and ctx.get("context_window_size") and ctx.get("used_percentage") is not None:
    forecast = [(25, "☀", "Clear"), (50, "☁", "Cloudy"), (75, "☂", "Showers"), (90, "☇", "Storm"),
                (float("inf"), "↯", "Compact soon")]
    band_colors = [palette["contextWarning"]["bg"], palette["git"]["fg"], palette["directory"]["fg"],
                   palette["model"]["fg"], palette["contextCritical"]["bg"]]
    pct, tokens, window = ctx["used_percentage"], ctx.get("total_input_tokens", 0), ctx["context_window_size"]
    i = next(n for n, f in enumerate(forecast) if pct < f[0])
    color, faint = rgb(band_colors[i]), rgb(palette["metrics"]["bg"])
    filled = min(20, round(pct / 100 * 20))
    word = f"{fg(color)}\x1b[1m{forecast[i][1]} {forecast[i][2]}\x1b[22m "
    bar = f"{fg(color)}{'━' * filled}{fg(faint)}{'─' * (20 - filled)} "
    left = f"{fg(rgb(palette['tmux']['fg']))}{short(tokens)}/{short(window)}"
    right = ""
    if weather.get("growth"):
        room = weather.get("compactAt", window) - tokens
        n = max(1, round(room / weather["growth"]))
        right = f"{fg(color)}{'compact now' if room <= 0 else f'about {n} turn' + ('' if n == 1 else 's') + ' left'}"
    for parts in ((word, bar, left, right), (word, "", left, right), (word, "", left, "")):
        lw, rw = cells("".join(parts[:3])), cells(parts[3])
        if limit <= 0 or lw + (rw and rw + 1) <= limit:
            break
    gap = (limit - lw - rw if limit > 0 else 2) if rw else 0
    print("".join(parts[:3]) + " " * max(gap, 1 if rw else 0) + parts[3] + "\x1b[0m")
PY
