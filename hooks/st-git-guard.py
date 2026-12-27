#!/usr/bin/env python3
import functools
import hashlib
import importlib.util
import json
import os
import re
import shlex
import subprocess
import sys

GIT_OPTS_WITH_VALUE = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--exec-path",
                       "--config-env"}
RANK = {None: 0, "ask": 1, "deny": 2}
GIT_WORD = re.compile(r"(?<![^\s;&|()\[\],`/$=])git(?![^\s;&|()\[\],`<>])")
UNQUOTE = str.maketrans("", "", "\\'\"")
PREFIX = ("command", "builtin", "exec")
LEAD = {"if", "then", "elif", "else", "do", "while", "until", "{", "!"}
# ponytail: env -S '<cmd>' is not split, so a git command inside it is not judged; split it if agents use it
WRAP = {"env": ("auCS", ("--argv0", "--unset", "--chdir", "--split-string")), "nice": ("n", ("--adjustment",)),
        "nohup": ("", ()), "time": ("fo", ("--format", "--output"))}
VALUES = {"commit": ("mFCct", ("--message", "--file", "--reuse-message", "--reedit-message", "--template",
                               "--author", "--date", "--trailer", "--fixup", "--squash", "--cleanup",
                               "--pathspec-from-file")),
          "checkout": ("bB", ("--orphan", "--conflict", "--pathspec-from-file")),
          "switch": ("cC", ("--orphan", "--conflict")),
          "push": ("o", ("--push-option", "--repo", "--receive-pack", "--exec", "--recurse-submodules")),
          "am": ("Cp", ("--patch-format", "--resolvemsg", "--directory", "--exclude", "--include", "--whitespace",
                        "--quoted-cr", "--empty"))}
NO_VERIFY = {"commit": re.compile(r"-[aeiopqsvz]*n"), "am": re.compile(r"-[3ckimqrsu]*n")}
TOKEN = re.compile(r"""[ \t]*(?:(\d*(?:<<-|<<<|<>|>\||[<>][<>&]?)|&>>?)|([;&|]+)|([()])"""
                   r"""|((?:[^\s;&|()<>'"\\]|\\.|'[^']*'|"(?:[^"\\]|\\.)*")+))""")
COMPOUND = {"{", "if", "then", "else", "elif", "do", "while", "until", "for", "case", "select", "function",
            "coproc"}
INERT = {"cat", "tee", "cd", "echo", "printf", "ls", "mkdir", "true", ":", "wc", "pwd"}
FORM_DENY = (r"Commit form denied: a commit with a heredoc, <<, a backtick, $( or a backslash line break cannot "
             r"be judged by the approve channel. Run it again as git commit -m 'subject' -m 'body': single quotes, "
             r"and no <<, backticks, $( or backslash line breaks anywhere, not even in the message. Write an "
             r"apostrophe as '\''.")
AGENT_DENY = ("Only the orchestrator stages and commits in this repo. Run no git add and no git commit. "
              "List the files you changed in your report: the orchestrator commits them.")
COMMON = ["rev-parse", "--path-format=absolute", "--git-common-dir"]
JOIN = re.compile(r"(?<!\\)((?:\\\\)*)\\\n")
QUOTED = re.compile(r"""\\.|'[^']*'|"((?:[^"\\]|\\.)*)\"""", re.S)
SUBJECT = re.compile(r"(feat|fix|refactor|docs|style|test|chore|spec|plan|sync)(\([A-Za-z0-9._-]+\))?: \S.*"
                     r"|Bump version to \d+\.\d+\.\d+")
MERGE = re.compile(r"Merge (branch|pull request|remote-tracking branch) .*|Revert \".*")
ATTRIBUTION = re.compile(r"(?im)^[^\w\n]*(co-authored-by:|generated (with|by) \[?(claude|anthropic)\b)")
CO_AUTHOR = re.compile(r"(?i)\s*co-authored-by\s*[:=]")
NO_AI = "the message has an AI attribution line (Co-Authored-By or Generated with)"
LOCAL = {"add", "commit", "reset", "checkout", "switch", "restore", "clean", "branch", "tag", "stash", "rm", "mv"}
PUSH_FORM = re.compile(r"git push (?:(?:-u )?origin |origin ([0-9a-f]+):refs/heads/)(\w[\w./@%+=,-]*)")
REF_READ = re.compile(r"HEAD|refs/[\w./-]*\w")
HIDE = {ord(c): 0x86 + i for i, c in enumerate(";&|()<>$`!")}
SHOW = {v: k for k, v in HIDE.items()}
GLUED = re.compile(r"(?:&&|[;|()]|&(?![&>]))(?=&?[<>])")
REDIRECT = re.compile(
    r"(?<![^ \t;&|()])(?!(?<=&)[<>]|\d\d+[<>]|\d+&>|\{)(?:[0-9](?=[<>])|([^\s;&|()<>]*))"
    r"(?:[<>]&[ \t]*[0-9-]|(?:&>>?|>>|>\||[<>])[ \t]*"
    r"((?:\\.|'[^']*'|\"(?:[^\"\\]|\\.)*\"|\$(?=\w)|\$\{\w+\}|[^\s;&|()<>$`!'\"\\])+))(?=[ \t;&|)]|$)")
UNREAD = re.compile(r"(?![<>]\()&?[<>]")
REMOTE_CUT = re.compile(r"\sremote(?:\s+(?:-v|--verbose))*\s*\d?&?[<>]")
OPENERS = ("`", "$(", "${", "$${", "<(", ">(")
SUBSTITUTION = re.compile(r"`|\$\(|\$\{[\s|]|[<>]\(")
MARK = re.compile("[$]\x9a(\\d+)\x9b")
HEREDOC_END = "\x9b"
BACKTICKS = re.compile(r"`((?:[^`\\]|\\.)*)`", re.S)
HEREDOC = re.compile(r"""<<(?P<dash>-?)[ \t]*(?:(?P<quote>['"]?)(?P<word>[\w.+-]+)(?P=quote)"""
                     r"""|\\(?P<escaped>[\w.+-]+))(?=[\s;&|()<>]|$)""")
