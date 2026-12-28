#!/usr/bin/env python3
import json
import os
import re
import shlex
import subprocess
import sys

PART = r"""\$\((?:[^()"'\\]|\\.|'[^']*'|"(?:\\.|[^"\\])*")*\)"""
MASK = re.compile(r"""<<-?[ \t]*(['"]?)([\w.-]+)\1(?:\\\n|[^\n])*\n(?:.*?\n)??\t*\2(?=\n|$)|\\.|(?:^|(?<=[\s;]))#[^\n]*"""
                  r"""|\$'(?:\\.|[^'\\])*'|'[^']*'""" + rf'|"(?:\\.|{PART}|(?!{PART})[^"\\])*"', re.S)
RUNS = re.compile(rf"(?<!\\)(?:{PART}|\$\(.*\)|\$\(.*|`[^`]*`?)", re.S)
WORD = re.compile(r"""\\(\w)|(['"])([\w./=:@%+,-]+)\2""")
SHELL = re.compile(r"(?:^|[\s/;&|])(?:ba|z|da)?sh(?![\w./-])[^\n;&|]*$")
COMMIT = re.compile(r"(?:^|[;&|(){`\n]|(?<![\w-])(?:then|do|else|elif|if|while|until|!)\s)[ \t]*"
                    r"(?:(?:env|command|builtin|exec|time|nohup|nice|timeout\s+\S+|\w+=\S*)[ \t]+)*"
                    r"(?:[\w./~-]*/)?git(?:\s+(?:(?:-[Cc]|--git-dir|--work-tree)\s+\S+|-(?!(?:[Cc]|-git-dir|-work-tree)\s)\S+))*"
                    r"\s+commit(?![\w-])")
END = re.compile(r"[;|()\n]|(?<![<>])&(?!>)")
UNCHECKED = re.compile(r"\\\n|<<|`|\$\(|\$\{[\s|]|[<>]\(")
AWAY = re.compile(r"(?<![\w./-])(?:cd|pushd|checkout)(?![\w./-])|GIT_(?:DIR|WORK_TREE)=|(?<![\w.-])git(?![\w./-])"
                  r"(?!\s+(?:add|commit|diff|log|mv|push|restore|rev-parse|rm|show|status)(?![\w-]))")
FORM_DENY = (r"Commit form denied: a commit with a heredoc, <<, a backtick, $(, <(, a backslash line break or an open quote "
             r"cannot be checked. Run it again as git commit -m 'subject' -m 'body': single quotes, and no <<, backticks, "
             r"$(, <( or backslash line breaks anywhere in the command, not even in the message. Write an apostrophe as '\''.")
AGENT_DENY = ("Only the orchestrator stages and commits in this repo. Run no git add and no git commit. "
              "List the files you changed in your report: the orchestrator commits them.")
SUBJECT = re.compile(r"(feat|fix|refactor|docs|style|test|chore|spec|plan|sync)(\([A-Za-z0-9._-]+\))?: \S.*"
                     r"|Bump version to \d+\.\d+\.\d+")
MERGE = re.compile(r"Merge (branch|pull request|remote-tracking branch) .*|Revert \".*")
ATTRIBUTION = re.compile(r"(?im)^[^\w\n]*(co-authored-by:|generated (with|by) \[?(claude|anthropic)\b)")
CO_AUTHOR = re.compile(r"(?i)\s*co-authored-by\s*[:=]")
NO_AI = "the message has an AI attribution line (Co-Authored-By or Generated with)"


def plain(text):
    def bare(m):
        word = WORD.fullmatch(m[0])
        return "" if m[0] == "\\\n" else word[1] or word[3] if word else m[0]

    return MASK.sub(bare, text)


def scan(text):
    text, inner = plain(text), []

    def hide(m):
        t, before = m[0], text[:m.start()]
        head = re.match(r"(?:\\\n|[^\n])*", t)[0] if t[:2] == "<<" else ""
        if head and (SHELL.search(before) or SHELL.search(before + head)):
            inner.append(t[len(head):])
        elif t[0] == '"' or head and not m[1]:
            inner.extend(RUNS.findall(t[len(head):]))
        return head + "_" * (len(t) - len(head))

    return "\n".join([MASK.sub(hide, text), *map(scan, inner)])


