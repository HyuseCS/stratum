import json
import os
import shutil
import subprocess
import sys
import tempfile

USAGE = "usage: st-rules.py show <folder> | check <folder> | add <folder> project|local [keep]"
SCRIPT = os.path.abspath(__file__)
PROJECT, LOCAL = ".claude/settings.json", ".claude/settings.local.json"
USER = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "settings.json")


def git(folder, *args, normal=None):
    r = subprocess.run(["git", "-C", folder, *args], env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
                       stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=10)
    if normal and r.returncode not in normal:
        sys.exit(f"git {' '.join(args)} failed")
    return r.stdout.removesuffix("\n") if r.returncode == 0 else ""


def load(path):
    try:
        with open(path, "rb") as fh:
            data = json.load(fh)
    except FileNotFoundError:
        return {}
    except (OSError, ValueError, RecursionError):
        return None
    return data if isinstance(data, dict) else None


def to_rules(kind, patterns):
    for pattern in patterns:
        yield kind, f"Bash({pattern})"
        if pattern.startswith("git "):
            yield kind, f"Bash(git -* {pattern[4:]})"


def wanted(folder, short, repo):
    ask = list(short["ask"])
    if repo:
        prefix = "refs/remotes/origin/"
        head = git(folder, "symbolic-ref", "-q", prefix + "HEAD", normal=(0, 1))
        branch = head.removeprefix(prefix)
        if branch != head and branch not in ("main", "master"):
            ask += [f"git push*{branch}", f"git push*{branch} *"]
        ask += [f"git push* {remote}{end}" for remote in git(folder, "remote", normal=(0,)).split()
                if remote != "origin" for end in ("", " -*")]
    return [*to_rules("deny", short["deny"]), *to_rules("ask", ask)]


def there(kind, rule, deny, ask):
    return rule in deny or (kind == "ask" and rule in ask)


def missing(rules, folder, main):
    lists = {"deny": [], "ask": []}
    for path in (os.path.join(folder, PROJECT), os.path.join(main, LOCAL), USER):
        perms = (load(path) or {}).get("permissions")
        for kind in lists:
            if isinstance(perms, dict) and isinstance(perms.get(kind), list):
                lists[kind] += perms[kind]
    return [r for r in rules if not there(*r, **lists)]


def quote(path):
    return "'" + path.replace("'", "'\"'\"'") + "'"


def line(lost, old, folder, top, main, rules, repo):
    said = ["Stratum git rules:"]
    if lost:
        said.append(f"{len(lost)} rules that stop a push to main, a force push or git add -A are missing here.")
    if old:
        said.append(f".stratum/git-guard.json has stricter old settings with no effect now: {', '.join(old)}.")
    command = "/stratum:st-update" if os.path.isdir(os.path.join(repo, ".stratum")) else "/stratum:st-init"
    if lost and not old and os.path.realpath(folder) != os.path.realpath(top) and not missing(rules, top, main):
        command = f"python3 {quote(SCRIPT)} add {quote(folder)} local"
    said.append(f"Tell the user this in your next reply, and that {command} solves it.")
    return " ".join(said)


def refuse(reason):
    print(f"skip: {reason}", file=sys.stderr)
    sys.exit(3)


def add(rules, base, fn):
    path = os.path.join(os.path.realpath(base), fn)
    if os.path.realpath(path) != path or path == os.path.realpath(USER):
        refuse(f"{fn} is a link or the user settings file: Stratum writes no rules there, add them by hand")
    data = load(path)
    if data is None:
        refuse(f"{fn} is not a JSON object")
    perms = data.setdefault("permissions", {})
    if not isinstance(perms, dict):
        refuse(f"permissions in {fn} is not an object")
    lists = {kind: perms.setdefault(kind, []) for kind in ("deny", "ask")}
    for kind in lists:
        if not isinstance(lists[kind], list):
            refuse(f"{kind} in {fn} is not a list")
    changed = False
    for kind, rule in sorted(rules, key=lambda r: r[0] != "deny"):
        if not there(kind, rule, **lists):
            lists[kind].append(rule)
            changed = True
    if not changed:
        print(f"same {fn}")
        return
    tmp = None
    try:
        if not os.path.isdir(os.path.dirname(path)):
            os.mkdir(os.path.dirname(path))
        fd, tmp = tempfile.mkstemp(suffix=".tmp", dir=os.path.dirname(path))
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
        if os.path.exists(path):
            shutil.copymode(path, tmp)
        else:
            os.chmod(tmp, 0o644)
        os.replace(tmp, path)
    except (OSError, ValueError) as e:
        if tmp and os.path.exists(tmp):
            os.remove(tmp)
        refuse(f"cannot write {fn}: {getattr(e, 'strerror', None) or e}")
    print(f"changed {fn}")


def run(cmd, folder, where=None, keep=None):
    folder = os.path.abspath(folder)
    repo = git(folder, "worktree", "list", "--porcelain").split("\n")[0].removeprefix("worktree ")
    top = git(folder, "rev-parse", "--show-toplevel")
    if top and not repo:
        sys.exit("git worktree list failed")
    top = top or folder
    main = repo if repo and os.path.exists(os.path.join(repo, ".git")) else top
    with open(os.path.join(os.path.dirname(SCRIPT), "..", "templates", "git-rules.json"), encoding="utf-8") as fh:
        short = json.load(fh)
    rules = wanted(folder, short, repo)
    values = load(os.path.join(main, ".stratum", "git-guard.json"))
    if values is None:
        sys.exit(".stratum/git-guard.json is not a JSON object or cannot be read")
    old = {key: values[key] for key in short["old"]
           if values.get(key) == "deny" or (values.get(key) == "ask" and key != "force_push")}
    if cmd == "add":
        if keep:
            rules += [r for key, kind in old.items() for r in to_rules(kind, short["old"][key])]
        add(rules, *((folder, PROJECT) if where == "project" else (main, LOCAL)))
        return
    lost = missing(rules, folder, main)
    if cmd == "show":
        for kind, rule in lost:
            print(f"{kind}\t{rule}")
        for key, value in old.items():
            print(f"old\t{key}={value}")
    elif repo and (lost or old):
        print(line(lost, old, folder, top, main, rules, repo))


args = sys.argv[1:]
if len(args) < 2 or [args[0], *args[2:]] not in (["show"], ["check"], ["add", "project"], ["add", "local"],
                                                 ["add", "project", "keep"], ["add", "local", "keep"]):
    print(USAGE, file=sys.stderr)
    sys.exit(2)
run(*args)