ODD_ARRAY = re.compile(r"=\([^()]*(?:[;&|<>(]|\)[^\s;&|()<>{])")
SHELL_WORD = re.compile(r"\b(?:(?:ba|z|da|k|s|fi)?sh|eval|source)\b")
OTHER_BRANCH = 2
RUNS_LATER = re.compile(r"\(\s*\)|\b(?:for|foreach|select|while|until|repeat|function|trap|eval|alias)\b")
JUDGED_BY_FOLDER = re.compile(r"\b(?:pull|merge|cherry-pick|revert|am|add)\b")
FOLDER_MOVE = re.compile(r"\b(?:cd|pushd)\b")
BRANCH_MOVE = re.compile(r"\b(?:switch|checkout|symbolic-ref)\b")
BRACES = re.compile(r"(?<!\$)\{[^{}]*(?:,|\.\.|\{|\},).*\}")
PARENT = re.compile(r"(?<![\w.])\.\.(?![\w.])")
READ_ONLY_GIT = {"diff", "show", "status", "log", "rev-parse", "merge-base", "grep", "ls-files", "ls-tree", "cat-file",
                 "rev-list"}
NO_RUN = INERT | {"done", "fi", "}", "for", "grep", "head", "tail", "uniq", "cut", "tr", "jq", "sleep", "date",
                  "basename", "dirname", "stat", "diff"}
ZSH_COMMAND_ENDS = {"{", "]]", "fi", "done", "esac"}
PLAIN_NAME = re.compile(r"[\w./:[-]+")
PLAIN_GIT_NAME = re.compile(r"[a-z][a-z-]*")
PROGRAM_NAMES = (r"(?:PATH|path|ENV|IFS|VISUAL|\w*PAGER|\w*EDITOR|(?:LD|GIT|BASH)_\w*|functions|(?:READ)?NULLCMD"
                 r"|OPTIND|HISTCMD|S?RANDOM)")
PLAIN_ASSIGNMENT = re.compile(r"\w+\+?=")
SETS_PROGRAM_NAME = re.compile(rf"^for (?:\w+ )*?{PROGRAM_NAMES}(?: |$)"
                               rf"|(?:^|[ {{,]){PROGRAM_NAMES}\+?="
                               r"|(?:^| )(?=[\w{,.]*\})[\w{},.]*\+?=")
RUNS_VALUE = re.compile(r"\$[^\s\w${(]*~"
                        r"|\$[^\s\w${(]*\w*\["
                        r"|\$\{(?!#?\w+(?:\}|:?[-=+?]|[#%/^,]))"
                        r"|\{\w+\["
                        r"|\]\+?="
                        r"|^for (?:\w+ )*?(?:[A-Z_]{3,}|status)(?:\W|$)"
                        r"|^(?:\w+\+?=\S* )*(?:[A-Z_]{3,}|status)\+?="
                        r"|^printf (?!(?![-{])(?:[^$% ]|%[sbq%])*(?: |$))"
                        r"|^(?=git .*grep ).*(?:--op|-\w*O|[${])")
SCRATCH_WORD = r"[A-Za-z0-9._/=:@,+%-]+"
FORM = re.compile(rf"git -C ({SCRATCH_WORD}) ({'|'.join(sorted(LOCAL))})"
                  rf"(?: (?:{SCRATCH_WORD}|'[A-Za-z0-9._/=:@,+% -]+'))*")
try:
    _spec = importlib.util.spec_from_file_location(
        "st_approve", os.path.join(os.path.dirname(os.path.realpath(__file__)), "st-approve.py"))
    _approve = importlib.util.module_from_spec(_spec)
    _spec.loader.exec_module(_approve)
    unjudgeable, autonomous_live, worker_session, LOAD_ERROR = (_approve.unjudgeable, _approve.autonomous_live,
                                                                _approve.worker_session, "")
except Exception as e:
    unjudgeable, autonomous_live, worker_session, LOAD_ERROR = None, None, None, f"{type(e).__name__}: {e}"


def quote_in_substitution(content):
    depth, tick, i = 0, False, 0
    while i < len(content):
        c = content[i]
        if c == "\\":
            i += 1
        elif c == "`":
            tick = not tick
        elif content.startswith(("$(", "${"), i):
            depth += 1
            i += 1
        elif depth and c in "({":
            depth += 1
        elif depth and c in ")}":
            depth -= 1
        elif c in "'\"" and (depth or tick):
            return True
        i += 1
    return bool(depth or tick)