def message_deny(problem):
    if problem == NO_AI:
        return f"Commit message denied: {problem}. Remove the Co-Authored-By or Generated line and run it again."
    return (f"Commit message denied: {problem}. Run it again as git commit -m 'type(scope): subject' "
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
    # ponytail: a literal "\n" reads as a line break git does not store, upgrade if it denies a real message
    msgs = [m.replace("\\n", "\n") for m in msgs]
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


def staged_summary(cwd):
    ns = git(["-c", "core.fsmonitor=false", "diff", "--cached", "--name-status"], cwd)
    if not ns:
        return f"Nothing is staged in {cwd} yet. Files that this command adds are not listed."
    groups = {}
    for line in ns.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        path = parts[-1]
        top = path.split("/", 1)[0] + "/" if "/" in path else "(root)"
        groups.setdefault(top, []).append(f"  {parts[0][0]} {path}")
    out = [f"Staged files in {cwd}:"]
    for top in sorted(groups):
        out.append(f" {top}")
        out.extend(groups[top])
    stat = git(["-c", "core.fsmonitor=false", "diff", "--cached", "--stat"], cwd).splitlines()
    if stat:
        out.append(stat[-1].strip())
    return "\n".join(out)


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


def judge(command, hidden, commits, data):
    if UNCHECKED.search(command):
        return "deny", [FORM_DENY]
    command = plain(command)
    cwd = data.get("cwd") or os.getcwd()
    project = os.environ.get("CLAUDE_PROJECT_DIR") or cwd
    stratum = stratum_dir(project)
    standard, denied = os.path.exists(os.path.join(stratum, "commit-standard")), []
    for m in commits:
        end = END.search(hidden, m.end())
        try:
            problem = message_problem(shlex.split(command[m.end():end.start() if end else None]), standard)
        except ValueError:
            return "deny", [FORM_DENY]
        if problem:
            denied.append(message_deny(problem))
    if denied:
        return "deny", denied
    agent = data.get("agent_type")
    if isinstance(agent, str) and agent.startswith("stratum:") and agent != "stratum:st-git":
        return "deny", [AGENT_DENY]
    guard, asks = guard_file(stratum), []
    away = AWAY.search(re.sub(rf"(?:\bcd|(?<=git) -C) {re.escape(cwd)}(?=[\s;&])", "", hidden))
    mode = next((v for v in (guard.get("commit"), os.environ.get("CLAUDE_PLUGIN_OPTION_COMMIT", "").strip())
                 if v in ("auto", "ask", "deny")), "ask")
    if "branch" in guard:
        have = git(["symbolic-ref", "HEAD"], cwd).removeprefix("refs/heads/")
        here, own = (git(["rev-parse", "--absolute-git-dir"], d) for d in (cwd, project))
        if away or have != guard["branch"] or here != own:
            asks.append(f"This worker commits only on its own branch {guard['branch']} in its own checkout. "
                        f"In {cwd}, {have or 'no branch'} is checked out."
                        + (" This command can go to another folder or branch." if away else ""))
    if mode == "deny" or mode == "ask" and (away or not granted(cwd, data.get("session_id"))):
        reason = f"git commit (commit: {mode})\n{staged_summary(cwd)}"
        if mode == "deny":
            return "deny", [reason]
        asks.append(reason)
    return "ask" if asks else None, asks


def main():
    data = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace"))
    command = (data.get("tool_input") or {}).get("command") or ""
    if "commit" not in plain(command):
        return
    try:
        hidden = scan(command)
        commits = list(COMMIT.finditer(hidden))
        if not commits:
            return
        decision, reasons = judge(command, hidden, commits, data)
    except Exception as e:
        decision, reasons = "ask", [f"The git guard failed ({type(e).__name__}: {e}), so this commit is not checked."]
    if decision:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": "\n\n".join(dict.fromkeys(reasons)),
        }}))


if __name__ == "__main__":
    main()