def segments(command, keep=False, dropped=None):
    def drop(m):
        target = (m[2] or "").translate(SHOW)
        if keep and GIT_WORD.search(target.translate(UNQUOTE)):
            return m[0]
        if target and dropped is not None:
            dropped.append(target)
        return (m[1] or "") + " "

    text = command.replace("\n", " ; ")
    if "$'" in command and "\\'" in command:
        raise ValueError("ANSI-C quoting $'...' that shlex cannot read")
    if any(q[1] is not None and quote_in_substitution(q[1]) for q in QUOTED.finditer(text)):
        raise ValueError("a quote inside a substitution in double quotes that shlex cannot read")
    pos, stop = 0, len(text.rstrip(" \t"))
    while "\n" in command and pos < stop:
        m = TOKEN.match(text, pos)
        if not m or m[4] and (m[4][0] == "#" or "`#" in m[4]):
            raise ValueError("a shell comment or an unreadable word in a multi-line command")
        pos = m.end()
    text = GLUED.sub(r"\g<0> ", QUOTED.sub(lambda m: m[0].translate(HIDE), text))
    text = re.sub(r"(?<=\})[ \t]+(?=&?[<>])", "", text)
    text = REDIRECT.sub(drop, text)
    lex = shlex.shlex(text, posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    lex.commenters = ""
    seg = []
    for tok in lex:
        if tok and set(tok) <= set("&|;()"):
            if seg:
                yield seg
            seg = []
        else:
            seg.append(tok.translate(SHOW))
    if seg:
        yield seg


def parse_git(seg):
    if os.path.basename(seg[0]) != "git":
        return None
    i = 1
    elsewhere = False
    cdir, conf = [], []
    while i < len(seg) and seg[i].startswith("-"):
        if seg[i].startswith(("--git-dir", "--work-tree")):
            elsewhere = True
        if seg[i] in GIT_OPTS_WITH_VALUE and i + 1 < len(seg):
            if seg[i] == "-C":
                cdir.append(seg[i + 1])
            if seg[i] in ("-c", "--config-env"):
                conf.append(seg[i + 1].split("=", 1)[0].lower())
            i += 2
        else:
            if seg[i].startswith("-C") and len(seg[i]) > 2:
                cdir.append(seg[i][2:])
            if seg[i].startswith("--config-env="):
                conf.append(seg[i][13:].split("=", 1)[0].lower())
            if seg[i].startswith("-c") and len(seg[i]) > 2:
                conf.append(seg[i][2:].split("=", 1)[0].lower())
            i += 1
    if i >= len(seg):
        return None
    return seg[i], seg[i + 1:], os.path.join(*cdir) if cdir else "", elsewhere, conf


def short_has(args, letter):
    return any(a.startswith("-") and not a.startswith("--") and letter in a[1:] for a in args)


def abbrev(word, flag):
    name = word.split("=", 1)[0]
    return len(name) >= 3 and flag.startswith(name)


def opts(args, short="", longs=(), stop=False):
    i = 0
    while i < len(args) and args[i] != "--":
        a = args[i]
        i += 1
        if a.startswith("--"):
            i += "=" not in a and any(abbrev(a, f) for f in longs)
            yield i, a, True
        elif a.startswith("-"):
            k = next((k for k, c in enumerate(a[1:], 1) if c in short), len(a))
            i += k == len(a) - 1
            yield i, a[:k + 1], True
        elif stop:
            return
        else:
            yield i, a, False
    if not stop:
        for a in args[i + 1:]:
            yield i, a, False


def config_writes(args):
    if args[:1] in (["get"], ["list"]):
        return False
    flags = list(opts(args, "f", ("--file", "--blob", "--type", "--default"), stop=True))
    rest = args[flags[-1][0] if flags else 0:]
    return len(rest) > 1 or rest in (["set"], ["unset"], ["rename-section"], ["remove-section"], ["edit"]) or any(
        not o.startswith("--") and "e" in o or any(abbrev(o, f) for f in (
            "--unset", "--unset-all", "--add", "--replace-all", "--rename-section", "--remove-section", "--edit"))
        for _, o, _ in flags)


def message_deny(problem):
    if problem == NO_AI:
        return "deny", (f"Commit message denied: {problem}. Remove the Co-Authored-By or Generated line "
                        "and run it again.")
    return "deny", (f"Commit message denied: {problem}. Run it again as git commit -m 'type(scope): subject' "
                    "-m 'why' (standard: agents/st-git.md step 6 in the Stratum plugin).")


def message_problem(args, standard):
    msgs, trailers, squash, it = [], [], False, iter(args)
    for a in it:
        if a == "--":
            break
        squash = squash or a.startswith(("--squash", "--fixup"))
        name, eq, value = a.partition("=")
        short = re.fullmatch(r"-[aeinopqsvz]*m(.*)", a, re.S)
        if short:
            msgs.append(short[1] or next(it, ""))
        elif len(name) >= 3 and "--message".startswith(name):
            msgs.append(value if eq else next(it, ""))
        elif len(name) >= 4 and "--trailer".startswith(name):
            trailers.append(value if eq else next(it, ""))
    # ponytail: a literal " ; " or "\n" reads as a line break git does not store, upgrade if it denies a real message
    msgs = [m.replace(" ; ", "\n").replace("\\n", "\n") for m in msgs]
    if any(ATTRIBUTION.search(m) for m in msgs) or any(CO_AUTHOR.match(t) or ATTRIBUTION.search(t)
                                                        for t in trailers):
        return NO_AI
    if not msgs or squash or not standard:
        return ""
    subject = msgs[0].split("\n", 1)[0]
    if MERGE.fullmatch(subject):
        return ""
    if not SUBJECT.fullmatch(subject):
        return f"the subject {subject!r} is not type(scope): what, with a lower case type from feat, fix, " \
               "refactor, docs, style, test, chore, spec, plan, sync"
    if len(subject) > 72:
        return f"the subject is {len(subject)} characters, the limit is 72"
    if subject.endswith("."):
        return "the subject ends with a period"
    return ""


def git(args, cwd):
    try:
        return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True,
                              timeout=5).stdout.rstrip("\n")
    except Exception:
        return ""


@functools.cache
def staged_summary(cwd):
    ns = git(["-c", "core.fsmonitor=false", "diff", "--cached", "--name-status"], cwd)
    if not ns:
        return "Nothing is staged yet. Files that this command adds are not listed."
    groups = {}
    for line in ns.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        path = parts[-1]
        top = path.split("/", 1)[0] + "/" if "/" in path else "(root)"
        groups.setdefault(top, []).append(f"  {parts[0][0]} {path}")
    out = ["Staged files:"]
    for top in sorted(groups):
        out.append(f" {top}")
        out.extend(groups[top])
    stat = git(["-c", "core.fsmonitor=false", "diff", "--cached", "--stat"], cwd).splitlines()
    if stat:
        out.append(stat[-1].strip())
    return "\n".join(out)


def resolve(base, target, fix=os.path.realpath):
    if base is None or not target or target.startswith("-") or any(c in target for c in "$`*?["):
        return None
    return fix(os.path.join(base, os.path.expanduser(target)))


def scratchpad(session):
    if not isinstance(session, str) or not session:
        return None
    # ponytail: scratchpad path follows Claude Code 2.1.337, a new naming turns the rule off, update the path when it moves
    root = os.path.realpath(os.environ.get("CLAUDE_CODE_TMPDIR") or os.environ.get("TMPDIR") or "/tmp")
    q = str(int.from_bytes(hashlib.sha256(session.lower().encode()).digest()[:8], "big") % 10**12).zfill(12)
    scratch = os.path.join(root, f"claude-{os.getuid()}", "s", q, "scratchpad")
    if os.path.isdir(scratch) and os.path.realpath(scratch) == scratch and os.stat(scratch).st_uid == os.getuid():
        return scratch
    return None


def covered(d, scratch):
    if d is None:
        return False
    paths = [git(["rev-parse", "--show-toplevel"], d),
             git(["rev-parse", "--path-format=absolute", "--git-common-dir"], d)]
    return all(paths) and all(os.path.commonpath([os.path.realpath(p), scratch]) == scratch for p in paths)


def scratch_lift(command, cwd, session):
    try:
        m = FORM.fullmatch(command)
        if not m or any(k.startswith("GIT_") for k in os.environ) or not isinstance(cwd, str) or not cwd:
            return False
        scratch = scratchpad(session)
        p = m[1]
        parts = p.split("/")
        if scratch is None or not p.startswith("/") or "//" in p or "." in parts or ".." in parts:
            return False
        top = git(["rev-parse", "--show-toplevel"], p)
        if not top or not p == os.path.realpath(p) == os.path.realpath(top):
            return False
        gd = p + "/.git"
        if git(["rev-parse", "--absolute-git-dir"], p) != gd \
                or git(["rev-parse", "--path-format=absolute", "--git-common-dir"], p) != gd \
                or not os.path.isdir(gd) or os.path.islink(gd):
            return False
        errors = []
        for base, dirs, files in os.walk(gd, onerror=errors.append, followlinks=False):
            if any(os.path.islink(os.path.join(base, n)) for n in dirs + files):
                return False
        return not errors and covered(resolve(cwd, p), scratch)
    except Exception:
        return False


def stratum_dir(cwd):
    d = cwd
    while not os.path.isdir(os.path.join(d, ".stratum")) and not os.path.exists(os.path.join(d, ".git")) \
            and os.path.dirname(d) != d:
        d = os.path.dirname(d)
    return os.path.join(d, ".stratum")


def guard_file(stratum, name="git-guard.json"):
    try:
        value = json.load(open(os.path.join(stratum, name)))
    except (OSError, ValueError):
        value = {}
    return value if isinstance(value, dict) else {}


def granted(gitdir, session):
    project = os.environ.get("CLAUDE_PROJECT_DIR") or gitdir
    stratum = stratum_dir(project)
    record, state = guard_file(stratum, "st-grant.json"), guard_file(stratum, "state.json")
    if not isinstance(session, str) or not session or record.get("commit") != "on" or not state:
        return False
    if record.get("session") != session or state.get("session") not in (None, session):
        return False
    if record.get("feature") is not None and state.get("feature_directory") != record.get("feature"):
        return False
    if state.get("phase") in ("close", "done"):
        return False
    if record.get("lane") != state.get("lane") or record.get("lane") in (None, "quick", "design"):
        return False
    common = [git(["rev-parse", "--path-format=absolute", "--git-common-dir"], d) for d in (gitdir, project)]
    if not all(common) or os.path.realpath(common[0]) != os.path.realpath(common[1]):
        return False
    head = git(["symbolic-ref", "HEAD"], gitdir)
    default = git(["symbolic-ref", "refs/remotes/origin/HEAD"], gitdir).removeprefix("refs/remotes/origin/")
    return head.startswith("refs/heads/") and head not in ("refs/heads/main", "refs/heads/master",
                                                           f"refs/heads/{default}")


GUARD = {}


def mode(key):
    value = GUARD.get(key)
    if value not in ("auto", "ask", "deny"):
        value = os.environ.get(f"CLAUDE_PLUGIN_OPTION_{key.upper()}", "").strip()
    return value if value in ("auto", "ask", "deny") else "ask"


def destructive(key, reason):
    m = mode(key)
    if m == "auto":
        return None, ""
    return m, f"DESTRUCTIVE ({key}: {m}): {reason}"


def push_auto(folder):
    paths = git(["rev-parse", "--path-format=absolute", "--show-toplevel", "--absolute-git-dir", "--git-common-dir"],
                folder).split("\n")
    places = [stratum_dir(folder)]
    if len(paths) == 3:
        top, own, common = paths
        places.append(os.path.join(top, ".stratum"))
        if own != common:
            places.append(os.path.join(os.path.dirname(common), ".stratum"))
    for place in places:
        path = os.path.join(place, "git-guard.json")
        try:
            with open(path) as f:
                value = json.load(f)
        except FileNotFoundError:
            if os.path.islink(path):
                return False
            continue
        except Exception:
            return False
        if not isinstance(value, dict):
            return False
        if "push" in value:
            return value["push"] == "auto"
        break
    return len(paths) == 3 and os.environ.get("CLAUDE_PLUGIN_OPTION_PUSH") == "auto"


def plain_push_config(b, gitdir):
    try:
        conf = subprocess.run(["git", "config", "-z", "--list"], cwd=gitdir, capture_output=True, text=True,
                              timeout=5)
    except Exception:
        return False
    if conf.returncode:
        return False
    for entry in conf.stdout.split("\0"):
        key, eq, value = entry.partition("\n")
        off = ("false", "no", "off", "0", "")
        if key in ("remote.origin.push", "remote.origin.receivepack", "core.sshcommand") \
                or key == f"branch.{b}.merge" and value != f"refs/heads/{b}" \
                or key == "push.followtags" and not (eq and value.lower() in off) \
                or key in ("push.recursesubmodules", "submodule.recurse") \
                and not (eq and value.lower() in off + ("check",)):
            return False
    return True


def commit_in_branch(sha, b, gitdir):
    try:
        refs = subprocess.run(["git", "for-each-ref", "--format=%(refname)"], cwd=gitdir, capture_output=True,
                              timeout=5)
    except Exception:
        return False
    return not refs.returncode and not refs.stderr and sha.encode() not in refs.stdout \
        and git(["merge-base", sha, f"refs/heads/{b}"], gitdir) == sha


def user_push(command, gitdir, elsewhere, agent):
    form = PUSH_FORM.fullmatch(command)
    if not form or not push_auto(gitdir):
        return False
    sha, b = form.groups()
    default = git(["symbolic-ref", "refs/remotes/origin/HEAD"], gitdir)
    project = os.environ.get("CLAUDE_PROJECT_DIR")
    return git(["symbolic-ref", "HEAD"], gitdir) == f"refs/heads/{b}" \
        and git(["show-ref", "--verify", f"refs/heads/{b}"], gitdir) != "" \
        and not b.startswith(("refs/", "heads/", "tags/", "remotes/")) \
        and b != "main" \
        and b != "master" \
        and default != f"refs/remotes/origin/{b}" \
        and default.startswith("refs/remotes/origin/") \
        and not agent \
        and plain_push_config(b, gitdir) \
        and not elsewhere \
        and bool(project) and git(COMMON, gitdir) == git(COMMON, project) != "" \
        and worker_session is not None and not worker_session(gitdir) \
        and (not sha or commit_in_branch(sha, b, gitdir))


def own_push(command, args, gitdir):
    b, pane, form = GUARD.get("branch"), GUARD.get("pane"), PUSH_FORM.fullmatch(command)
    project = os.environ.get("CLAUDE_PROJECT_DIR")
    if GUARD.get("push") != "auto" or not isinstance(b, str) or not b or autonomous_live is None or not project \
            or not pane or pane != os.environ.get("HERDR_PANE_ID") or args not in (["origin", b], ["-u", "origin", b]) \
            and not (form and form[2] == b and commit_in_branch(form[1], b, gitdir)):
        return False
    if not plain_push_config(b, gitdir):
        return False
    try:
        url = subprocess.run(["git", "remote", "get-url", "--push", "--all", "origin"], cwd=gitdir,
                             capture_output=True, timeout=5)
    except Exception:
        return False
    if url.returncode or hashlib.sha256(url.stdout).hexdigest() != GUARD.get("url"):
        return False
    paths = git(["rev-parse", "--path-format=absolute", "--git-common-dir", "--show-toplevel", "--absolute-git-dir"],
                gitdir).split("\n")
    if len(paths) != 3 or not all(paths):
        return False
    common, top, own = (os.path.realpath(p) for p in paths)
    main = git(["symbolic-ref", "--short", "HEAD"], os.path.dirname(common))
    return bool(main) and b not in ("main", "master", main) and top == os.path.realpath(project) \
        and os.path.commonpath([own, top]) != top \
        and os.path.realpath(stratum_dir(gitdir)) == os.path.join(top, ".stratum") and autonomous_live(top)


def judge(sub, args, gitdir, elsewhere=False, conf=(), target=None, bare=False, cwd=None, session=None,
          command="", agent=True, ref_write=False):
    words = list(opts(args, *VALUES.get(sub, ("", ()))))
    flags = [o for _, o, flag in words if flag]
    if "--no-verify" in args or "core.hookspath" in conf or any(abbrev(o, "--no-verify") for o in flags) \
            or sub in NO_VERIFY and any(NO_VERIFY[sub].match(o) for o in flags):
        return "deny", "--no-verify and -c core.hooksPath are blocked: hooks must run."
    if sub == "config":
        return ("deny", "git config writes are blocked: change git config yourself.") \
            if config_writes(args) else (None, "")
    if sub == "add":
        if "--all" in args or "." in args or short_has(args, "A"):
            return "deny", "git add -A / --all / . is blocked: stage exact paths."
        return None, ""
    if sub == "commit":
        problem = message_problem(args, bool(target) and os.path.exists(
            os.path.join(stratum_dir(os.path.realpath(target)), "commit-standard")))
        if problem:
            return message_deny(problem)
        m = mode("commit")
        amend = "--amend" in args
        trailer = any(c.startswith("trailer.") for c in conf)
        if not amend and not elsewhere and not trailer and (m == "auto" or m == "ask" and granted(gitdir, session)):
            return None, ""
        decision = "deny" if m == "deny" else "ask"
        head = f"git commit (commit: {m})" + (" with --amend rewrites the last commit" if amend else "") \
            + (" may target another folder or branch" if elsewhere else "") \
            + (" sets -c trailer.*, which can add a trailer the guard cannot read" if trailer else "")
        return decision, head + "\n" + staged_summary(gitdir)
    if sub == "push":
        if short_has(args, "d") or any(a.startswith(":") for a in args) \
                or any(abbrev(o, f) for o in flags for f in ("--delete", "--mirror", "--prune")):
            return "deny", "Deleting a remote branch is blocked: the user deletes remote branches."
        if short_has(args, "f") or any(a.startswith("+") for _, a, flag in words if not flag) \
                or any(abbrev(o, f) for o in flags
                                               for f in ("--force", "--force-with-lease", "--force-if-includes")):
            return destructive("force_push", "force push can overwrite remote history.")
        if bare and not elsewhere and own_push(command, args, gitdir) or user_push(command, gitdir, elsewhere, agent):
            return None, ""
        return "ask", "git push sends commits to the remote."
    if sub == "reset" and "--hard" in args:
        return destructive("reset_hard", "git reset --hard discards uncommitted changes.")
    if sub == "clean" and ("--force" in args or short_has(args, "f")):
        return destructive("clean", "git clean -f deletes untracked files.")
    if sub in ("checkout", "restore") and "." in args:
        return destructive("discard", f"git {sub} . discards working tree changes.")
    if sub in ("checkout", "switch") and any(abbrev(o, "--force") or sub == "switch" and abbrev(o, "--discard-changes")
                                             or not o.startswith("--") and "f" in o for o in flags):
        return destructive("discard", f"git {sub} --force discards working tree changes.")
    if sub == "branch" and (short_has(args, "D") or short_has(args, "d") or "--delete" in args):
        return destructive("branch_delete", "deleting a local branch needs the user's OK.")
    if sub == "update-ref" or sub == "branch" and ("--force" in args or any(short_has(args, c) for c in "fMC")) \
            or sub in ("fetch", "pull") and any(":" in a for a in [a for a in args if not a.startswith("-")][1:]):
        return "ask", f"git {sub} moves a local branch without a commit."
    if sub == "worktree" and (op := next((a for a in args if a in ("remove", "prune")), "")):
        return destructive(f"worktree_{op}", f"git worktree {op} deletes a worktree; it needs the user's OK.")
    if sub in ("merge", "pull", "cherry-pick", "revert", "am") and elsewhere:
        return "ask", f"git {sub} may target another folder or branch."
    if sub == "rebase":
        return "ask", "git rebase rewrites history."
    auto = (sub == "remote" or ref_write) and any(
        push_auto(d) for d in {cwd, gitdir, os.environ.get("CLAUDE_PROJECT_DIR")} if d)
    if ref_write and auto and worker_session is not None and not worker_session(cwd or gitdir):
        return "ask", "A git symbolic-ref change asks while push is auto."
    if sub == "remote":
        worker = worker_session is None or worker_session(gitdir) or bool(cwd) and worker_session(cwd)
        first = next((a for a in args if a not in ("-v", "--verbose")), "show")
        if (auto or worker) and first not in ("show", "get-url") or worker and REMOTE_CUT.search(command):
            return "ask", f"A git remote change asks {'in a worker session' if worker else 'while push is auto'}."
    if any(c.startswith("alias.") for c in conf):
        return "ask", "git -c alias.* defines a command the guard cannot read."
    return None, ""


def heredocs(line):
    toks, pos, stop = [], 0, len(line.rstrip(" \t"))
    while pos < stop:
        m = TOKEN.match(line, pos)
        if not m or m[3] or m[4] and any(s in m[4] for s in ("`", "${", "$'")):
            return None
        if m[4] and m[4][0] == "#":
            break
        toks.append(m)
        pos = m.end()
    docs, seg, runs = [], [], False
    for m in toks + [None]:
        if m and not m[2]:
            seg.append(m)
            continue
        words, tags, it = [], [], iter(seg)
        for t in it:
            if t[1]:
                target = next(it, None)
                if not target or not target[4]:
                    return None
                if t[1].lstrip("0123456789") in ("<<", "<<-"):
                    tags.append((target[4], t[1].endswith("-")))
            else:
                words.append(t[4])
        if any(w in COMPOUND for w in words):
            return None
        i = 0
        while i < len(words) and (words[i] in PREFIX or "=" in words[i] and not words[i].startswith("-")):
            i += 1
        runs = runs or i < len(words) and words[i] not in INERT or any("=" in w for w in words[:i])
        reader = words[i:] and os.path.basename(words[i]) in ("cat", "tee") and not (m and "|" in m[2]) \
            and all(w in ("-a", "--append", "-") or not w.startswith("-") for w in words[i + 1:])
        for word, dash in tags:
            quoted = re.fullmatch(r"'[^']*'|\"[^\"\\]*\"", word)
            if not quoted and any(c in word for c in "'\"\\"):
                return None
            docs.append((word[1:-1] if quoted else word, dash, bool(quoted), bool(reader and quoted)))
        seg = []
    return docs, runs


def body_end(lines, start, tag, dash, quoted):
    for j in range(start, len(lines)):
        if lines[j] == tag or dash and lines[j].lstrip("\t") == tag:
            return j
        if not quoted and lines[j].endswith("\\"):
            break
    return len(lines)


def cut(s, i, depth, subs, quoted=False):
    if depth >= 40 or s.startswith("$${", i):
        raise ValueError("more than 40 levels, or $${")
    if s.startswith("${", i):
        if s.startswith(("${ ", "${\t", "${\n", "${|"), i):
            raise ValueError("a command in braces")
        text, end = inside(s, i + 2, "}", depth + 1, subs, quoted)
        if "<<" in s[i:end] or not s.startswith("}" * len(re.findall(r"(?<!\$)\{", text)), end):
            raise ValueError("a heredoc or an open brace in ${}")
        return "${" + text, end
    if s.startswith(("$((", "(("), i):
        first = len(subs)
        text, end = inside(s, s.index("((", i) + 2, "))", depth + 1, subs, quoted)
        if "<<" in s[i:end] or GIT_WORD.search(MARK.sub(" ", text).translate(UNQUOTE)):
            raise ValueError("<< or git in arithmetic")
        return "$[" + "".join(f"$\x9a{n}\x9b" for n in range(first, len(subs))) + "]", end
    if s[i] == "`":
        m = BACKTICKS.match(s, i)
        if not m or quoted not in (False, '"') and '\\"' in m[1]:
            raise ValueError("an open backtick, or an escaped quote in it")
        body = re.sub(r'\\([\\$`"])' if quoted else r"\\([\\$`])", r"\1", m[1])
        part, end = scan(body, 0, depth + 1)[0], m.end()
    else:
        part, end = scan(s, i + 2, depth + 1, ")")
    subs.append(part)
    return f"$\x9a{len(subs) - 1}\x9b", end


def inside(s, i, stop, depth, subs, quoted=True):
    out, level = [], 0
    while level or not s.startswith(stop, i):
        piece, end = s[i:i + 1], i + 1
        if s.startswith(OPENERS[:4] if quoted else OPENERS, i):
            piece, end = cut(s, i, depth, subs, quoted and stop)
        elif piece == "\\" or s.startswith("$$", i):
            end = i + 2
            piece = s[i:end]
        elif piece in ("'", '"') and stop in ("}", "))"):
            if quoted or stop == "))":
                raise ValueError("a quote in ${} or arithmetic")
            if piece == "'":
                end = s.index("'", end) + 1
                piece = s[i:end]
            else:
                text, end = inside(s, end, '"', depth, subs)
                piece += text
        elif piece in ("(", ")") and stop == "))":
            level += 1 if piece == "(" else -1
        if piece in ("", "\\\n") or level < 0:
            raise ValueError("an open quote or substitution, or a line join")
        out.append(piece)
        i = end
    return "".join(out) + stop, i + len(stop)


def scan(s, i=0, depth=0, close=""):
    first, out, subs, docs, waiting = i, [], [], [], []
    level, square, fresh = 0, 0, True
    while i < len(s) and (level or s[i] != close):
        piece, end, word_start, fresh = s[i], i + 1, fresh, False
        if s.startswith("\\\n", i):
            if s[i - 1:i].strip(" \t\n;&|"):
                raise ValueError("a line join in a word")
            piece, end, fresh = "", i + 2, word_start
        elif piece == "\\" or s.startswith("$$", i) and s[i + 2:i + 3] != "{":
            end = i + 2
            piece = s[i:end]
        elif piece == "'":
            end = s.index("'", end) + 1
            piece = s[i:end]
        elif piece == '"':
            text, end = inside(s, end, '"', depth, subs)
            piece += text
        elif s.startswith("((", i):
            text, end = cut(s, i, depth, subs)
            piece, fresh = " let " + text, True
        elif s.startswith(OPENERS, i):
            piece, end = cut(s, i, depth, subs)
        elif piece == "#" and word_start:
            if level or square or s[i - 1:i] == ")":
                raise ValueError("a # that can be a part of a word")
            piece, end, fresh = "", re.compile(".*").match(s, i).end(), True
        elif s.startswith("<<<", i):
            piece, end = "<<<", i + 3
        elif s.startswith("<<", i):
            m = HEREDOC.match(s, i)
            if not m or level or square or s[i - 1:i].isdigit() or s[i - 1:i] == "}":
                raise ValueError("a heredoc that the scanner cannot read")
            waiting.append(m)
            piece, end, fresh = " ", m.end(), True
        elif piece == "\n":
            fresh = True
            for m in waiting:
                word = "\t*" * bool(m["dash"]) + re.escape(m["word"] or m["escaped"])
                last = re.compile(rf"^{word}(.*\).*)?$", re.M).search(s, end)
                if not last or last[1] or level:
                    raise ValueError("a heredoc end that the scanner cannot read")
                docs.append(s[end:last.start()])
                if not m["quote"] and not m["escaped"]:
                    text = inside(docs[-1] + HEREDOC_END, 0, HEREDOC_END, depth, subs)[0]
                    docs[-1] = re.sub(r"\\([\\$`])", r"\1", docs[-1])
                    piece += ': "' + text[:-1].replace('"', "") + '"\n'
                end = min(last.end() + 1, len(s))
            waiting = []
        else:
            if word_start and depth and re.match(r"case\s", s[i:i + 5]):
                raise ValueError("case in a substitution")
            level = max(0, level + (piece == "(") - (piece == ")"))
            square = max(0, square + (piece == "[") - (piece == "]"))
            fresh = piece in " \t;&|()<>"
        out.append(piece)
        i = end
    if waiting or s[i:i + 1] != close:
        raise ValueError("an open substitution or heredoc")
    text = "".join(out)
    if ODD_ARRAY.search(QUOTED.sub("a", text)):
        raise ValueError("an array that bash reads in another way")
    targets = []
    commands = list(segments(text, dropped=targets))
    return (s[first:i], commands + [[":", *targets, ""]], subs, docs), i + len(close)


def names_git(text):
    text += " " + JOIN.sub(r"\1", text.replace(" ; ", "\n"))
    return re.search(r"(?:(?<![.-])|\$\{[^{}]*-)git(?![\w.:/-])", text + " " + text.translate(UNQUOTE))


def proven(part):
    git_text = can_run = False
    parts = [part]
    for _, commands, subs, docs in parts:
        parts += subs
        # ponytail: a heredoc that writes a git hook or git config is only text here, refuse the proof if agents write one
        git_text = git_text or any(map(names_git, docs))
        for seg in commands:
            words = seg[next((n for n, w in enumerate(seg) if w not in LEAD), len(seg)):]
            line = " ".join(re.sub(r"\s", "_", w) for w in words)
            if any(w in ZSH_COMMAND_ENDS for w in words[:-1]):
                return False
            if any(w.count("}") > w.count("{") for w in words[:-1]):
                return False
            if SETS_PROGRAM_NAME.search(line):
                return False
            args = words
            if words[:1] == ["git"]:
                args = words[3:] if words[1:2] == ["-C"] else words[1:]
                if not args or any(map(BRACES.search, words)):
                    return False
                if args[0] not in READ_ONLY_GIT and args[:2] != ["worktree", "list"]:
                    if not PLAIN_GIT_NAME.fullmatch(args[0]):
                        return False
                    if any(re.search(r"[$`]|^-.*[*?[]", w) for w in args):
                        return False
                    can_run = True
            elif not all(PLAIN_ASSIGNMENT.match(w) for w in words) and words[0] not in NO_RUN:
                if not PLAIN_NAME.fullmatch(words[0]):
                    return False
                can_run = True
            if RUNS_VALUE.search(line):
                can_run = True
            if names_git(" ".join(args)):
                git_text = True
    if git_text and can_run:
        return False
    script = part[0].translate(UNQUOTE)
    later, moved = RUNS_LATER.search(script), FOLDER_MOVE.search(script)
    if JUDGED_BY_FOLDER.search(script) and (BRANCH_MOVE.search(script)
                                            or later and FOLDER_MOVE.search(script, later.end())
                                            or moved and PARENT.search(script, moved.end())):
        return False
    return len(parts) > 1 or bool(part[3])


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    command = (data.get("tool_input") or {}).get("command") or ""
    cwd = data.get("cwd") or os.getcwd()
    GUARD.update(guard_file(stratum_dir(cwd)))
    decision, reasons = None, []
    home = git(["rev-parse", "--show-toplevel"], cwd)
    agent = data.get("agent_type")
    # ponytail: the agent rule sees only a target the guard can resolve to this repo; a cd through a shell variable gets past it, the agent's own Never list covers that
    shared = isinstance(agent, str) and agent.startswith("stratum:") and agent != "stratum:st-git" \
        and git(COMMON, cwd)

    @functools.cache
    def away(d):
        return d is None or not home or git(["rev-parse", "--show-toplevel"], d) != home

    @functools.cache
    def off_branch(d):
        return "branch" in GUARD and git(["symbolic-ref", "--short", "HEAD"], d) != GUARD["branch"]

    def note(d, reason):
        nonlocal decision
        if d:
            reasons.append(reason)
            if RANK[d] > RANK[decision]:
                decision = d

    here, left, commit, tries = cwd, False, False, 0
    named = GIT_WORD.search(command.translate(UNQUOTE))

    def check(seg, unknown=False, only=False):
        nonlocal here, left, commit
        i, moved, name = 0, False, ""
        while i < len(seg):
            name = os.path.basename(seg[i])
            if seg[i] in PREFIX or seg[i] in LEAD or "=" in seg[i] and not seg[i].startswith("-"):
                i += 1
                while seg[i - 1] in ("command", "-p") and seg[i:i + 1] in (["-p"], ["--"]):
                    i += 1
            elif name in WRAP:
                end = 0
                for end, o, _ in opts(seg[i + 1:], *WRAP[name], stop=True):
                    moved = moved or name == "env" and (abbrev(o, "--chdir") or not o.startswith("--") and "C" in o)
                i += 1 + end
                i += seg[i:i + 1] == ["--"]
            else:
                break
        env = moved or any(w.startswith(("GIT_DIR=", "GIT_WORK_TREE=", "GIT_CONFIG")) for w in seg[:i])
        front, seg = seg[:i], seg[i:]
        parsed = seg and parse_git(seg)
        at = len(seg) - len(parsed[1]) if parsed else len(seg) if name == "git" else 1
        at += bool(re.fullmatch(r"\d+|\{.+\}", "".join(seg[at - 1:at])))
        if named and any(map(UNREAD.match, front + seg[:at])):
            note("ask", "The git guard could not read a git command on this line.")
        if not seg:
            return False
        if seg[0] in ("cd", "pushd"):
            target = None if any(map(UNREAD.match, seg)) else (seg[1:] or [None])[0]
            logical, physical = resolve(here, target, os.path.normpath), resolve(here, target)
            left = left or away(logical) or away(physical)
            here = logical if logical and os.path.isdir(logical) else physical
            return False
        if parsed:
            sub, args, cdir, elsewhere, conf = parsed
            if MARK.search(sub):
                note("ask", "The git guard could not read a git command on this line.")
            commit = commit or sub == "commit"
            gitdir = resolve(here, cdir) if cdir else here
            if shared and sub in ("add", "commit") and not env and not elsewhere and gitdir \
                    and git(COMMON, gitdir) == shared:
                note("deny", AGENT_DENY)
            words = list(opts(args, "m"))
            ops = [a for _, a, flag in words if not flag]
            delete = any(abbrev(o, "--delete") or not o.startswith("--") and "d" in o for _, o, flag in words if flag)
            moves = sub == "symbolic-ref" and (len(ops) != 1 or "$" in ops[0] or delete)
            ref_write = moves or sub == "symbolic-ref" and not REF_READ.fullmatch(ops[0])
            note(*judge(sub, args, gitdir or cwd, unknown or env or elsewhere or left
                        or away(gitdir) or off_branch(gitdir), conf, None if env or elsewhere else gitdir,
                        only and i == 0 and seg[0] == "git" and seg[1:2] == [sub], cwd=cwd,
                        session=data.get("session_id"), command=command, agent="agent_id" in data,
                        ref_write=ref_write))
            if sub in ("switch", "checkout") or moves:
                left |= OTHER_BRANCH
        return bool(parsed and re.fullmatch(r"[a-z][a-z0-9-]*", parsed[0]))

    def read(script):
        nonlocal decision, reasons, here, left, commit, parsed
        before, origin = (decision, reasons[:]), (here, left)
        joined = JOIN.sub(r"\1", script)
        try:
            for text in dict.fromkeys((script, joined)):
                here, left = origin
                segs = list(segments(text))
                for seg in segs:
                    check(seg, only=script == command and len(segs) == 1 and seg == shlex.split(text))
        except ValueError:
            parsed = False
            (decision, reasons), (here, left) = before, origin
            lines, bodies, clean, runs, quiet = script.split("\n"), [], True, False, set()
            for n, line in enumerate(lines):
                if bodies:
                    end, reader, quoted = bodies[0]
                    if reader:
                        quiet.add(n)
                    elif not quoted and ("$(" in line or "`" in line):
                        runs = True
                    if n == end:
                        bodies.pop(0)
                elif clean:
                    found = heredocs(line)
                    clean = found is not None
                    docs, more = found or ((), False)
                    runs = runs or more
                    start = n + 1
                    for tag, dash, quoted, reader in docs:
                        end = body_end(lines, start, tag, dash, quoted)
                        bodies.append((end, reader and end < len(lines), quoted))
                        start = end + 1
            if runs or not clean:
                quiet = set()
            for join in (False, True):
                (here, left), buf = origin, ""
                for n, line in enumerate(lines + [""]):
                    if n in quiet:
                        continue
                    if join and JOIN.search(line + "\n"):
                        buf += line[:-1]
                        continue
                    line, buf = buf + line, ""
                    if not GIT_WORD.search(line.translate(UNQUOTE)):
                        continue
                    try:
                        segs = list(segments(line, True))
                    except ValueError:
                        note("ask", "The git guard could not parse the command.")
                        commit = commit or bool(re.search(r"\bcommit\b", line))
                        continue
                    for seg in segs:
                        if not check(seg, True) and GIT_WORD.search(" ".join(seg).translate(UNQUOTE)):
                            note("ask", "The git guard could not read a git command on this line.")
                            commit = commit or bool(re.search(r"\bcommit\b", line))

    def aside(run, *args):
        nonlocal here, left
        folder, flags = here, left
        run(*args)
        here, left = folder, flags | left & OTHER_BRANCH

    def answer(part, sure, shell=False):
        nonlocal here, left
        script, segs, subs, docs = part
        if not sure:
            origin = here, left
            read(script)
            if not subs and not docs:
                return
            folder, flags = here, left
            here, left = origin
        parts = [part]
        for p in parts:
            parts += p[2]
        shell = shell or any(SHELL_WORD.search(w) for p in parts for seg in p[1] for w in seg)
        for seg in segs:
            marks = MARK.findall(" ".join(seg))
            for n in marks:
                aside(answer, subs[int(n)], sure, shell)
            plain = check(seg)
            if marks and not sure:
                bare, git_seen = [], False
                for w in seg:
                    rest = MARK.sub("", w)
                    if rest or plain and git_seen and bare[-1] in GIT_OPTS_WITH_VALUE:
                        bare.append(w if git_seen else rest)
                        git_seen = git_seen or os.path.basename(rest) == "git"
                aside(check, bare)
        if not sure:
            for doc in docs if shell else ():
                aside(attempt, doc)
            here, left = folder, flags | left

    def attempt(script):
        nonlocal here, left, tries
        origin, tries = (here, left), tries + 1
        try:
            # ponytail: a command with more than 64 heredocs for a shell asks, count levels if agents write one
            if tries > 64 or re.search("[\x80-\x9f]", script):
                raise ValueError("too many heredocs, or a control character that the scanner uses")
            part = scan(script)[0]
            agent_add = shared and re.search(r"\badd\b", script.translate(UNQUOTE))
            answer(part, script == command and not agent_add and proven(part))
        except Exception:
            here, left = origin
            read(script)
            # ponytail: two odd quotes with no substitution can hide a git command, ask here too if agents write it
            if SUBSTITUTION.search(joined):
                note("ask", "The git guard could not parse the command.")

    joined, parsed = JOIN.sub(r"\1", command), True
    git_word = any(GIT_WORD.search(t.translate(UNQUOTE)) for t in (command, joined, command.replace("\\\n", "")))
    (attempt if git_word and ("<<" in joined or SUBSTITUTION.search(joined)) else read)(command)
    if unjudgeable is None:
        if git_word:
            note("ask", f"The git guard could not load hooks/st-approve.py ({LOAD_ERROR}). "
                        "Every git command asks until it loads.")
    elif commit and unjudgeable(command):
        decision, reasons = "deny", [FORM_DENY]
    if decision == "ask" and parsed and unjudgeable is not None \
            and scratch_lift(command, data.get("cwd"), data.get("session_id")):
        decision = None
    if decision:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": "\n\n".join(dict.fromkeys(reasons)),
        }}))


if __name__ == "__main__":
    main()
