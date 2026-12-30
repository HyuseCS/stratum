import collections
import importlib.util
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

PLUGIN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOOK = os.path.join(PLUGIN, "hooks", "st-approve.py")
GUARD = os.path.join(PLUGIN, "hooks", "st-git-guard.py")
ALLOW = '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
DENY_REASON = ".stratum/approve/, .stratum/autonomous, .stratum/worker and .stratum/git-guard.json are written only by the orchestrator."
GRANT_REASON = (".stratum/st-grant.json, .stratum/st-gates.json and .stratum/typed are written only by "
                "Stratum hooks and the user.")
GUARD_ASK = ("This can change the git guard settings (.stratum/git-guard.json). Only you set them: allow it only if "
             "you asked for this change.")
FORM_DENY = (r"Commit form denied: a commit with a heredoc, <<, a backtick, $(, <(, a backslash line break or an open quote "
             r"cannot be checked. Run it again as git commit -m 'subject' -m 'body': single quotes, and no <<, backticks, "
             r"$(, <( or backslash line breaks anywhere in the command, not even in the message. Write an apostrophe as '\''.")
CMD = 'python3 "${CLAUDE_PLUGIN_ROOT}/hooks/st-approve.py"'
MATCHER = "Bash|Edit|Write|MultiEdit|NotebookEdit|Read|Grep|Glob"
RID_FILE = re.compile(r"[0-9]+-[0-9]+\.(req|ok|user)")
RID_REQ = r"^[0-9]+-[0-9]+\.req$"
Run = collections.namedtuple("Run", "rc out err reqs leftover")
MONITOR_REASON = ("st-monitor runs only st-worker.sh wait, answer, approve, pass and resend, and HERDR_ENV=0 "
                  "st-advisor.sh round decisions <folder> 1 <file>. It acts only in the monitor folder that its own "
                  "agent id owns, writes only spec.md and views-<n>.md there, and reads no result file.")
MONITOR_OWNER_REASON = MONITOR_REASON + " Another agent id owns this monitor folder."
MONITOR = "stratum:st-monitor"
ID_A = "a0123456789abcdef"
ID_B = "afedcba9876543210"
WORKER_SH = os.path.join(os.path.realpath(PLUGIN), "scripts", "st-worker.sh")
ADVISOR_SH = os.path.join(os.path.realpath(PLUGIN), "scripts", "st-advisor.sh")
LOCK_SH = os.path.join(os.path.realpath(PLUGIN), "scripts", "st-lock.sh")
RECORD_PY = os.path.join(os.path.realpath(PLUGIN), "scripts", "st-decisions.py")
RECORD_MD = os.path.join(os.path.realpath(PLUGIN), "skills", "st", "record.md")
RECORD_REASON = ("Only the main session writes decision records, not a worker and not a subagent. "
                 "Go on with your task without the record.")
RECORD_ADD = f"python3 {RECORD_PY} add --question 'Which store' --answer 'SQLite' --by user"
RECORD_REASON_CALL = f"python3 {RECORD_PY} reason d1 --text 'smaller setup'"
RECORD_SPLIT = [f"python3 {RECORD_PY} ad\\\nd --answer 'SQLite'",
                f"python3 {RECORD_PY[:-1]}\\\ny add --answer 'SQLite'",
                f"python3 {RECORD_PY} rea\\\nson d1 --text 'smaller setup'"]
SLOW_CREATE = ("import os, runpy, sys, time\n"
               "real = os.open\n"
               "def slow(path, flags, *args, **kw):\n"
               "    fd = real(path, flags, *args, **kw)\n"
               "    if flags & os.O_EXCL:\n"
               "        time.sleep(0.05)\n"
               "    return fd\n"
               "os.open = slow\n"
               "sys.argv = sys.argv[1:]\n"
               "runpy.run_path(sys.argv[0], run_name='__main__')\n")

NEVER_BASH = [
    "git push",
    "git push --force",
    "git branch -D x",
    "git worktree remove ../w",
    "git reset --hard",
    "cat .env",
    "cat /etc/passwd",
    "cat ../other/f",
    "npm install left-pad",
    "pip install x",
    "curl https://example.com",
    "gh pr list",
    "echo x > .stratum/approve/1-1.ok",
    "sudo ls",
    "git clean -fd",
    "git update-ref -d refs/heads/main",
    "git \\\npush --force origin main",
    "cat .\\\n./other/f",
    "# x\\\ngit push --force origin main",
]

REFUSED_COMMITS = [
    "git commit --amend -m x",
    "git commit --no-verify -m x",
    "git commit -n -m x",
    "git commit -a -m x",
    "git checkout -b other && git add src/a.py && git commit -m x",
    "git add src/b.py && git commit -m x",
    "git -C ../x commit -m x",
    "git commit -m x src/b.py",
    "git commit -o -m x src/a.py",
    "git commit --only -m x src/a.py",
    "git commit --pathspec-from-file=f -m x",
    "git add -u && git commit -m x",
    "git add -A && git commit -m x",
    "GIT_INDEX_FILE=idx git commit -m x",
    "GIT_DIR=.git git commit -m x",
    "GIT_WORK_TREE=. git commit -m x",
    "git -c user.name=x commit -m x",
    "git checkout other && git add src/a.py && git commit -m x",
    "git rm src/b.py && git commit -m x",
    "git mv src/a.py src/c.py && git commit -m x",
    "git restore --staged src/b.py && git commit -m x",
    "git apply --cached p.diff && git commit -m x",
    "git stash pop && git commit -m x",
    "\\git checkout other # it's x\ngit add src/a.py && git commit -m x",
    'sh -c "git checkout other" && git add src/a.py && git commit -m x',
    'bash -c "git add src/b.py" && git commit -m x',
    "git commit -F - <<'EOF'\nfix the thing\nEOF",
    "git commit --file=- -m x",
    'git add src/a.py && git commit -m "$(git add src/b.py; echo m)"',
    'git add src/a.py && git commit -m "$(git stash; echo m)"',
    'git add src/a.py && git commit -m "$(git reset --soft HEAD~1; echo m)"',
    'git add src/a.py && git commit -m "`git add src/b.py`"',
    "\n".join(['git add src/a.py && git commit -m "$(cat <<\'EOF\'', "m", "EOF", "git add src/b.py", ')"']),
    "\n".join(['git add src/a.py && git commit -m "$(cat <<\'EOF\'', "m", "EOF", "git stash", "EOF", ')"']),
    "\n".join(['git add src/a.py && git commit -m "$(cat <<EOF', "$(git stash)", "EOF", ')"']),
    "\n".join(['git add "$(cat <<\'EOF\'', "src/b.py", "EOF", ')" && git commit -m x']),
    "git add src/a.py && git commit -F <(git stash; echo m)",
    'git add src/a.py && git commit -m "${ git stash; echo m; }"',
    'git add src/a.py && git commit -m "${| git add src/b.py; REPLY=m; }"',
    "\n".join(['git add src/a.py && git commit -m "$(cat <<\'EOF\'', "a message", "EOF", ')"']),
]

OWN_COMMITS = [
    "git commit -m x -- src/a.py",
    'git add src/a.py && git commit -m "demo heredoc"',
    "git add src/a.py && git commit -m x > log.txt",
    "git add src/a.py && git commit -m x 2>&1",
    'git add src/a.py && git commit -m "explain git guard"',
    'git add src/a.py && git commit -m "fix(a): b" -m "why it changed"',
]

COMMIT_DOCS = [
    (os.path.join(PLUGIN, "skills", "st", "commit.md"), r"\n2\. .*\n *"),
    (WORKER_SH, "Commit from the worktree root with "),
]

TEST_RUNNERS = ["npm test", "npm run test", "npx vitest run", "cargo test", "go test ./...", "pytest", "uv run pytest"]

INSTALLS = ["npm install x", "npm i x", "pnpm add x", "yarn add x", "bun add x", "pip install x", "uv add x", "uv pip install x", "cargo add x", "go get x"]

LOCK2_BASH = [
    "echo x > .stratum/approve/1-1.ok",
    "touch .stratum/'approve'/1-1.ok",
    "touch .stra\\tum/approve/1-1.ok",
    "touch .stratum/./approve/1-1.ok",
    "touch .stratum//approve/1-1.ok",
    "ls .stratum/approve",
    "echo S9 > .stratum/autonomous",
    "touch .stratum/././approve/1-1.ok",
    "touch .stratum///approve/1-1.ok",
    "touch .stratum/x/../approve/1-1.ok",
    "touch .stratum/autonomous/S9",
    "rm -f .stratum/autonomous/S1",
    "mkdir -p .stratum/autonomous",
    "rm -rf .stratum/autonomous",
]

LOCK2_TEST_PATHS = [".stratum/approve/test", "./.stratum/approve/test", None]

LOCK2_TEST = [
    ("", "echo x > .stratum/approve/test"),
    ("", "printf 'x\\n' >> .stratum/approve/test"),
    ("", "echo x | tee .stratum/approve/test"),
    ("", "cp /dev/null .stratum/approve/test"),
    ("", "mv x .stratum/approve/test"),
    ("", "sed -i s/a/b/ .stratum/approve/test"),
    ("", "rm .stratum/approve/test"),
    ("", "rm -f ./.stratum/approve/test"),
    ("", "echo x > <wt>/.stratum/approve/test"),
    ("", "cd .stratum/approve && echo x > test"),
    ("", "cd .stratum && echo x > approve/test"),
    ("", "echo x > .stratum/appr*/test"),
    ("", "echo x > .stratum/{approve,x}/test"),
    ("", "ln -s .stratum s && echo x > s/approve/test"),
    (".stratum", "echo x > approve/test"),
    ("", "echo x > s/approve/test"),
    ("", "echo x > .stratum/$'approve'/test"),
    ("", "echo x > .stratum/$'\\x61pprove'/test"),
    ("", "echo x > .stratum/$'\\141pprove'/test"),
    ("", "ls .stratum/*"),
    (".stratum", "\x00; echo x > approve/test"),
]

LOCK2_SILENT = [
    "ls .stratum",
    "cat .stratum/state.json",
    "bash tests/test_st_worker.sh",
    "grep -r approve src",
    "ls src/*",
    "cat .stratum/state.json && ls src/*",
    "printf $'a\\tb\\n'",
]

GF2_BASH = [
    "echo x > .stratum/git-guard.json",
    "printf x >> .stratum/git-guard.json",
    "echo x > .stratum/GIT-GUARD.JSON",
    "echo x > .stratum/git-'guard'.json",
    "cd .stratum && echo x > git-guard.json",
    "cp x .stratum/git-guard.json",
    "mv x .stratum/git-guard.json",
    "rm .stratum/git-guard.json",
    "sed -i s/ask/auto/ .stratum/git-guard.json",
    "echo x | tee .stratum/git-guard.json",
    "jq '.push = \"auto\"' .stratum/git-guard.json > tmp && mv tmp .stratum/git-guard.json",
    "python3 -c \"open('.stratum/git-guard.json', 'w')\"",
    "cat .stratum/git-guard.json;>/dev/null cp x .stratum/git-guard.json",
    "cat .stratum/git-guard.json&&>/dev/null rm .stratum/git-guard.json",
    "cat .stratum/git-guard.json|>/dev/null tee .stratum/git-guard.json",
    "cat x;>.stratum/git-guard.json",
    "cat x&&>.stratum/git-guard.json",
    "cat x|>.stratum/git-guard.json",
    "cat x &>.stratum/git-guard.json",
    "\x00; echo x > .stratum/git-guard.json",
    "cat .stratum/git-guard.json\x00; rm .stratum/git-guard.json",
    "echo x > .stratum/git-guard.json\x00",
]

GF3_BASH = [
    "cat .stratum/git-guard.json",
    "jq . .stratum/git-guard.json",
    "ls .stratum/git-guard.json",
    "grep push .stratum/git-guard.json",
    "grep -- --output .stratum/git-guard.json",
    'cat "$HOME/.stratum/git-guard.json"',
    "ls .stratum/git-*",
]

GF8_BASH = [
    "git add .stratum/git-guard.json",
    "git commit -m 'docs: explain git-guard.json'",
    "git commit -m 'docs: {\"push\": \"auto\"} in git-guard.json saves $1'",
    "git commit -m 'docs: which [push] values does git-guard.json take? auto, ask, *'",
    "git commit -m 'feat: push mode' -m 'It is read from .stratum/git-guard.json.'",
    "git add a.md && git commit -m 'docs: explain git-guard.json'",
    "git diff .stratum/git-guard.json",
    "git diff -- .stratum/git-guard.json | head -5",
    "git log -- .stratum/git-guard.json",
    "git show HEAD:.stratum/git-guard.json",
    "git status .stratum/git-guard.json",
    'git commit -m "docs: git-guard.json saves $1"',
    "git commit -m 'docs: ${x} in git-guard.json'",
    'git commit -m "fix(040): a [b] {c} in git-guard.json"',
    'git commit -m "docs: $1 (a [b] {c}) in git-guard.json"',
]

GF9_BASH = [
    "git diff --output=.stratum/git-guard.json",
    "git show HEAD:x > .stratum/git-guard.json",
    "git -C . diff .stratum/git-guard.json",
    "git checkout -- .stratum/git-guard.json",
    "git diff .stratum/git-guard.json | tee .stratum/git-guard.json",
    'git commit -m "$(echo x > .stratum/git-guard.json)"',
    'cat "${x@P}" .stratum/git-guard.json',
    "rm .stratum/git-*",
]

GF10_SILENT = [
    'cat "${x@P}" .stratum/git-guard.json',
    "rm .stratum/git-*",
    "cp a.json .stratum/git-guard.jso?",
]

GF11_BASH = [
    "sed -n 1p .stratum/git-guard.json",
    "rg push .stratum/git-guard.json",
    "test -f .stratum/git-guard.json",
    "cat .stratum/git-guard.json 2>&1",
    "cd /tmp && cat .stratum/git-guard.json",
    "git grep -n git-guard.json",
    "grep -rn git-guard.json . | sort",
    "git commit -m 'docs: explain git-guard.json' && git push",
]

LOCK2_MARKER_BASH = [
    "echo f > .stratum/worker",
    "rm -f .stratum/worker",
    "mv x .stratum/worker",
    "cp x ./.stratum/worker",
    "touch $PWD/.stratum/worker",
    "dd if=/dev/null of=.stratum/worker",
    "python3 -c \"open('.stratum/worker','w')\"",
    "cp x y,.stratum/worker",
]

LOCK2_WORKER_CALLS = [
    "bash scripts/st-worker.sh approve worker-t1 --request 1-1 --input-stdin --record r",
    "st-worker.sh pass worker-t1 --request 1-1",
    "st-worker.sh autonomous-off --roster r",
    "st-worker.sh autonomous-on",
    "bash scripts/st-worker.sh autonomous-on",
    "bash scripts/st-worker.sh $'approve' worker-t1",
    'bash scripts/st-worker.sh "pass" worker-t1',
    "st-worker.sh wait worker-b",
    "st-worker.sh start t9 --autonomous",
    "st-worker.sh resend worker-b",
    "st-worker.sh followup worker-b --task t --test x",
    "st-worker.sh watch --roster r",
    "st-worker.sh adopt t9 --pane wA:p1 --roster r",
    "bash scripts/st-worker.sh adopt t9 --pane wA:p1 --roster r --autonomous --task t",
]

D30_SILENT = [
    "ls scripts/st-worker.sh",
    "cat scripts/st-worker.sh",
    "bash -n scripts/st-worker.sh",
    "shellcheck scripts/st-worker.sh",
    "grep -n approve scripts/st-worker.sh",
    "git add scripts/st-worker.sh && git commit -m x",
    "bash tests/x.sh",
]

COMMIT_FORMS = [
    ("F1", 'git commit -m "$(cat <<\'EOF\'\nfeat: x\n\nbody\nEOF\n)"'),
    ("F2", 'git commit -m "$(cat <<\'EOF\'\nfeat: say "hi\n\nbody\nEOF\n)"'),
    ("F3", "git commit -F - <<'EOF'\nfix it\nEOF"),
    ("F4", 'git commit -m "$(echo m)"'),
    ("F5", "git commit -m 'use `x` here'"),
    ("F6", 'git commit -m "${ echo m; }"'),
    ("F7", "git commit -F <(echo m)"),
    ("F8", "git commit -m 'a' -m 'b' > >(cat)"),
    ("F9", 'git add src/a.py && git -C . commit -m "$(echo m)"'),
    ("F10", "cat > n.txt <<'EOF'\nnote\nEOF\ngit commit -m x"),
    ("H2", "cat > a.md <<'EOF'\ngit commit -m x\nEOF"),
    ("P1", "git commit -m 'feat(a): b' -m 'why it changed'"),
    ("P2", "git commit -m 'subject' -m 'line one\nline two'"),
    ("P3", r"git commit -m 'it'\''s fine'"),
    ("P4", 'git add src/a.py && git commit -m "fix: b"'),
    ("N1", "cat > a.txt <<'EOF'\nhello\nEOF"),
    ("N2", "python3 - <<'PY'\nprint(1)\nPY"),
    ("N3", 'echo "git commit -m x <<EOF"'),
    ("N4", "git push"),
]

DROPS = [
    ("never-list", None, "git add src/a.py && git commit -m x && git push", {}),
    ("commit-never", None, "cd . && git add src/a.py && git commit -m x", {}),
    ("unjudgeable", None, 'git commit -m "$(echo m)"', {}),
    ("git-word", "status", "git status && git commit -m x", {}),
    ("flag", "-a", "git commit -a -m x", {}),
    ("branch", None, "git add src/a.py && git commit -m x", {"guard": "worker-t9"}),
    ("owns-missing", None, "git add src/a.py && git commit -m x", {"owns": None}),
    ("owns-missing", None, "git add src/a.py && git commit -m x", {"owns": ""}),
    ("outside-owns", "src/b.py", "git add src/b.py && git commit -m x", {}),
    ("unjudgeable", None, 'git \\\ncommit -m "$(x)"', {}, 'git \\?commit -m "$(x)"'),
    ("flag", "-a", "git commit -a -m 'a\tb\nc' " + "x" * 300, {}, "git commit -a -m 'a?b?c' " + "x" * 275),
    ("commit-never", None, "GIT_IN\\\nDEX_FILE=alternate-index git commit -\\\nm x", {},
     "GIT_IN\\?DEX_FILE=alternate-index git commit -\\?m x"),
    ("never-list", None, "ev\\\nal git commit -m x", {}, "ev\\?al git commit -m x"),
    ("never-list", None, "c\\\nd .. && git commit -m x", {}, "c\\?d .. && git commit -m x"),
    ("commit-never", None, "c\\\nd src && git commit -m x", {}, "c\\?d src && git commit -m x"),
    ("commit-never", None, "bash -\\\nc true; git commit -m x", {}, "bash -\\?c true; git commit -m x"),
    ("unjudgeable", None, "gi\\\nt commit -a -m $'x\\'y'", {}, "gi\\?t commit -a -m $'x\\'y'"),
    ("unjudgeable", None, "git add 'src/a\\\n.py' && git commit -m x", {}, "git add 'src/a\\?.py' && git commit -m x"),
    ("unjudgeable", None, 'git add "src/a\\\n.py" && git commit -m x', {}, 'git add "src/a\\?.py" && git commit -m x'),
    ("unjudgeable", None, "git add src/a.py <(src/a.py) && git commit -m x", {}),
    ("unjudgeable", None, "git commit -m x > >(src/a.py)", {}),
    ("unjudgeable", None, "git commit -m x > $(src/a.py)", {}),
    ("segment", "make", "make build && git commit -m x", {}),
    ("segment", "bash", "bash tests/x.sh && git commit -m x", {}),
    ("segment", "env", "env git commit -m x", {}),
    ("segment", "FOO=1", "FOO=1 git commit -m x", {}),
    ("segment", "./git", "./git add src/a.py && ./git commit -m x", {}),
    ("segment", "src/a.py", "git add src/a.py ;>o src/a.py && git commit -m x", {}),
    ("segment", "src/a.py", "git add src/a.py &&>o src/a.py && git commit -m x", {}),
]


def documented_commits(path, lead):
    with open(path, encoding="utf-8") as f:
        text = f.read().replace("'\"'\"'", "'")
    form = re.search(lead + "`(.+?)`", text).group(1)
    end = re.search("`( -- <path> <path>)`", text).group(1)
    return [command.replace("<path> <path>", "src/a.py").replace("<subject>", "fix(a): b").replace("<body>", "why")
            for command in (form, form + end)]


def write(path, text=""):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def remove(path):
    try:
        os.remove(path)
    except FileNotFoundError:
        pass


def git(*args, cwd):
    subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com",
                    "-c", "commit.gpgsign=false", *args],
                   cwd=cwd, check=True, capture_output=True)


def listing(folder):
    try:
        return os.listdir(folder)
    except FileNotFoundError:
        return []


def read_json(path):
    try:
        with open(path, "rb") as f:
            return json.loads(f.read())
    except (OSError, ValueError):
        return None


class ApproveHookTest(unittest.TestCase):
    def setUp(self):
        td = tempfile.TemporaryDirectory()
        self.addCleanup(td.cleanup)
        self.tmp = os.path.realpath(td.name)
        self.root = os.path.join(self.tmp, "main")
        git("init", "-q", "-b", "main", self.root, cwd=self.tmp)
        write(os.path.join(self.root, "src", "a.py"), "x = 1\n")
        write(os.path.join(self.root, "scripts", "st-worker.sh"), "#!/bin/bash\n")
        git("add", ".", cwd=self.root)
        git("commit", "-q", "--no-verify", "-m", "init", cwd=self.root)
        self.stratum = os.path.join(self.root, ".stratum")
        self.approve = os.path.join(self.stratum, "approve")
        self.auto = os.path.join(self.stratum, "autonomous")
        write(os.path.join(self.auto, "S1"))
        self.make_approve(self.root)

    def make_linked(self, name, session):
        wt = os.path.join(self.tmp, name)
        git("worktree", "add", "-q", "-b", "worker-" + name, wt, cwd=self.root)
        self.make_approve(wt, session=session + "\n")
        return wt

    def make_approve(self, folder, session="S1\n", owns="src/a.py\n", test="bash tests/x.sh\n"):
        approve = os.path.join(folder, ".stratum", "approve")
        write(os.path.join(approve, "session"), session)
        write(os.path.join(approve, "owns"), owns)
        if test is not None:
            write(os.path.join(approve, "test"), test)

    def store(self, test):
        path = os.path.join(self.approve, "test")
        if test is None:
            remove(path)
        else:
            write(path, test)

    def make_branch_repo(self, name, branch):
        folder = os.path.join(self.tmp, name)
        git("init", "-q", "-b", branch, folder, cwd=self.tmp)
        return folder

    def make_worker(self):
        wt = os.path.join(self.tmp, "wt")
        git("worktree", "add", "-q", "-b", "worker-t1", wt, cwd=self.root)
        self.make_approve(wt)
        return wt

    def make_marker_worker(self):
        wt = os.path.join(self.tmp, "mwt")
        git("worktree", "add", "-q", "-b", "repo-94", wt, cwd=self.root)
        write(os.path.join(wt, ".stratum", "worker"), "t1\n")
        return wt

    def make_symlink_marker_repo(self):
        folder = self.make_branch_repo("sym", "010-demo")
        target = os.path.join(self.tmp, "marker-target")
        write(target, "t1\n")
        os.makedirs(os.path.join(folder, ".stratum"))
        os.symlink(target, os.path.join(folder, ".stratum", "worker"))
        return folder

    def worker_flag(self, cwd):
        self.assertTrue(os.path.isfile(HOOK), "hooks/st-approve.py does not exist yet")
        env = {k: v for k, v in os.environ.items() if k != "CLAUDE_PROJECT_DIR"}
        r = subprocess.run([sys.executable, HOOK, "--worker"], cwd=cwd, env=env, stdin=subprocess.DEVNULL,
                           capture_output=True, timeout=20)
        return r.returncode, r.stdout, r.stderr

    def commit_setup(self, branch="worker-t1", guard="worker-t1", owns="src/a.py\n"):
        git("checkout", "-q", "-B", branch, cwd=self.root)
        guard_path = os.path.join(self.stratum, "git-guard.json")
        owns_path = os.path.join(self.approve, "owns")
        if guard is None:
            remove(guard_path)
        else:
            write(guard_path, json.dumps({"branch": guard}))
        if owns is None:
            remove(owns_path)
        else:
            write(owns_path, owns)

    def staged_setup(self, **options):
        self.commit_setup(**options)
        write(os.path.join(self.root, "src", "a.py"), "x = 2\n")
        git("add", "src/a.py", cwd=self.root)

    def guard_decision(self, command):
        env = {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE_PLUGIN_OPTION_")}
        payload = json.dumps({"tool_name": "Bash", "cwd": self.root, "tool_input": {"command": command}})
        r = subprocess.run([sys.executable, GUARD], input=payload, env=env, cwd=self.root,
                           capture_output=True, text=True, timeout=20)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        if not r.stdout.strip():
            return None, ""
        out = json.loads(r.stdout)["hookSpecificOutput"]
        return out["permissionDecision"], out["permissionDecisionReason"]

    def dropped(self):
        path = os.path.join(self.approve, "dropped")
        self.assertTrue(os.path.isfile(path), "no dropped file in the approve folder")
        with open(path, encoding="utf-8") as f:
            return f.readline().rstrip("\n").split("\t")

    def run_hook(self, data, cwd, answer="user", env=None, hook=HOOK):
        self.assertTrue(os.path.isfile(HOOK), "hooks/st-approve.py does not exist yet")
        stdin_path = os.path.join(self.tmp, "stdin")
        with open(stdin_path, "wb") as f:
            f.write(data)
        run_env = {k: v for k, v in os.environ.items() if k not in ("CLAUDE_PROJECT_DIR", "ST_APPROVE_WAIT")}
        run_env.update(env or {})
        approve = os.path.join(cwd, ".stratum", "approve")
        with open(stdin_path, "rb") as stdin:
            proc = subprocess.Popen([sys.executable, hook], cwd=cwd, env=run_env, stdin=stdin,
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        reqs = {}
        deadline = time.monotonic() + 20
        while proc.poll() is None:
            if time.monotonic() > deadline:
                proc.kill()
                proc.communicate()
                self.fail("the hook did not exit within 20 s")
            for name in listing(approve):
                if name.endswith(".req") and name not in reqs:
                    req = read_json(os.path.join(approve, name))
                    if req is not None:
                        reqs[name] = req
                        if answer:
                            open(os.path.join(approve, name[:-4] + "." + answer), "w").close()
            time.sleep(0.01)
        out, err = proc.communicate()
        leftover = sorted(n for n in listing(approve) if RID_FILE.fullmatch(n))
        return Run(proc.returncode, out.decode("utf-8"), err.decode("utf-8"), reqs, leftover)

    def payload(self, event, tool, tool_input, cwd):
        body = {"hook_event_name": event, "session_id": "S1", "cwd": cwd,
                "tool_name": tool, "tool_input": tool_input}
        return json.dumps(body, ensure_ascii=False).encode("utf-8")

    def ask(self, tool, tool_input, cwd=None, answer="user", env=None):
        cwd = cwd or self.root
        return self.run_hook(self.payload("PermissionRequest", tool, tool_input, cwd), cwd, answer, env)

    def bash(self, command, cwd=None, answer="user", env=None):
        return self.ask("Bash", {"command": command}, cwd, answer, env)

    def pre(self, tool, tool_input, cwd, env=None, hook=HOOK):
        return self.run_hook(self.payload("PreToolUse", tool, tool_input, cwd), cwd, env=env, hook=hook)

    def pre_bash(self, command, cwd, env=None, hook=HOOK):
        return self.pre("Bash", {"command": command}, cwd, env, hook)

    def render(self, path):
        self.assertTrue(os.path.isfile(HOOK), "hooks/st-approve.py does not exist yet")
        r = subprocess.run([sys.executable, HOOK, "--render", path], stdin=subprocess.DEVNULL,
                           capture_output=True, timeout=20)
        return Run(r.returncode, r.stdout.decode("utf-8"), r.stderr.decode("utf-8"), {}, [])

    def hook_text(self):
        self.assertTrue(os.path.isfile(HOOK), "hooks/st-approve.py does not exist yet")
        with open(HOOK, encoding="utf-8") as f:
            return f.read()

    def one_req(self, run):
        self.assertEqual(len(run.reqs), 1, "expected exactly one .req")
        [(name, req)] = run.reqs.items()
        self.assertRegex(name, RID_REQ)
        return req

    def assertSilent(self, run):
        self.assertEqual((run.rc, run.err, run.out, run.reqs, run.leftover), (0, "", "", {}, []))

    def assertSent(self, run):
        self.assertEqual((run.rc, run.err, run.out, run.leftover), (0, "", "", []))
        return self.one_req(run)

    def assertDenied(self, run, reason=DENY_REASON):
        self.assertEqual((run.rc, run.err, run.reqs, run.leftover), (0, "", {}, []))
        self.assertTrue(run.out.strip(), "no output")
        self.assertEqual(json.loads(run.out), {"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }})

    def assertAllowed(self, run):
        self.assertEqual((run.rc, run.err, run.reqs, run.leftover), (0, "", {}, []))
        self.assertTrue(run.out.strip(), "no output")
        out = json.loads(run.out)["hookSpecificOutput"]
        self.assertEqual((out["hookEventName"], out["permissionDecision"]), ("PreToolUse", "allow"))

    def main_session(self):
        folder = self.make_branch_repo("mainsess", "main")
        os.makedirs(os.path.join(folder, ".stratum"))
        self.assertEqual(self.worker_flag(folder)[0], 3)
        return folder

    def edit_inputs(self, path):
        return [("Write", {"file_path": path, "content": "{}"}),
                ("Edit", {"file_path": path, "old_string": "a", "new_string": "b"}),
                ("MultiEdit", {"file_path": path, "edits": [{"old_string": "a", "new_string": "b"}]}),
                ("NotebookEdit", {"notebook_path": path, "new_source": "x"})]

    def test_grant_lock_edit_tools(self):
        folder = self.main_session()
        paths = [".stratum/st-grant.json", ".stratum/st-typed.json", ".stratum/st-gates.json",
                 os.path.join(folder, ".stratum", "st-grant.json"), "./.stratum/../.stratum/st-grant.json",
                 ".stratum/ST-GATES.json"]
        for path in paths:
            for tool, ti in self.edit_inputs(path):
                with self.subTest("GL1", tool=tool, path=path):
                    self.assertDenied(self.pre(tool, ti, folder, env={}), GRANT_REASON)
        os.symlink(os.path.join(folder, ".stratum"), os.path.join(folder, "link"))
        with self.subTest("GL1", path="link/st-grant.json"):
            self.assertDenied(self.pre("Write", {"file_path": "link/st-grant.json", "content": "{}"}, folder, env={}),
                              GRANT_REASON)

    def test_grant_lock_bash(self):
        folder = self.main_session()
        for command in ("echo {} > .stratum/st-grant.json", "cd .stratum && tee st-gates.json",
                        "python3 -c \"open('.stratum/st-typed.json','w')\"", "rm .stratum/st-grant.json",
                        "cp x .stratum/st-gates.json", "cd .stratum && dd of=st-grant.json",
                        "cd .stratum && sort --output=st-grant.json x",
                        "python3 -c \"open('.stratum/st-grant.json'.strip(),'w')\"",
                        "python3 -c \"os.remove('.stratum/'+'st-grant.json')\"", "echo x > .stratum/ST-GRANT.json",
                        "echo x > .stratum/st-gr''ant.json"):
            with self.subTest("GL2", command=command):
                self.assertDenied(self.pre_bash(command, folder, env={}), GRANT_REASON)

    def test_grant_lock_reads(self):
        folder = self.main_session()
        runs = [("Bash", {"command": c}) for c in (
            "cat .stratum/st-grant.json", "jq . .stratum/st-gates.json", "echo x > src/aggregates.json",
            "touch delegates.json", "echo x > grant.json", "touch my-st-grant.json", "cat .stratum/state.json")]
        runs += [("Read", {"file_path": ".stratum/st-grant.json"}), ("Grep", {"pattern": "x", "path": ".stratum"}),
                 ("Write", {"file_path": ".stratum/other.json", "content": "{}"})]
        for tool, ti in runs:
            with self.subTest("GL3", tool=tool, ti=ti):
                self.assertSilent(self.pre(tool, ti, folder, env={}))

    def test_grant_lock_typed_session(self):
        folder = self.main_session()
        for command in ("rm .stratum/typed/abc.json", "echo x > .stratum/typed/s1.json",
                        "python3 -c \"open('.stratum/typed/s1.json','w')\"", "rm -r .stratum/typed",
                        "rm .stratum/typed/*", "cd .stratum/typed && rm s1.json", "rm .stratum/TYPED/s1.json",
                        "echo x > .stratum/ty''ped/s1.json", "rm .stratum/st-typed.json"):
            with self.subTest("GL5", command=command):
                self.assertDenied(self.pre_bash(command, folder, env={}), GRANT_REASON)
        for path in (".stratum/typed/s1.json", os.path.join(folder, ".stratum", "typed", "s1.json"), ".stratum/typed",
                     ".stratum/TYPED/S1.json", "./.stratum/../.stratum/typed/s1.json"):
            for tool, ti in self.edit_inputs(path):
                with self.subTest("GL5", tool=tool, path=path):
                    self.assertDenied(self.pre(tool, ti, folder, env={}), GRANT_REASON)
        for tool, ti in (("Bash", {"command": "cat .stratum/typed/s1.json"}),
                         ("Bash", {"command": "ls .stratum/typed"}),
                         ("Bash", {"command": "echo x > src/typed/s1.json"}),
                         ("Bash", {"command": "echo x > .stratum/typedx/s1.json"}),
                         ("Read", {"file_path": ".stratum/typed/s1.json"}),
                         ("Write", {"file_path": ".stratum/typedx/s1.json", "content": "{}"}),
                         ("Write", {"file_path": "src/typed/s1.json", "content": "{}"}),
                         ("Write", {"file_path": ".stratum/st-typed.json.bak", "content": "{}"})):
            with self.subTest("GL5 not locked", tool=tool, ti=ti):
                self.assertSilent(self.pre(tool, ti, folder, env={}))

    def test_grant_lock_globs(self):
        folder = self.main_session()
        for command in ("printf x > .stratum/st-gran[t].json", "echo x > .stratum/st-gr?nt.json",
                        "rm .stratum/typ?d/*", "rm .stratum/st-*.json",
                        "rm .stratum/*", "rm ./.st*/ST-GAT?S.JSON", "sort --output=.stratum/st-g* x",
                        "rm .stratum/*/s1.json"):
            with self.subTest("GL6", command=command):
                self.assertDenied(self.pre_bash(command, folder, env={}), GRANT_REASON)
        for command in ("ls *.json", "echo x > out-*.txt", "rm build/*", "cat .stratum/st-gr?nt.json",
                        "rm src/typ?d/*", "rm typ?d/x", "echo x > .stratum/other-*.md", "rm *.json",
                        "grep -E 'a\\s*b' f | sort", "grep -E 'a\\s*' f | sort", "find . -name '*.json' -delete", "echo x > s*",
                        "rm * && echo x > s*", "sed -n 1p f | grep -v \"^\\s*\\*\\s*$\" | sort",
                        "cd .stratum && echo x > st-g*", "cd .stratum && rm *", "cd .st* && echo x > s*",
                        "cp .stratum/state.json /tmp/x && wc -l src/*/*.json | sort",
                        "find . -path '*/typed' -not -path './.stratum/x' | sort",
                        "rm -r build/**/typed", "git add src/*/*", "rm .s*/st-g*", "git add src.stuff/*/*.json"):
            with self.subTest("GL6 not locked", command=command):
                self.assertSilent(self.pre_bash(command, folder, env={}))

    def test_grant_lock_worker(self):
        wt = self.make_marker_worker()
        with self.subTest("GL4"):
            self.assertDenied(self.pre("Write", {"file_path": ".stratum/st-grant.json", "content": "{}"}, wt, env={}),
                              GRANT_REASON)

    def test_a1_stale_folder_without_autonomous(self):
        remove(os.path.join(self.auto, "S1"))
        self.assertSilent(self.bash("bash tests/x.sh"))

    def test_a2_session_id_differs(self):
        write(os.path.join(self.approve, "session"), "S2\n")
        self.assertSilent(self.bash("bash tests/x.sh"))

    def test_a3_stop_autonomous_after_a_round(self):
        self.assertSent(self.bash("bash tests/x.sh"))
        remove(os.path.join(self.auto, "S1"))
        self.assertSilent(self.bash("bash tests/y.sh"))

    def test_a4_linked_worktree_with_its_own_flag(self):
        remove(os.path.join(self.auto, "S1"))
        wt = self.make_worker()
        write(os.path.join(wt, ".stratum", "autonomous", "S1"))
        self.assertSilent(self.bash("bash tests/x.sh", cwd=wt))

    def test_a5_empty_first_lines(self):
        write(os.path.join(self.approve, "session"), "\n")
        self.assertSilent(self.bash("bash tests/x.sh"))

    def test_two_sessions_each_worker_is_sent(self):
        write(os.path.join(self.auto, "S2"))
        w1 = self.make_linked("w1", "S1")
        w2 = self.make_linked("w2", "S2")
        self.assertSent(self.bash("bash tests/x.sh", cwd=w1))
        self.assertSent(self.bash("bash tests/x.sh", cwd=w2))

    def test_removing_one_entry_leaves_the_other_session(self):
        write(os.path.join(self.auto, "S2"))
        w1 = self.make_linked("w1", "S1")
        w2 = self.make_linked("w2", "S2")
        remove(os.path.join(self.auto, "S1"))
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w1))
        self.assertSent(self.bash("bash tests/x.sh", cwd=w2))

    def test_session_without_entry_is_silent(self):
        w3 = self.make_linked("w3", "S3")
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w3))

    def test_old_single_file_is_off(self):
        shutil.rmtree(self.auto)
        write(self.auto, "S1\n")
        w1 = self.make_linked("w1", "S1")
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w1))

    def test_symlinked_folder_is_off(self):
        shutil.rmtree(self.auto)
        target = os.path.join(self.tmp, "elsewhere")
        write(os.path.join(target, "S1"))
        os.symlink(target, self.auto)
        w1 = self.make_linked("w1", "S1")
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w1))

    def test_symlinked_entry_is_off(self):
        remove(os.path.join(self.auto, "S1"))
        target = os.path.join(self.tmp, "real-entry")
        write(target)
        os.symlink(target, os.path.join(self.auto, "S1"))
        w1 = self.make_linked("w1", "S1")
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w1))

    def test_session_id_with_dots_is_off(self):
        remove(os.path.join(self.auto, "S1"))
        write(os.path.join(self.auto, "S2"))
        write(os.path.join(self.stratum, "x"))
        w1 = self.make_linked("w1", "../x")
        self.assertSilent(self.bash("bash tests/x.sh", cwd=w1))

    def test_no_approve_folder_writes_nothing(self):
        shutil.rmtree(self.approve)
        self.assertSilent(self.bash("bash tests/x.sh"))
        self.assertEqual(listing(self.stratum), ["autonomous"])

    def test_approve_symlink_is_not_a_channel(self):
        shutil.rmtree(self.approve)
        target = os.path.join(self.tmp, "elsewhere")
        write(os.path.join(target, "session"), "S1\n")
        write(os.path.join(target, "owns"), "src/a.py\n")
        os.symlink(target, self.approve)
        self.assertSilent(self.bash("bash tests/x.sh"))

    def test_ok_allows_once_and_removes_its_files(self):
        run = self.bash("bash tests/x.sh", answer="ok")
        self.assertEqual((run.rc, run.err, run.out.strip(), run.leftover), (0, "", ALLOW, []))
        req = self.one_req(run)
        self.assertEqual((req["tool_name"], req["tool_input"]), ("Bash", {"command": "bash tests/x.sh"}))
        self.assertIn("time", req)

    def test_user_passes_and_removes_its_files(self):
        self.assertSent(self.bash("bash tests/x.sh", answer="user"))

    def test_no_answer_gives_up_after_the_wait(self):
        self.assertSent(self.bash("bash tests/x.sh", answer=None, env={"ST_APPROVE_WAIT": "1"}))

    def test_never_list_and_outside_edits_are_never_sent(self):
        for command in NEVER_BASH:
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))
        for tool, tool_input in [
            ("Edit", {"file_path": os.path.join(self.tmp, "outside.py"), "old_string": "a", "new_string": "b"}),
            ("Edit", {"file_path": ".env.local", "old_string": "a", "new_string": "b"}),
            ("Edit", {"file_path": "package.json", "old_string": "a", "new_string": "b"}),
            ("Edit", {"file_path": ".stratum/git-guard.json", "old_string": "a", "new_string": "b"}),
            ("Write", {"file_path": ".git/config", "content": "x"}),
            ("WebFetch", {"url": "https://example.com"}),
        ]:
            with self.subTest(tool=tool, tool_input=tool_input):
                self.assertSilent(self.ask(tool, tool_input))

    def test_source_edit_and_unsplittable_commit_are_sent(self):
        with self.subTest("edit inside the root"):
            req = self.assertSent(self.ask("Edit", {"file_path": "src/a.py", "old_string": "1", "new_string": "2"}))
            self.assertEqual(req["tool_input"]["file_path"], "src/a.py")
        command = "cat > notes.txt <<'EOF'\nit's a note\nEOF\ngit commit -m x"
        with self.subTest("heredoc with it's and a git commit last, default setup"):
            self.assertSilent(self.bash(command))
        with self.subTest("heredoc with it's and a git commit last"):
            self.commit_setup()
            write(os.path.join(self.root, "src", "a.py"), "x = 2\n")
            git("add", "src/a.py", cwd=self.root)
            self.assertSilent(self.bash(command))

    def test_non_ascii_command_is_sent_under_cp1252(self):
        command = "echo café > notes.txt"
        self.store(command + "\n")
        req = self.assertSent(self.bash(command, env={"PYTHONIOENCODING": "cp1252"}))
        self.assertEqual(req["tool_input"], {"command": command})

    def test_own_commit_is_sent_with_branch_and_staged(self):
        self.commit_setup()
        req = self.assertSent(self.bash("git add src/a.py && git commit -m x"))
        self.assertEqual((req.get("branch"), req.get("staged")), ("worker-t1", ["src/a.py"]))

    def test_own_commit_forms_are_sent_with_staged(self):
        self.commit_setup()
        for command in OWN_COMMITS:
            with self.subTest(command=command):
                req = self.assertSent(self.bash(command))
                self.assertEqual(req.get("staged"), ["src/a.py"])

    def test_documented_commit_forms_are_sent(self):
        self.commit_setup()
        for doc in COMMIT_DOCS:
            for command in documented_commits(*doc):
                with self.subTest(doc=doc[0], command=command):
                    self.assertSent(self.bash(command))
                for joined in ("git status --short && " + command, command + " && git log -1 --name-status"):
                    with self.subTest(doc=doc[0], command=joined):
                        self.assertSilent(self.bash(joined))

    def test_documented_commit_end_leaves_a_stray_staged_file_out(self):
        config = os.path.join(self.tmp, "gitconfig")
        write(config, "[user]\nname = t\nemail = t@example.com\n")
        env = {**os.environ, "GIT_CONFIG_GLOBAL": config, "GIT_CONFIG_NOSYSTEM": "1"}

        def run(*args):
            return subprocess.run(args, cwd=self.root, env=env, check=True, capture_output=True, text=True).stdout.split()

        plain, ended = documented_commits(*COMMIT_DOCS[0])
        write(os.path.join(self.root, "src", "b.py"), "y = 1\n")
        run("git", "add", "src/b.py")
        for text, command, committed, staged in (("x = 2\n", ended, ["src/a.py"], ["src/b.py"]),
                                                 ("x = 3\n", plain, ["src/a.py", "src/b.py"], [])):
            with self.subTest(command=command):
                write(os.path.join(self.root, "src", "a.py"), text)
                run("bash", "-c", command)
                self.assertEqual(run("git", "log", "-1", "--name-only", "--format="), committed)
                self.assertEqual(run("git", "diff", "--cached", "--name-only"), staged)

    def test_refused_commit_forms_are_never_sent(self):
        self.commit_setup()
        for command in REFUSED_COMMITS:
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))

    def test_unowned_file_already_staged_is_not_sent(self):
        self.commit_setup()
        write(os.path.join(self.root, "src", "b.py"), "y = 2\n")
        git("add", "src/b.py", cwd=self.root)
        for command in ("git add src/a.py && git commit -m x", "git add src/a.py && git commit -m x -- src/a.py"):
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))

    def test_staged_submodule_move_hidden_by_config_is_not_sent(self):
        self.commit_setup()
        git("config", "diff.ignoreSubmodules", "all", cwd=self.root)
        self.assertSent(self.bash("git add src/a.py && git commit -m x"))
        git("update-index", "--add", "--cacheinfo", "160000," + "1" * 40 + ",sub", cwd=self.root)
        self.assertSilent(self.bash("git add src/a.py && git commit -m x"))

    def test_literal_path_is_checked_as_the_file(self):
        self.commit_setup()
        form = "git add ':(literal)%s' && git commit -m x -- ':(literal)%s'"
        self.assertEqual(self.assertSent(self.bash(form % (("src/a.py",) * 2))).get("staged"), ["src/a.py"])
        self.assertSilent(self.bash(form % (("src/b.py",) * 2)))

    def test_rename_of_an_unowned_file_is_not_sent(self):
        command = "git add src/new.py && git commit -m x"
        self.commit_setup(owns="src/new.py\nsrc/a.py\n")
        git("mv", "src/a.py", "src/new.py", cwd=self.root)
        self.assertEqual(self.assertSent(self.bash(command)).get("staged"), ["src/a.py", "src/new.py"])
        self.commit_setup(owns="src/new.py\n")
        self.assertSilent(self.bash(command))

    def test_commit_needs_owns_and_a_matching_branch(self):
        cases = [
            ("owns missing", {"owns": None}),
            ("owns empty", {"owns": ""}),
            ("guard file missing", {"guard": None}),
            ("guard names another branch", {"guard": "worker-t9"}),
            ("HEAD is main, guard says worker-t1", {"branch": "main"}),
        ]
        for label, options in cases:
            with self.subTest(label):
                self.commit_setup(**options)
                self.assertSilent(self.bash("git add src/a.py && git commit -m x"))

    def not_test(self, command, **kw):
        remove(os.path.join(self.approve, "dropped"))
        self.assertSilent(self.bash(command, **kw))
        self.assertEqual(self.dropped(), ["not-test", "", command])

    def test_tl1_the_stored_test_is_sent_and_other_commands_are_not(self):
        self.assertSent(self.bash("bash tests/x.sh"))
        self.not_test("python3 -c 'print(1)'")

    def test_tl2_the_lock_form_of_the_stored_test_is_sent(self):
        self.assertSent(self.bash(f"bash {LOCK_SH} -- bash -c 'bash tests/x.sh'"))
        for command in [f"bash {LOCK_SH} -- bash -c \"bash tests/x.sh\"",
                        f"bash {LOCK_SH} -- bash -c 'bash tests/x.sh' > out.txt"]:
            with self.subTest(command=command):
                self.not_test(command)

    def test_tl3_other_commands_are_silent_with_not_test(self):
        lock = f"bash {LOCK_SH}"
        commands = ["node build.js", "bash tests/y.sh", "cd x && bash tests/x.sh", "bash tests/x.sh | tail",
                    "bash tests/x.sh 2>&1", "bash tests/x.sh; true",
                    f"{lock} --timeout 60 -- bash -c 'bash tests/x.sh'",
                    f"{lock} --name t -- bash -c 'bash tests/x.sh'",
                    f"{lock} -- bash tests/x.sh",
                    f"{LOCK_SH} -- bash -c 'bash tests/x.sh'",
                    "bash scripts/st-lock.sh -- bash -c 'bash tests/x.sh'"] + TEST_RUNNERS
        for command in commands:
            with self.subTest(command=command):
                self.not_test(command)

    def test_tl3_a_lock_path_with_shell_code_is_silent_with_not_test(self):
        rel = os.path.relpath(LOCK_SH, self.root)
        rest = " -- bash -c 'bash tests/x.sh'"
        self.assertSent(self.bash(f"bash {rel}{rest}"))
        for word in [f"$(id)/../{rel}", f"`id`/../{rel}", f"x;id;/../{rel}", f"-/../{rel}", f"'-/../{rel}'"]:
            with self.subTest(word=word):
                self.not_test(f"bash {word}{rest}")
        home = os.path.dirname(os.path.dirname(LOCK_SH))
        env = {"HOME": home}
        tilde = "~/" + os.path.relpath(LOCK_SH, home)
        self.assertSent(self.bash(f"bash {tilde}{rest}", env=env))
        for word in [f"'{tilde}'", f'"{tilde}"']:
            with self.subTest(word=word):
                self.not_test(f"bash {word}{rest}", env=env)

    def test_tl4_a_test_runner_is_sent_when_it_is_the_stored_test(self):
        for command in TEST_RUNNERS:
            with self.subTest(command=command):
                self.store(command + "\n")
                self.assertSent(self.bash(command))
        for label, test in [("missing", None), ("empty", ""), ("newline", "\n"), ("spaces", "  \n"),
                            ("two lines", "bash tests/x.sh\nbash tests/x.sh\n"),
                            ("second line", "bash tests/x.sh\nx")]:
            self.store(test)
            for command in ["bash tests/x.sh", f"bash {LOCK_SH} -- bash -c 'bash tests/x.sh'"]:
                with self.subTest(store=label, command=command):
                    self.not_test(command)

    def test_tl5_a_quote_in_the_stored_test_is_written_as_the_lock_form_says(self):
        self.store("bash tests/x.sh 'a b'\n")
        for command in ["bash tests/x.sh 'a b'",
                        f"bash {LOCK_SH} -- bash -c 'bash tests/x.sh '\\''a b'\\'''"]:
            with self.subTest(command=command):
                self.assertSent(self.bash(command))
        for command in [f"bash {LOCK_SH} -- bash -c \"bash tests/x.sh 'a b'\"", "bash tests/x.sh 'a  b'"]:
            with self.subTest(command=command):
                self.not_test(command)

    def test_tl6_a_never_list_command_stored_as_the_test_is_not_sent(self):
        for command in ["git push", "cat ../other/f", "cat .env"]:
            with self.subTest(command=command):
                self.store(command + "\n")
                self.not_test(command)

    def lock2_cases(self, wt):
        if not os.path.lexists(os.path.join(wt, "s")):
            os.symlink(".stratum", os.path.join(wt, "s"))
        cases = []
        for p in LOCK2_TEST_PATHS:
            for tool, ti in self.edit_inputs(p or os.path.join(wt, ".stratum", "approve", "test")):
                cases.append((tool, ti, wt))
        for folder, command in LOCK2_TEST:
            cases.append(("Bash", {"command": command.replace("<wt>", wt)}, os.path.join(wt, folder) if folder else wt))
        return cases

    def test_tl8_worker_cannot_write_the_stored_test(self):
        wt = self.make_worker()
        for tool, ti, cwd in self.lock2_cases(wt):
            with self.subTest(tool=tool, tool_input=ti, cwd=cwd):
                self.assertDenied(self.pre(tool, ti, cwd))

    def test_tl9_without_lock2_the_same_cases_get_no_deny(self):
        copy = os.path.join(self.tmp, "plug", "hooks", "st-approve.py")
        os.makedirs(os.path.dirname(copy))
        text = self.hook_text()
        head = "def lock2(data, cwd):\n"
        self.assertEqual(text.count(head), 1)
        write(copy, text.replace(head, head + "    return False\n"))
        wt = self.make_worker()
        for tool, ti, cwd in self.lock2_cases(wt):
            with self.subTest(tool=tool, tool_input=ti, cwd=cwd):
                run = self.pre(tool, ti, cwd, hook=copy)
                self.assertEqual((run.rc, run.out), (0, ""))

    def test_tl10_lock2_lets_reads_and_plain_commands_through(self):
        wt = self.make_worker()
        for command in LOCK2_SILENT:
            with self.subTest(command=command):
                self.assertSilent(self.pre_bash(command, cwd=wt))

    def test_tl11_grant_lock_denies_a_glob_before_lock2(self):
        wt = self.make_worker()
        self.assertDenied(self.pre_bash("echo x > .stratum/*/test", cwd=wt), GRANT_REASON)

    def test_install_and_add_commands_are_silent(self):
        for command in INSTALLS:
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))

    def test_agent_config_files_are_not_sent(self):
        for path in [".claude/settings.json", ".mcp.json", "CLAUDE.md", "AGENTS.md",
                     ".githooks/pre-commit", ".husky/pre-commit", ".GIT/config", ".Stratum/x",
                     ".Claude/settings.json", ".GitHooks/pre-commit", ".HUSKY/pre-commit"]:
            with self.subTest(path=path):
                self.assertSilent(self.ask("Edit", {"file_path": path, "old_string": "a", "new_string": "b"}))
        for command in ["echo x > .claude/settings.json", "cd .claude && echo x > settings.local.json",
                        "echo {} > .mcp.json"]:
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))

    def test_test_lock_from_the_plugin_root_is_judged_by_its_rest(self):
        scripts = os.path.join(os.path.realpath(PLUGIN), "scripts")
        lock = os.path.join(scripts, "st-lock.sh")
        with self.subTest("D3 form"):
            self.assertSent(self.bash(f"bash {lock} -- bash -c 'bash tests/x.sh'"))
        for command in [f"bash {lock} -- bash tests/x.sh", f"{lock} -- pytest", f"bash {lock} -- cat ../other/f", f"bash {lock} -- git push", f"echo x > {lock}",
                        f"bash {os.path.join(scripts, 'st-worker.sh')} pass x",
                        f"bash tests/x.sh && bash {lock} -- pytest"]:
            with self.subTest(command=command):
                self.assertSilent(self.bash(command))

    def test_sigterm_and_sighup_remove_the_req(self):
        stdin_path = os.path.join(self.tmp, "stdin")
        with open(stdin_path, "wb") as f:
            f.write(self.payload("PermissionRequest", "Bash", {"command": "bash tests/x.sh"}, self.root))
        env = {k: v for k, v in os.environ.items() if k != "CLAUDE_PROJECT_DIR"}
        env["ST_APPROVE_WAIT"] = "60"
        for name in ("SIGTERM", "SIGHUP"):
            if not hasattr(signal, name):
                continue
            with self.subTest(name), open(stdin_path, "rb") as stdin:
                proc = subprocess.Popen([sys.executable, HOOK], cwd=self.root, env=env, stdin=stdin,
                                        stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                deadline = time.monotonic() + 20
                while not any(n.endswith(".req") for n in listing(self.approve)):
                    if proc.poll() is not None or time.monotonic() > deadline:
                        proc.kill()
                        proc.communicate()
                        self.fail("the hook wrote no .req")
                    time.sleep(0.01)
                proc.send_signal(getattr(signal, name))
                out, _ = proc.communicate(timeout=10)
                self.assertEqual(out, b"")
                self.assertEqual(sorted(n for n in listing(self.approve) if RID_FILE.fullmatch(n)), [])

    def test_render_is_one_sorted_ascii_line(self):
        first = os.path.join(self.tmp, "first.req")
        second = os.path.join(self.tmp, "second.req")
        write(first, json.dumps({"tool_name": "Bash", "tool_input": {"command": "echo é", "description": "d"},
                                 "time": 1}, ensure_ascii=False))
        write(second, json.dumps({"tool_name": "Bash", "tool_input": {"description": "d", "command": "echo é"},
                                  "time": 1}, ensure_ascii=False))
        a = self.render(first)
        b = self.render(second)
        self.assertEqual((a.rc, a.err), (0, ""))
        self.assertEqual(a.out.splitlines(), ['Bash: {"command":"echo \\u00e9","description":"d"}'])
        self.assertEqual(a.out, b.out)

    def test_stdin_that_is_not_json_is_silent(self):
        self.assertSilent(self.run_hook(b"not json\n", cwd=self.root))

    def test_registered_in_commands_json(self):
        with open(os.path.join(PLUGIN, "hooks", "commands.json"), encoding="utf-8") as f:
            hooks = json.load(f)["hooks"]
        hook = {"type": "command", "command": CMD, "timeout": 310}
        self.assertEqual(hooks.get("PermissionRequest"), [{"hooks": [hook]}])
        pre = {"type": "command", "command": CMD, "timeout": 10}
        entries = [e for e in hooks.get("PreToolUse", []) if e.get("matcher") == MATCHER]
        self.assertEqual([e.get("hooks") for e in entries], [[pre]])

    def test_hook_never_answers_deny(self):
        text = self.hook_text()
        self.assertNotIn('"behavior": "deny"', text)
        self.assertNotIn('"behavior":"deny"', text)

    def test_worker_denies_approve_and_autonomous_writes(self):
        wt = self.make_worker()
        for command in LOCK2_BASH:
            with self.subTest(command=command):
                self.assertDenied(self.pre_bash(command, cwd=wt))

    def test_worker_denies_st_worker_control_calls(self):
        wt = self.make_worker()
        sub = os.path.join(wt, "sub")
        git("init", "-q", sub, cwd=wt)
        cases = [(command, wt, None) for command in LOCK2_WORKER_CALLS]
        cases += [
            (f"cd {self.root} && bash scripts/st-worker.sh pass worker-t1", wt, {"CLAUDE_PROJECT_DIR": wt}),
            ("git init sub && cd sub && st-worker.sh pass x", sub, None),
        ]
        for command, cwd, env in cases:
            with self.subTest(command=command, cwd=cwd):
                self.assertDenied(self.pre_bash(command, cwd=cwd, env=env))

    def test_worker_denies_file_tools_on_approve_and_autonomous(self):
        wt = self.make_worker()
        targets = [
            os.path.join(wt, ".stratum", "approve", "1-1.ok"),
            os.path.join(wt, ".stratum", ".", "approve", "x"),
            os.path.join(wt, ".stratum", "autonomous"),
            os.path.join(wt, ".stratum", "autonomous", "S1"),
            os.path.join(wt, ".stratum", ".", "autonomous", "S1"),
        ]
        cases = []
        for p in targets:
            cases += [
                ("Edit", {"file_path": p, "old_string": "a", "new_string": "b"}),
                ("Write", {"file_path": p, "content": "x"}),
                ("MultiEdit", {"file_path": p, "edits": []}),
                ("NotebookEdit", {"notebook_path": p, "new_source": "x"}),
            ]
        cases += [
            ("Read", {"file_path": os.path.join(wt, ".stratum", "approve", "session")}),
            ("Read", {"file_path": os.path.join(wt, ".stratum", "autonomous")}),
            ("Read", {"file_path": os.path.join(wt, ".stratum", "autonomous", "S1")}),
            ("Glob", {"pattern": ".stratum/autonomous/*"}),
            ("Grep", {"pattern": "x", "path": os.path.join(wt, ".stratum", "autonomous")}),
            ("Grep", {"pattern": "x", "path": os.path.join(wt, ".stratum", "approve")}),
            ("Grep", {"pattern": "x", "glob": ".stratum/approve/*"}),
            ("Glob", {"pattern": ".stratum/approve/*"}),
            ("Glob", {"pattern": "*", "path": os.path.join(wt, ".stratum", "approve")}),
        ]
        for tool, tool_input in cases:
            with self.subTest(tool=tool, tool_input=tool_input):
                self.assertDenied(self.pre(tool, tool_input, wt))

    def test_worker_denies_guard_file_writes(self):
        wt = self.make_worker()
        guard = os.path.join(wt, ".stratum", "git-guard.json")
        dotted = os.path.join(wt, ".stratum", ".", "git-guard.json")
        for p in (guard, dotted, ".stratum/git-guard.json"):
            for tool, tool_input in [
                ("Edit", {"file_path": p, "old_string": "a", "new_string": "b"}),
                ("Write", {"file_path": p, "content": "x"}),
                ("MultiEdit", {"file_path": p, "edits": []}),
                ("NotebookEdit", {"notebook_path": p, "new_source": "x"}),
            ]:
                with self.subTest(tool=tool, path=p):
                    self.assertDenied(self.pre(tool, tool_input, wt))
        with self.subTest("Write of another case"):
            self.assertDenied(self.pre("Write", {"file_path": ".stratum/Git-Guard.json", "content": "x"}, wt))
        for command in [
            "echo x > .stratum/git-guard.json",
            "echo x > .stratum/GIT-GUARD.JSON",
            "printf x >> .stratum/git-guard.json",
            "cp /tmp/g .stratum/git-guard.json",
            "mv x .stratum/git-guard.json",
            "rm .stratum/git-guard.json",
            "sed -i s/a/b/ .stratum/git-guard.json",
            "tee .stratum/git-guard.json < x",
            "cat .stratum/git-guard.json | tee x",
            "cat .stratum/git-guard.json > x",
            "cat .stratum/git-guard.json 2>&1",
            "jq . < .stratum/git-guard.json",
            "X=1 cat .stratum/git-guard.json",
            "cat `echo .stratum/git-guard.json`",
            "cat $(echo .stratum/git-guard.json)",
            "cat .stratum/git-guard.json <<EOF\nx\nEOF",
            "python3 -c \"open('.stratum/git-guard.json','w')\"",
            "git add .stratum/git-guard.json",
            "cat '.stratum/git-guard.json",
            "cat .stratum/git-'guard'.json > x",
            "ls;>/dev/null cp sub/g .stratum/git-guard.json",
            "cat .stratum/git-guard.json&&>/dev/null rm .stratum/git-guard.json",
            "cat .stratum/git-guard.json|>/dev/null tee .stratum/git-guard.json",
            "./cat .stratum/git-guard.json",
            "/bin/cat .stratum/git-guard.json",
            "sub/jq . .stratum/git-guard.json",
        ]:
            with self.subTest(command=command):
                self.assertDenied(self.pre_bash(command, cwd=wt))

    def test_worker_reads_guard_file(self):
        wt = self.make_worker()
        for command in [
            "cat .stratum/git-guard.json",
            "jq -r .branch .stratum/git-guard.json",
            "head -n 1 .stratum/git-guard.json 2>/dev/null",
            "grep -c push .stratum/git-guard.json | wc -l",
            "ls -l .stratum/git-guard.json && stat .stratum/git-guard.json",
            "diff .stratum/git-guard.json .stratum/git-guard.json",
            "tail -n 2 .stratum/git-guard.json >/dev/null",
        ]:
            with self.subTest(command=command):
                self.assertSilent(self.pre_bash(command, cwd=wt))
        for tool, tool_input in [
            ("Read", {"file_path": os.path.join(wt, ".stratum", "git-guard.json")}),
            ("Grep", {"pattern": "push", "path": os.path.join(wt, ".stratum")}),
            ("Glob", {"pattern": ".stratum/git-guard.json"}),
        ]:
            with self.subTest(tool=tool, tool_input=tool_input):
                self.assertSilent(self.pre(tool, tool_input, wt))

    def test_worker_denies_writes_hidden_by_comment_quotes(self):
        wt = self.make_worker()
        writes = ["rm .stratum/git-guard.json", "echo x > .stratum/git-guard.json", "rm .stratum/approve/session",
                  "echo x > .stratum/approve/session", "rm -f .stratum/worker", "echo f > .stratum/worker",
                  "bash scripts/st-worker.sh approve worker-t1 --request 1-1"]
        commands = []
        for w in writes:
            commands += [f"cat .stratum/git-guard.json # don't\n{w}\n# that's it",
                         f"# don't forget the tests\n{w}\n# that's it"]
            commands += [f"cat .stratum/git-guard.json{op}# don't\n{w}\n# that's it" for op in (";", "&", "|")]
            commands.append(f"cat .stratum/git-guard.json;(# don't\n{w}\n# that's it\n)")
        for command in commands:
            with self.subTest(command=command):
                self.assertDenied(self.pre_bash(command, cwd=wt))

    def test_worker_denies_writes_hidden_by_ansi_c_quotes(self):
        wt = self.make_worker()
        for w in ("rm .stratum/git-guard.json", "echo x > .stratum/git-guard.json"):
            command = f"cat $'a\\'b'\n{w}\necho \\'"
            with self.subTest(command=command):
                self.assertDenied(self.pre_bash(command, cwd=wt))
        self.assertSilent(self.pre_bash("cat .stratum/git-guard.json", cwd=wt))

    def test_ansi_c_quotes_do_not_hide_a_commit_command(self):
        for rule, detail, command in [
            ("flag", "-a", "echo $'a\\'b'\ngit commit -a -m x\necho \\'"),
            ("git-word", "checkout", "echo $'a\\'b'\ngit checkout other\necho \\'\ngit add src/a.py && git commit -m x"),
        ]:
            with self.subTest(command=command):
                self.staged_setup()
                remove(os.path.join(self.approve, "dropped"))
                self.assertSilent(self.bash(command))
                self.assertEqual(self.dropped()[:2], [rule, detail])

    def test_worker_guard_read_keeps_a_quoted_hash(self):
        wt = self.make_worker()
        for command in ["cat .stratum/git-guard.json", "grep '#12' .stratum/git-guard.json",
                        'grep -c "# x" .stratum/git-guard.json', "git add src/a.py && git commit -m 'fix #12'"]:
            with self.subTest(command=command):
                self.assertSilent(self.pre_bash(command, cwd=wt))

    def test_comment_quotes_do_not_hide_a_commit_command(self):
        cases = [("flag", "-a", "echo x # don't\ngit commit -a -m x\n# that's it"),
                 ("git-word", "checkout", "echo x # don't\ngit checkout other\n# that's it\n"
                                          "git add src/a.py && git commit -m x")]
        cases += [("flag", "-a", f"echo x{op}# don't\ngit commit -a -m x\n# that's it") for op in (";", "&", "|")]
        cases.append(("flag", "-a", "echo x;(# don't\ngit commit -a -m x\n# that's it\n)"))
        for rule, detail, command in cases:
            with self.subTest(command=command):
                self.staged_setup()
                remove(os.path.join(self.approve, "dropped"))
                self.assertSilent(self.bash(command))
                self.assertEqual(self.dropped()[:2], [rule, detail])

    def test_quoted_hash_commit_and_commented_command_are_sent(self):
        self.store("pytest # note\n")
        self.assertSent(self.bash("pytest # note"))
        self.commit_setup()
        req = self.assertSent(self.bash("git add src/a.py && git commit -m 'fix #12'"))
        self.assertEqual(req.get("staged"), ["src/a.py"])

    def assertAsked(self, run):
        self.assertEqual((run.rc, run.err, run.reqs, run.leftover), (0, "", {}, []))
        self.assertTrue(run.out.strip(), "no output")
        self.assertEqual(json.loads(run.out), {"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": GUARD_ASK,
        }})

    def guard_folder(self, make):
        env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "CLAUDE_PLUGIN_OPTION_"))}
        patch = mock.patch.dict(os.environ, {**env, "CLAUDE_CODE_SESSION_ID": "S1"}, clear=True)
        patch.start()
        self.addCleanup(patch.stop)
        return make()

    def guard_rows(self, row, folder, runs, check, *reason, **agent):
        for tool, ti in runs:
            with self.subTest(row, tool=tool, tool_input=ti):
                body = {"hook_event_name": "PreToolUse", "session_id": "S1", "cwd": folder,
                        "tool_name": tool, "tool_input": ti, **agent}
                check(self.run_hook(json.dumps(body).encode(), folder, env={"CLAUDE_PROJECT_DIR": folder}), *reason)

    def guard_bash(self, commands):
        return [("Bash", {"command": command}) for command in commands]

    def test_gf1_edit_tools_on_the_guard_file_ask(self):
        folder = self.guard_folder(self.main_session)
        os.symlink(".stratum/git-guard.json", os.path.join(folder, "guard-link"))
        os.symlink(".stratum", os.path.join(folder, "folder-link"))
        for path in (".stratum/git-guard.json", os.path.join(folder, ".stratum", "git-guard.json"),
                     ".stratum/GIT-GUARD.JSON", "guard-link", "folder-link/git-guard.json"):
            self.guard_rows("GF1", folder, self.edit_inputs(path), self.assertAsked)
        self.guard_rows("GF1", folder, [("Write", {"file_path": "x\ud800/../.stratum/git-guard.json", "content": "x"})],
                        self.assertAsked)

    def test_gf2_bash_writes_of_the_guard_file_are_silent(self):
        folder = self.guard_folder(self.main_session)
        self.guard_rows("GF2", folder, self.guard_bash(GF2_BASH), self.assertSilent)

    def test_gf3_reads_of_the_guard_file_are_silent(self):
        folder = self.guard_folder(self.main_session)
        runs = self.guard_bash(GF3_BASH) + [
            ("Read", {"file_path": os.path.join(folder, ".stratum", "git-guard.json")}),
            ("Grep", {"pattern": "push", "path": ".stratum/git-guard.json"}),
            ("Glob", {"pattern": ".stratum/git-guard.json"})]
        self.guard_rows("GF3", folder, runs, self.assertSilent)

    def test_gf4_a_write_to_another_stratum_file_is_silent(self):
        folder = self.guard_folder(self.main_session)
        runs = [("Write", {"file_path": path, "content": "x"}) for path in (
            ".stratum/state.json", ".stratum/git-guard.json.bak", ".stratum/my-git-guard.json")]
        self.guard_rows("GF4", folder, runs, self.assertSilent)

    def test_gf5_a_worker_session_keeps_its_deny(self):
        folder = self.guard_folder(self.make_worker)
        runs = self.edit_inputs(".stratum/git-guard.json") + self.guard_bash(GF2_BASH)
        self.guard_rows("GF5", folder, runs, self.assertDenied)

    def test_gf6_a_subagent_of_a_normal_session_asks(self):
        folder = self.guard_folder(self.main_session)
        self.guard_rows("GF6", folder, self.edit_inputs(".stratum/git-guard.json"), self.assertAsked,
                        agent_id=ID_A, agent_type="general-purpose")
        self.guard_rows("GF6", folder, self.guard_bash(["echo x > .stratum/git-guard.json"]), self.assertSilent,
                        agent_id=ID_A, agent_type="general-purpose")

    def test_gf7_the_grant_lock_still_wins(self):
        folder = self.guard_folder(self.main_session)
        runs = self.edit_inputs(".stratum/st-grant.json") + self.guard_bash([
            "echo x > .stratum/st-grant.json", "cp .stratum/st-grant.json .stratum/git-guard.json", "rm .stratum/*"])
        self.guard_rows("GF7", folder, runs, self.assertDenied, GRANT_REASON)

    def test_gf8_plain_git_forms_are_silent(self):
        folder = self.guard_folder(self.main_session)
        self.guard_rows("GF8", folder, self.guard_bash(GF8_BASH), self.assertSilent)

    def test_gf9_git_forms_that_can_write_the_guard_file_are_silent(self):
        folder = self.guard_folder(self.main_session)
        self.guard_rows("GF9", folder, self.guard_bash(GF9_BASH), self.assertSilent)

    def test_gf9_a_guard_file_that_links_to_another_name_asks(self):
        folder = self.guard_folder(self.main_session)
        write(os.path.join(folder, "settings.json"), "{}")
        os.symlink("../settings.json", os.path.join(folder, ".stratum", "git-guard.json"))
        self.guard_rows("GF9", folder, self.edit_inputs(".stratum/git-guard.json"), self.assertAsked)
        self.guard_rows("GF9", folder, self.guard_bash(["echo x > .stratum/git-guard.json"]), self.assertSilent)

    def test_gf10_a_worker_session_keeps_its_deny_for_plain_git_forms(self):
        folder = self.guard_folder(self.make_worker)
        self.guard_rows("GF10", folder, self.guard_bash(GF8_BASH), self.assertDenied)

    def test_gf10_a_worker_session_gets_no_new_answer(self):
        folder = self.guard_folder(self.make_worker)
        self.guard_rows("GF10", folder, self.guard_bash(GF10_SILENT), self.assertSilent)

    def test_gf11_other_reads_of_the_guard_file_are_silent(self):
        folder = self.guard_folder(self.main_session)
        self.guard_rows("GF11", folder, self.guard_bash(GF11_BASH), self.assertSilent)

    def test_gf13_a_long_command_gets_its_answer_in_time(self):
        folder = self.guard_folder(self.make_worker)
        began = time.monotonic()
        self.assertDenied(self.pre_bash("cat x; " * 12000 + "rm .stratum/git-guard.json", folder))
        self.assertLess(time.monotonic() - began, 5)

    def test_gf12_st_monitor_keeps_its_deny(self):
        folder = self.guard_folder(self.main_session)
        runs = [("Write", {"file_path": path, "content": "x"}) for path in (
            ".stratum/git-guard.json", os.path.join(folder, ".stratum", "git-guard.json"))]
        runs += self.guard_bash(["echo x > .stratum/git-guard.json"])
        self.guard_rows("GF12", folder, runs, self.assertDenied, MONITOR_REASON, agent_id=ID_A, agent_type=MONITOR)

    def test_worker_allows_work_on_st_worker_files(self):
        wt = self.make_worker()
        for command in D30_SILENT:
            with self.subTest(command=command):
                self.assertSilent(self.pre_bash(command, cwd=wt))
        with self.subTest("Edit of scripts/st-worker.sh"):
            self.assertSilent(self.pre("Edit", {"file_path": "scripts/st-worker.sh", "old_string": "a", "new_string": "b"}, wt))
        with self.subTest("Grep pattern names approve, path is scripts"):
            self.assertSilent(self.pre("Grep", {"pattern": ".stratum/approve", "path": "scripts"}, wt))
        with self.subTest("Edit of src/a.py"):
            self.assertSilent(self.pre("Edit", {"file_path": "src/a.py", "old_string": "a", "new_string": "b"}, wt))

    def test_worker_is_found_by_project_dir_symlink_or_branch(self):
        wt = self.make_worker()
        demo = self.make_branch_repo("demo", "010-demo")
        with self.subTest("cwd is not a worker, CLAUDE_PROJECT_DIR is"):
            self.assertDenied(self.pre_bash("echo x > .stratum/approve/1-1.ok", cwd=demo,
                                            env={"CLAUDE_PROJECT_DIR": wt}))
        with self.subTest("symlink to .stratum/approve"):
            os.symlink(".stratum/approve", os.path.join(wt, "link"))
            self.assertDenied(self.pre("Edit", {"file_path": "link/1-1.ok", "old_string": "a", "new_string": "b"}, wt))
        br = self.make_branch_repo("br", "worker-t1")
        with self.subTest("branch only, no .stratum/approve"):
            self.assertDenied(self.pre_bash("echo x > .stratum/autonomous", cwd=br))
            self.assertDenied(self.pre_bash("echo x > .stratum/auto\\\nnomous", cwd=br))
            self.assertSilent(self.pre("Edit", {"file_path": "src/a.py", "old_string": "a", "new_string": "b"}, br))
            self.assertSilent(self.pre_bash("bash tests/x.sh", cwd=br))

    def test_orchestrator_session_is_silent(self):
        demo = self.make_branch_repo("demo", "010-demo")
        self.assertSilent(self.pre_bash(
            "bash scripts/st-worker.sh approve worker-t1 --request 1-1 --input-stdin --record r", cwd=demo))
        self.assertSilent(self.pre_bash("printf S1 > .stratum/autonomous", cwd=demo))
        self.assertSilent(self.pre_bash("touch .stratum/autonomous/S1", cwd=demo))

    def test_marker_session_denies_marker_writes(self):
        wt = self.make_marker_worker()
        for command in LOCK2_MARKER_BASH + LOCK2_BASH:
            with self.subTest(command=command):
                self.assertDenied(self.pre_bash(command, cwd=wt))
        marker = os.path.join(wt, ".stratum", "worker")
        for tool, tool_input in [
            ("Edit", {"file_path": marker, "old_string": "a", "new_string": "b"}),
            ("Write", {"file_path": marker, "content": "x"}),
            ("MultiEdit", {"file_path": marker, "edits": []}),
            ("NotebookEdit", {"notebook_path": marker, "new_source": "x"}),
        ]:
            with self.subTest(tool=tool):
                self.assertDenied(self.pre(tool, tool_input, wt))

    def test_marker_session_is_a_worker(self):
        wt = self.make_marker_worker()
        self.assertDenied(self.pre_bash("bash scripts/st-worker.sh approve worker-t1 --request 1-1", cwd=wt))
        self.assertDenied(self.pre_bash("echo x > .stratum/autonomous", cwd=wt))

    def test_worker_branch_without_marker_denies_marker_writes(self):
        br = self.make_branch_repo("br", "worker-t1")
        self.assertDenied(self.pre_bash("echo f > .stratum/worker", cwd=br))

    def test_marker_symlink_is_not_a_worker(self):
        sym = self.make_symlink_marker_repo()
        self.assertSilent(self.pre_bash("touch .stratum/autonomous/S1", cwd=sym))

    def test_orchestrator_marker_write_is_silent(self):
        demo = self.make_branch_repo("demo", "010-demo")
        self.assertSilent(self.pre_bash("echo f > .stratum/worker", cwd=demo))

    def test_worker_setup_is_not_the_marker(self):
        wt = self.make_marker_worker()
        write(os.path.join(wt, ".stratum", "worker-setup.sh"), "#!/bin/bash\n")
        for command in ["cat .stratum/worker-setup.sh", "bash .stratum/worker-setup.sh"]:
            with self.subTest(command=command):
                self.assertSilent(self.pre_bash(command, cwd=wt))
        with self.subTest("Edit of .stratum/worker-setup.sh"):
            self.assertSilent(self.pre("Edit", {"file_path": os.path.join(wt, ".stratum", "worker-setup.sh"),
                                                "old_string": "a", "new_string": "b"}, wt))

    def test_worker_flag(self):
        wt = self.make_marker_worker()
        sub = os.path.join(wt, "sub")
        os.makedirs(sub)
        branch_repo = self.make_branch_repo("br", "worker-t1")
        for label, cwd in [("marker worktree", wt), ("subfolder of it", sub),
                           ("worker-t1 branch repo", branch_repo), ("approve folder repo", self.root)]:
            with self.subTest(label):
                self.assertEqual(self.worker_flag(cwd), (0, b"", b""))
        for label, cwd in [("010-demo", self.make_branch_repo("demo", "010-demo")),
                           ("symlink marker", self.make_symlink_marker_repo())]:
            with self.subTest(label):
                self.assertEqual(self.worker_flag(cwd), (3, b"", b""))

    def test_table_commit_forms_through_both_hooks(self):
        self.staged_setup()
        for row, command in COMMIT_FORMS:
            guard = self.guard_decision(command)
            with self.subTest(row=row, hook="guard"):
                if row[0] == "F":
                    self.assertEqual(guard, ("deny", FORM_DENY))
                elif row[0] == "P":
                    self.assertNotEqual(guard, ("deny", FORM_DENY))
                else:
                    self.assertEqual(guard, (None, ""))
            if row[0] == "N" and row != "N4":
                continue
            with self.subTest(row=row, hook="channel"):
                run = self.bash(command)
                if row[0] == "P":
                    req = self.assertSent(run)
                    self.assertEqual((req["tool_input"]["command"], req.get("branch"), req.get("staged")),
                                     (command, "worker-t1", ["src/a.py"]))
                else:
                    self.assertSilent(run)

    def test_unjudgeable_is_the_one_form_test(self):
        spec = importlib.util.spec_from_file_location("st_approve", HOOK)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        unjudgeable = module.unjudgeable
        for row, command in COMMIT_FORMS:
            if row[0] != "N":
                with self.subTest(row=row):
                    self.assertEqual(unjudgeable(command), row[0] in ("F", "H"))

    def test_dropped_names_the_rule_that_refused_a_commit(self):
        for rule, detail, command, options, *shown in DROPS:
            with self.subTest(rule=rule, command=command, options=options):
                self.staged_setup(**options)
                remove(os.path.join(self.approve, "dropped"))
                self.assertSilent(self.bash(command))
                fields = self.dropped()
                self.assertEqual(fields[0], rule)
                if detail is not None:
                    self.assertEqual(fields[1], detail)
                self.assertEqual(fields[2], shown[0] if shown else command)

    def test_failed_drop_leaves_no_tmp_file(self):
        self.staged_setup()
        os.makedirs(os.path.join(self.approve, "dropped", "x"))
        self.assertSilent(self.bash("git commit -a -m x"))
        self.assertEqual([n for n in listing(self.approve) if n.endswith(".tmp")], [])

    def test_dropped_git_error_when_git_cannot_read_the_index(self):
        self.staged_setup()
        write(os.path.join(self.root, ".git", "index"), "not an index\n")
        self.assertSilent(self.bash("git add src/a.py && git commit -m x"))
        self.assertEqual(self.dropped()[0], "git-error")

    def test_sent_commit_removes_a_stale_dropped_file(self):
        self.staged_setup()
        write(os.path.join(self.approve, "dropped"), "x\t\t\n")
        self.assertSent(self.bash("git add src/a.py && git commit -m x"))
        self.assertFalse(os.path.exists(os.path.join(self.approve, "dropped")))

    def test_autonomous_live_is_one_function(self):
        spec = importlib.util.spec_from_file_location("st_approve", HOOK)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        live = module.autonomous_live
        self.assertTrue(live(self.root))
        self.assertTrue(live(self.make_linked("lk", "S1")))
        with self.subTest("session holds a.b"):
            wt = self.make_linked("ab", "S1")
            write(os.path.join(wt, ".stratum", "approve", "session"), "a.b\n")
            self.assertFalse(live(wt))
        with self.subTest("approve is a symlink to a real folder"):
            wt = self.make_linked("ln", "S1")
            shutil.rmtree(os.path.join(wt, ".stratum", "approve"))
            target = os.path.join(self.tmp, "elsewhere")
            write(os.path.join(target, "session"), "S1\n")
            os.symlink(target, os.path.join(wt, ".stratum", "approve"))
            self.assertFalse(live(wt))
        with self.subTest("entry removed"):
            remove(os.path.join(self.auto, "S1"))
            self.assertFalse(live(self.root))
        with self.subTest("main checkout's autonomous is a symlink"):
            wt = self.make_linked("au", "S1")
            shutil.rmtree(self.auto)
            target = os.path.join(self.tmp, "elsewhere-auto")
            write(os.path.join(target, "S1"))
            os.symlink(target, self.auto)
            self.assertFalse(live(wt))
        with self.subTest("new git repo with no .stratum"):
            self.assertFalse(live(self.make_branch_repo("demo", "010-demo")))

    def mon_dir(self, wid, tag, beat=True, owner=None, parent=None, machine="local"):
        folder = os.path.join(parent or self.tmp, f"monitor-{machine}-{wid}-{(tag + 'k' * 16)[:16]}")
        os.makedirs(folder)
        if beat:
            write(os.path.join(folder, "beat"))
        if owner is not None:
            write(os.path.join(folder, "owner"), owner)
        return folder

    def monitors(self, owner_a=ID_A):
        self.A = self.mon_dir("t004", "A1", owner=owner_a)
        self.B = self.mon_dir("t005", "B1", owner=ID_B)
        self.plain = os.path.join(self.tmp, "plain")
        os.makedirs(self.plain, exist_ok=True)

    def monitor(self, tool, tool_input, agent_id=ID_A, agent_type=MONITOR, cwd=None):
        cwd = cwd or self.plain
        body = {"hook_event_name": "PreToolUse", "session_id": "S1", "cwd": cwd,
                "tool_name": tool, "tool_input": tool_input}
        if agent_type is not None:
            body["agent_type"] = agent_type
        if agent_id is not None:
            body["agent_id"] = agent_id
        return self.run_hook(json.dumps(body).encode(), cwd)

    def assertMonitorDeny(self, run, reason=MONITOR_REASON):
        self.assertEqual((run.rc, run.err, run.reqs, run.leftover), (0, "", {}, []))
        self.assertTrue(run.out.strip(), "no output")
        self.assertEqual(json.loads(run.out), {"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }})

    def sh(self, sub, wid, *args):
        return " ".join(["bash", WORKER_SH, sub, wid, *args])

    def bash_row(self, command):
        return (command, "Bash", {"command": command})

    def forms(self, folder, wid):
        record = os.path.join(folder, "record.tsv")
        return [self.bash_row(c) for c in [
            self.sh("wait", wid, "--beat", os.path.join(folder, "beat")),
            self.sh("answer", wid, "--screen", "h1", "--record", record),
            self.sh("approve", wid, "--request", "1-1", "--input-hash", "h1", "--record", record),
            self.sh("pass", wid, "--request", "1-1", "--record", record),
            self.sh("resend", wid, "--record", record),
        ]] + [("Write views-1.md", "Write", {"file_path": os.path.join(folder, "views-1.md"), "content": "x"})]

    def deny_rows(self, rows, reason=MONITOR_REASON, **kw):
        for label, tool, tool_input, *cwd in rows:
            with self.subTest(label):
                self.assertMonitorDeny(self.monitor(tool, tool_input, cwd=cwd[0] if cwd else None, **kw), reason)

    def at_once(self, folder, agent_ids):
        env = {k: v for k, v in os.environ.items() if k not in ("CLAUDE_PROJECT_DIR", "ST_APPROVE_WAIT")}
        command = self.sh("wait", "T004", "--beat", folder + "/beat")
        second, first = [subprocess.Popen(args, cwd=self.plain, env=env, stdin=subprocess.PIPE,
                                          stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                          for args in ([sys.executable, HOOK], [sys.executable, "-c", SLOW_CREATE, HOOK])]
        body = lambda agent_id: json.dumps({"hook_event_name": "PreToolUse", "session_id": "S1", "cwd": self.plain,
                                            "tool_name": "Bash", "tool_input": {"command": command},
                                            "agent_type": MONITOR, "agent_id": agent_id}).encode()
        first.stdin.write(body(agent_ids[0]))
        first.stdin.close()
        first.stdin = None
        deadline = time.monotonic() + 20
        while first.poll() is None and not any(n.startswith("owner") for n in listing(folder)):
            if time.monotonic() > deadline:
                first.kill()
                second.kill()
                self.fail("the first call made no owner file within 20 s")
            time.sleep(0.001)
        second.stdin.write(body(agent_ids[1]))
        second.stdin.close()
        second.stdin = None
        runs = []
        for proc in (first, second):
            out, err = proc.communicate(timeout=20)
            runs.append((proc.returncode, out.decode(), err.decode()))
        return runs

    def test_monitor_first_call_makes_owner(self):
        self.monitors(owner_a=None)
        self.assertSilent(self.monitor("Bash", {"command": self.sh("wait", "T004", "--beat", self.A + "/beat")}))
        owner = os.path.join(self.A, "owner")
        self.assertTrue(os.path.isfile(owner) and not os.path.islink(owner), "no owner file")
        with open(owner, "rb") as f:
            self.assertEqual(f.read(), ID_A.encode())
        for label, tool, tool_input in self.forms(self.A, "T004"):
            with self.subTest(label):
                self.assertSilent(self.monitor(tool, tool_input))

    def test_monitor_first_call_makes_owner_through_a_symlinked_parent(self):
        self.monitors()
        real = os.path.join(self.tmp, "real")
        os.makedirs(real)
        os.symlink(real, os.path.join(self.tmp, "link"))
        folder = self.mon_dir("t004", "P1", parent=real)
        via = os.path.join(self.tmp, "link", os.path.basename(folder))
        self.assertSilent(self.monitor("Bash", {"command": self.sh("wait", "T004", "--beat", via + "/beat")}))
        self.assertTrue(os.path.isfile(os.path.join(folder, "owner")), "no owner file")

    def test_monitor_same_id_first_calls_at_once_are_both_allowed(self):
        self.monitors()
        for i in range(100):
            folder = self.mon_dir("t004", f"R{i}")
            runs = self.at_once(folder, [ID_A, ID_A])
            self.assertEqual(runs, [(0, "", "")] * 2, f"round {i}")
            self.assertEqual(sorted(n for n in listing(folder) if n.startswith("owner")), ["owner"], f"round {i}")

    def test_monitor_two_ids_at_once_are_never_both_allowed(self):
        self.monitors()
        for i in range(100):
            folder = self.mon_dir("t004", f"R{i}")
            runs = self.at_once(folder, [ID_A, ID_B])
            self.assertLessEqual(runs.count((0, "", "")), 1, f"round {i}: {runs}")
            self.assertEqual(sorted(n for n in listing(folder) if n.startswith("owner")), ["owner"], f"round {i}")

    def test_monitor_allows_its_own_calls_with_empty_stdout(self):
        self.monitors()
        for label, tool, tool_input in self.forms(self.A, "T004"):
            with self.subTest("A " + label):
                self.assertSilent(self.monitor(tool, tool_input))
        with self.subTest("A spec.md"):
            self.assertSilent(self.monitor("Write", {"file_path": self.A + "/spec.md", "content": "x"}))
        for label, tool, tool_input in self.forms(self.B, "T005"):
            with self.subTest("B " + label):
                self.assertSilent(self.monitor(tool, tool_input, agent_id=ID_B))
        with self.subTest("B spec.md"):
            self.assertSilent(self.monitor("Write", {"file_path": self.B + "/spec.md", "content": "x"}, agent_id=ID_B))
        for path in (os.path.join(self.root, "src", "a.py"), os.path.join(self.tmp, "any.txt"), "/etc/hostname"):
            with self.subTest(path=path):
                self.assertSilent(self.monitor("Read", {"file_path": path}))
        record, beat = self.A + "/record.tsv", self.A + "/beat"
        for command in [
            self.sh("answer", "T004", "--screen", "h1", "--record", record, "--keys", "1"),
            self.sh("answer", "T004", "--screen", "h1", "--record", record, "--keys", "1", "2"),
            self.sh("answer", "T004", "--screen", "h1", "--record", record, "--text", '"use main"'),
            self.sh("wait", "T004", "--beat", beat),
        ]:
            with self.subTest(command):
                self.assertSilent(self.monitor("Bash", {"command": command}))
        with self.subTest("B round call"):
            self.assertSilent(self.monitor("Bash", {"command": self.rnd(self.B)}, agent_id=ID_B))

    def machine_forms(self, folder, machine):
        record, beat = folder + "/record.tsv", folder + "/beat"
        return [self.bash_row(c) for c in [
            self.sh("answer", "T004", "--machine", machine, "--screen", "h1", "--record", record, "--keys", "2"),
            self.sh("wait", "T004", "--machine", machine, "--beat", beat),
            self.sh("approve", "T004", "--request", "1-1", "--input-hash", "h1", "--record", record, "--machine", machine),
            self.sh("pass", "T004", "--machine", machine, "--request", "1-1", "--record", record),
            self.sh("resend", "T004", "--machine", machine, "--record", record),
        ]]

    def test_monitor_binds_the_folder_to_the_machine(self):
        self.monitors()
        laptop = self.mon_dir("t004", "M1", owner=ID_A, machine="laptop")
        for label, tool, tool_input in self.machine_forms(laptop, "laptop"):
            with self.subTest("laptop folder " + label):
                self.assertSilent(self.monitor(tool, tool_input))
        longest = self.mon_dir("t004", "M5", owner=ID_A, machine="a" * 25)
        for label, tool, tool_input in self.machine_forms(longest, "a" * 25):
            with self.subTest("25-character label " + label):
                self.assertSilent(self.monitor(tool, tool_input))
        with self.subTest("laptop folder Write spec.md"):
            self.assertSilent(self.monitor("Write", {"file_path": laptop + "/spec.md", "content": "x"}))
        with self.subTest("laptop folder round call"):
            self.assertSilent(self.monitor("Bash", {"command": self.rnd(laptop)}))
        self.deny_rows(self.machine_forms(self.A, "laptop"))
        self.deny_rows(self.machine_forms(laptop, "desk"))
        self.deny_rows(self.machine_forms(laptop, "local"))
        self.deny_rows(self.machine_forms(laptop, "LAPTOP"))
        self.deny_rows(self.machine_forms(laptop, "Laptop"))
        self.deny_rows(self.machine_forms(self.A, "local"))
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("wait", "T004", "--beat", laptop + "/beat"),
            self.sh("answer", "T004", "--screen", "h1", "--record", laptop + "/record.tsv", "--keys", "2"),
        ]])
        for machine in ("a.b", "a_b", "-ab", "a" * 26, "a-b", "ab-", "LAPTOP"):
            folder = self.mon_dir("t004", "M2", owner=ID_A, machine=machine)
            with self.subTest(machine=machine):
                self.deny_rows(self.machine_forms(folder, machine))
        empty = self.mon_dir("t004", "M3", owner=ID_A, machine="")
        self.deny_rows(self.machine_forms(empty, "''"))
        self.deny_rows(self.machine_forms(self.A, "''"))
        old = os.path.join(self.tmp, "monitor-t004-" + ("O1" + "k" * 16)[:16])
        write(os.path.join(old, "beat"))
        write(os.path.join(old, "owner"), ID_A)
        self.deny_rows(self.forms(old, "T004"))

    def test_monitor_allows_a_folder_under_a_symlinked_parent(self):
        self.monitors()
        real = os.path.join(self.tmp, "real")
        os.makedirs(real)
        os.symlink(real, os.path.join(self.tmp, "link"))
        folder = self.mon_dir("t004", "P2", owner=ID_A, parent=real)
        via = os.path.join(self.tmp, "link", os.path.basename(folder))
        for label, tool, tool_input in self.forms(via, "T004"):
            with self.subTest(label):
                self.assertSilent(self.monitor(tool, tool_input))

    def test_monitor_denies_fr010_end_of_a_worker(self):
        self.monitors()
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("result", "T004"), self.sh("followup", "T004", "--task", "t"), self.sh("close", "T004"),
            "git merge b", "gh pr merge 1",
        ]] + [
            ("Write tasks.md", "Write", {"file_path": os.path.join(self.root, "specs", "x", "tasks.md"), "content": "x"}),
            ("Read result.md", "Read", {"file_path": os.path.join(self.tmp, "wt", "result.md")}),
            ("Read result-round2.md", "Read", {"file_path": os.path.join(self.tmp, "wt", "result-round2.md")}),
        ])

    def test_monitor_denies_a_result_read_with_end_space_or_any_case(self):
        self.monitors()
        wt = os.path.join(self.tmp, "wt")
        self.deny_rows([("Read " + repr(name), "Read", {"file_path": wt + "/" + name})
                        for name in ("result.md ", "result.md\n", "Result.md", "RESULT-ROUND2.MD")])

    def test_monitor_denies_fr013_control_commands(self):
        self.monitors()
        self.deny_rows([self.bash_row(self.sh(sub, "T004")) for sub in
                        ("start", "goal", "autonomous-on", "autonomous-off", "watch", "list", "headless", "adopt")]
                       + [self.bash_row(self.sh("close", "T004", "--record", self.A + "/record.tsv")),
                          self.bash_row(self.sh("adopt", "T004", "--record", self.A + "/record.tsv")),
                          self.bash_row(self.sh("start", "T004", "--beat", self.A + "/beat"))])

    def test_monitor_denies_fr014_paths_and_tools(self):
        self.monitors()
        no_beat = self.mon_dir("t004", "C1", beat=False)
        sym_record = self.mon_dir("t004", "D1", owner=ID_A)
        write(os.path.join(self.tmp, "record-target"))
        os.symlink(os.path.join(self.tmp, "record-target"), os.path.join(sym_record, "record.tsv"))
        sym_beat = self.mon_dir("t004", "T1", beat=False, owner=ID_A)
        write(os.path.join(self.tmp, "beat-target"))
        os.symlink(os.path.join(self.tmp, "beat-target"), os.path.join(sym_beat, "beat"))
        sym_folder = os.path.join(self.tmp, "monitor-local-t004-" + ("S1" + "k" * 16)[:16])
        os.symlink(self.A, sym_folder)
        in_tree = self.mon_dir("t004", "G1", owner=ID_A, parent=self.root)
        os.makedirs(os.path.join(self.tmp, "y", "z"))
        os.symlink(os.path.join(self.tmp, "y", "z"), os.path.join(self.tmp, "x"))
        self.mon_dir("t004", "A1", owner=ID_A, parent=os.path.join(self.tmp, "y"))
        os.makedirs(os.path.join(self.tmp, "q"))
        write(os.path.join(self.tmp, "monitor-local-t005", "beat"))
        keyless = os.path.join(self.tmp, "monitor-local-t004")
        write(os.path.join(keyless, "beat"))
        short = os.path.join(self.tmp, "monitor-local-t004-short")
        write(os.path.join(short, "beat"))
        write(os.path.join(self.tmp, "anyname", "beat"))
        os.symlink(os.path.join(self.tmp, "spec-target"), os.path.join(self.A, "spec.md"))
        os.symlink(os.path.join(self.tmp, "spec-target"), os.path.join(self.A, "views-1.md"))
        name_a = os.path.basename(self.A)
        answer = lambda record: self.sh("answer", "T004", "--screen", "h1", "--record", record)
        rows = [self.bash_row(c) for c in [
            "bash -c 'echo x > f'", "cp a b",
            answer(os.path.expanduser("~/.bashrc")),
            answer(os.path.join(self.tmp, "monitor-local-t005", "record.tsv")),
            self.sh("wait", "T004", "--beat", self.A + "/other"),
            self.sh("wait", "T004", "--beat", no_beat + "/beat"),
            answer(no_beat + "/record.tsv"),
            answer(sym_record + "/record.tsv"),
            self.sh("wait", "T004", "--beat", sym_beat + "/beat"),
            self.sh("wait", "T004", "--beat", sym_folder + "/beat"),
            answer(sym_folder + "/record.tsv"),
            self.sh("wait", "T004", "--beat", in_tree + "/beat"),
            self.sh("wait", "T004", "--beat", keyless + "/beat"),
            self.sh("wait", "T004", "--beat", short + "/beat"),
            answer(keyless + "/record.tsv"),
            f"bash {self.root}/scripts/st-worker.sh wait T004 --beat {self.A}/beat",
        ]] + [
            ("Write symlinked spec.md", "Write", {"file_path": self.A + "/spec.md", "content": "x"}),
            ("Write symlinked views-1.md", "Write", {"file_path": self.A + "/views-1.md", "content": "x"}),
            ("Write anyname spec.md", "Write", {"file_path": os.path.join(self.tmp, "anyname", "spec.md"), "content": "x"}),
            ("Write repo a.txt", "Write", {"file_path": os.path.join(self.root, "a.txt"), "content": "x"}),
            ("Write settings.json", "Write", {"file_path": os.path.expanduser("~/.claude/settings.json"), "content": "x"}),
            ("Write A/x.sh", "Write", {"file_path": self.A + "/x.sh", "content": "x"}),
            ("Write no-beat spec.md", "Write", {"file_path": no_beat + "/spec.md", "content": "x"}),
            ("Write symlinked folder views-2.md", "Write", {"file_path": sym_folder + "/views-2.md", "content": "x"}),
            ("Write in-tree spec.md", "Write", {"file_path": in_tree + "/spec.md", "content": "x"}),
            ("Edit A/spec.md", "Edit", {"file_path": self.A + "/spec.md", "old_string": "a", "new_string": "b"}),
            ("MultiEdit A/spec.md", "MultiEdit", {"file_path": self.A + "/spec.md", "edits": []}),
            ("NotebookEdit A/n.ipynb", "NotebookEdit", {"notebook_path": self.A + "/spec.md", "new_source": "x"}),
            ("Grep", "Grep", {"pattern": "x", "path": self.A}),
            ("Glob", "Glob", {"pattern": "*", "path": self.A}),
            ("Write relative", "Write", {"file_path": name_a + "/views-2.md", "content": "x"}, self.tmp),
            self.bash_row(answer(name_a + "/record.tsv")) + (self.tmp,),
            self.bash_row(self.sh("wait", "T004", "--beat", name_a + "/beat")) + (self.tmp,),
            self.bash_row(answer(os.path.join(self.tmp, "x", "..", name_a, "record.tsv"))),
            self.bash_row(self.sh("wait", "T004", "--beat", os.path.join(self.tmp, "x", "..", name_a, "beat"))),
            self.bash_row(self.sh("wait", "T004", "--beat", os.path.join(self.tmp, "q", "..", name_a, "beat"))),
            self.bash_row(self.sh("wait", "T004", "--beat", os.path.join(self.tmp, ".", name_a, "beat"))),
            self.bash_row(answer(os.path.join(self.tmp, ".", name_a, "record.tsv"))),
        ]
        self.deny_rows(rows)

    def test_monitor_denies_a_doubled_slash_in_a_path(self):
        self.monitors()
        self.deny_rows([
            ("Write A//spec.md", "Write", {"file_path": self.A + "//spec.md", "content": "x"}),
            self.bash_row(self.sh("answer", "T004", "--screen", "h1", "--record", self.A + "//record.tsv")),
        ])

    def test_monitor_denies_fr015_other_advisor_points_and_scripts(self):
        self.monitors()
        self.deny_rows([self.bash_row(f"bash {ADVISOR_SH} {point} x") for point in
                        ("review", "diff", "plan", "change", "test")]
                       + [self.bash_row(f"bash {LOCK_SH} -- true"), self.bash_row("bash tests/x.sh")])

    def test_monitor_denies_fr007_missing_required_flags(self):
        self.monitors()
        record = self.A + "/record.tsv"
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("answer", "T004", "--record", record),
            self.sh("answer", "T004", "--screen", "h1"),
            self.sh("answer", "T004"),
            self.sh("approve", "T004", "--request", "1-1"),
            self.sh("resend", "T004"),
            self.sh("pass", "T004", "--request", "1-1"),
            self.sh("wait", "T004"),
            self.sh("answer", "T004", "--screen", "h1", "--text", "--record", record),
            self.sh("answer", "T004", "--text", "--screen", "--record", record),
            self.sh("wait", "T004", "--machine", "--beat", self.A + "/beat"),
            self.sh("pass", "T004", "--machine", "--record", record, "--request", "1-1"),
            self.sh("pass", "T004", "--request", "1-1", "--machine", "--record", record),
            self.sh("pass", "T004", "--request", "1-1", "x", "--record", record),
            self.sh("pass", "T004", "--request", "--record", record, "1-1"),
            self.sh("answer", "T004", "--screen", "h1", "--keys", "1", "--record", record),
            self.sh("answer", "T004", "--record", record, "--keys", "1", "--screen", "h1"),
            self.sh("wait", "T004", "--keys", "--beat", self.A + "/beat"),
            self.sh("pass", "T004", "--request", "1-1", "--beat", self.A + "/beat"),
            self.sh("approve", "T004", "--request", "1-1", "--input-hash", "a" * 64, "--beat", self.A + "/beat"),
            self.sh("resend", "T004", "--beat", self.A + "/beat"),
            self.sh("answer", "T004", "--screen", "h1", "--beat", self.A + "/beat", "--keys", "1"),
        ]])

    def test_monitor_denies_shell_operators_and_unparsable_input(self):
        self.monitors()
        base = self.sh("wait", "T004", "--beat", self.A + "/beat")
        self.deny_rows([self.bash_row(base + tail) for tail in (" ; echo x", " | cat", " $(echo x)", "\necho x",
                                                          " & touch x", " > out", " < in", " `id`", " ( true )",
                                                          " #x", " --machine {a,b}", "\r", " --machine a\x01b",
                                                          " --machine a\x7fb")])
        self.deny_rows([self.bash_row(base.replace(" --beat", "\t--beat"))])
        answer = self.sh("answer", "T004", "--screen", "h1", "--record", self.A + "/record.tsv", "--text")
        self.deny_rows([self.bash_row(answer + text) for text in (' "see #51"', ' "a (b)"')])
        self.deny_rows([self.bash_row(base + " '")])
        self.deny_rows([("tool_input is a string", "Bash", "x"), ("command is a list", "Bash", {"command": ["a"]})])

    def test_monitor_denies_a_character_outside_the_command_set(self):
        self.monitors()
        base = self.sh("wait", "T004", "--beat", self.A + "/beat")
        self.deny_rows([self.bash_row(base + tail) for tail in (
            " --machine m*", " --machine m?", " --machine [m]", " --machine ~m", " --machine m!", " --machine é",
            " --machine a\\b")])
        self.deny_rows([self.bash_row(self.sh("answer", "T004", "--screen", "h1", "--record", self.A + "/record.tsv",
                                              "--text", '"x?"'))])
        write(os.path.join(self.plain, "--beat"))
        self.deny_rows([self.bash_row(base + " --machine m --b* " + self.tmp + "/x")])

    def test_monitor_denies_another_agents_folder(self):
        self.monitors()
        self.deny_rows(self.forms(self.B, "T005"), MONITOR_OWNER_REASON, agent_id=ID_A)

    def test_monitor_other_denies_keep_the_general_reason(self):
        self.monitors()
        self.deny_rows([self.bash_row(c) for c in [
            f"bash {WORKER_SH} list",
            self.sh("answer", "T004", "--record", self.A + "/record.tsv"),
            self.sh("answer", "T004", "--screen", "h1", "--record", self.A + "/record.tsv", "--text", '"see #51"'),
        ]])
        fresh = self.mon_dir("t004", "F2")
        self.deny_rows([self.bash_row(self.sh("answer", "T004", "--record", fresh + "/record.tsv"))],
                       agent_id="a5555555555555555")
        self.assertFalse(os.path.lexists(os.path.join(fresh, "owner")), "owner was made")

    def test_monitor_denies_a_call_with_no_agent_id_or_an_empty_one(self):
        self.monitors(owner_a="")
        for label, agent_id in (("no agent_id", None), ("empty agent_id", "")):
            with self.subTest(label):
                self.deny_rows(self.forms(self.A, "T004"), agent_id=agent_id)

    def test_monitor_denies_a_symlinked_owner(self):
        self.monitors()
        folder = self.mon_dir("t004", "E1")
        write(os.path.join(self.tmp, "owner-target"), ID_A)
        os.symlink(os.path.join(self.tmp, "owner-target"), os.path.join(folder, "owner"))
        self.deny_rows(self.forms(folder, "T004"))

    def test_monitor_compares_the_owner_as_exact_bytes(self):
        self.monitors(owner_a=ID_A + "\n")
        self.deny_rows(self.forms(self.A, "T004"), MONITOR_OWNER_REASON)
        write(os.path.join(self.A, "owner"), ID_A)
        for agent_id in (" " + ID_A, ID_A + " "):
            with self.subTest(agent_id=agent_id):
                self.deny_rows(self.forms(self.A, "T004"), MONITOR_OWNER_REASON, agent_id=agent_id)

    def test_monitor_denies_worker_id_and_record_mismatch(self):
        self.monitors()
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("pass", "T004", "--request", "1-1"),
            self.sh("wait", "T005", "--beat", self.A + "/beat"),
            self.sh("answer", "T005", "--screen", "h1", "--record", self.A + "/record.tsv"),
        ]])
        dot = self.mon_dir("t.4", "D2", owner=ID_A)
        long = self.mon_dir("a" * 26, "L1", owner=ID_A)
        upper = self.mon_dir("T004", "U1", owner=ID_A)
        under = self.mon_dir("t_04", "G4", owner=ID_A)
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("wait", "t.4", "--beat", dot + "/beat"),
            self.sh("wait", "a" * 26, "--beat", long + "/beat"),
            self.sh("wait", "T004", "--beat", upper + "/beat"),
            self.sh("wait", "t_04", "--beat", under + "/beat"),
        ]] + [
            ("Write spec.md in monitor-t.4", "Write", {"file_path": dot + "/spec.md", "content": "x"}),
            ("Write spec.md in monitor-T004", "Write", {"file_path": upper + "/spec.md", "content": "x"}),
        ])

    def test_monitor_denies_a_revoked_folder_of_any_kind(self):
        self.monitors()
        write(os.path.join(self.tmp, "revoked-target"))
        makers = [
            ("file", write),
            ("folder", os.makedirs),
            ("broken symlink", lambda p: os.symlink(os.path.join(self.tmp, "nothing"), p)),
            ("symlink to a file", lambda p: os.symlink(os.path.join(self.tmp, "revoked-target"), p)),
        ]
        for i, (kind, make) in enumerate(makers):
            folder = self.mon_dir("t004", f"Rv{i}", owner=ID_A)
            make(os.path.join(folder, "revoked"))
            with self.subTest(kind):
                self.deny_rows(self.forms(folder, "T004"))

    def test_monitor_denies_a_flag_given_twice(self):
        self.monitors()
        a, b = self.A, self.B
        self.deny_rows([self.bash_row(c) for c in [
            self.sh("wait", "T004", "--beat", a + "/beat", "--beat", b + "/beat"),
            self.sh("answer", "T004", "--screen", "h1", "--record", a + "/record.tsv", "--record", b + "/record.tsv"),
            self.sh("answer", "T004", "--screen", "h1", "--screen", "h2", "--record", a + "/record.tsv"),
            self.sh("wait", "T004", "--beat", a + "/beat", "--machine", "m1", "--machine", "m2"),
            self.sh("pass", "T004", "--request", "1-1", "--request", "1-2", "--record", a + "/record.tsv"),
            self.sh("wait", "T004", "--beat", b + "/beat", "--beat", a + "/beat"),
            self.sh("answer", "T004", "--screen", "h1", "--record", b + "/record.tsv", "--record", a + "/record.tsv"),
        ]])

    def test_monitor_denies_an_agent_id_with_a_control_character(self):
        self.monitors()
        for label, bad in (("newline", "a0123\n456"), ("other control", "a01\x01zz"), ("delete", "a01\x7fzz")):
            write(os.path.join(self.A, "owner"), bad)
            with self.subTest(label):
                self.deny_rows(self.forms(self.A, "T004"), agent_id=bad)
        write(os.path.join(self.A, "owner"), ID_A)
        with self.subTest("trailing newline"):
            self.deny_rows(self.forms(self.A, "T004"), agent_id=ID_A + "\n")

    def test_monitor_leaves_no_owner_after_a_deny(self):
        self.monitors()
        with_beat = self.mon_dir("t004", "N1")
        no_beat = self.mon_dir("t004", "N2", beat=False)
        with self.subTest("; on a folder with beat and no owner"):
            self.assertMonitorDeny(self.monitor("Bash", {"command": self.sh(
                "wait", "T004", "--beat", with_beat + "/beat") + " ; true"}))
            self.assertFalse(os.path.lexists(os.path.join(with_beat, "owner")), "owner was made")
        with self.subTest("folder with no beat"):
            self.assertMonitorDeny(self.monitor("Bash", {"command": self.sh("wait", "T004", "--beat", no_beat + "/beat")}))
            self.assertFalse(os.path.lexists(os.path.join(no_beat, "owner")), "owner was made")
        sym_beat = self.mon_dir("t004", "N4", beat=False)
        write(os.path.join(self.tmp, "beat-target"))
        os.symlink(os.path.join(self.tmp, "beat-target"), os.path.join(sym_beat, "beat"))
        for label, tool, tool_input in [
            self.bash_row(self.sh("answer", "T004", "--screen", "h1", "--record", sym_beat + "/record.tsv")),
            ("Write spec.md", "Write", {"file_path": sym_beat + "/spec.md", "content": "x"}),
        ]:
            with self.subTest("beat is a symlink: " + label):
                self.assertMonitorDeny(self.monitor(tool, tool_input))
                self.assertFalse(os.path.lexists(os.path.join(sym_beat, "owner")), "owner was made")

    def test_monitor_fails_closed_when_lock2_raises(self):
        self.monitors()
        with self.subTest("monitor"):
            self.assertMonitorDeny(self.monitor("Bash", ["x"], cwd=self.root))
        with self.subTest("st-build"):
            self.assertSilent(self.monitor("Bash", ["x"], cwd=self.root, agent_type="stratum:st-build"))

    def test_lock2_reason_stands_for_a_monitor_in_a_worker_session(self):
        self.monitors()
        folder = self.mon_dir("x", "F1")
        command = {"command": self.sh("wait", "x", "--beat", folder + "/beat")}
        for label, agent_type in (("st-monitor", MONITOR), ("st-build", "stratum:st-build"), ("no agent_type", None)):
            with self.subTest(label):
                self.assertDenied(self.monitor("Bash", command, cwd=self.root, agent_type=agent_type,
                                               agent_id=None if agent_type is None else ID_A))
                self.assertFalse(os.path.lexists(os.path.join(folder, "owner")), "monitor rule was reached")

    def rnd(self, folder, views=None, rnd="1", point="decisions", env="HERDR_ENV=0", extra=""):
        views = views if views is not None else os.path.join(folder, "views-1.md")
        return " ".join(w for w in (env, "bash", ADVISOR_SH, "round", point, folder, rnd, views, extra) if w)

    def test_monitor_allows_the_round_call_on_its_own_folder(self):
        self.monitors()
        self.assertSilent(self.monitor("Bash", {"command": self.rnd(self.A)}))

    def test_monitor_denies_the_round_call_on_another_agents_folder(self):
        self.monitors()
        self.assertMonitorDeny(self.monitor("Bash", {"command": self.rnd(self.B)}, agent_id=ID_A), MONITOR_OWNER_REASON)

    def test_monitor_denies_other_forms_of_the_round_call(self):
        self.monitors()
        no_beat = self.mon_dir("t004", "N3", beat=False, owner=ID_A)
        in_tree = self.mon_dir("t004", "G2", owner=ID_A, parent=self.root)
        a = self.A
        self.deny_rows([self.bash_row(c) for c in [
            self.rnd(a, rnd="2"),
            self.rnd(a, rnd="3"),
            self.rnd(a, point="plan"),
            self.rnd(a, env=""),
            self.rnd(a, env="HERDR_ENV=1"),
            self.rnd(no_beat),
            self.rnd(in_tree),
            self.rnd(a, views=a + "/spec.md"),
            self.rnd(a, views=a + "/views-x.md"),
            self.rnd(a, views=a + "/views-1.md.bak"),
            self.rnd(a, views=a + "/sub/views-1.md"),
            self.rnd(a, extra="extra"),
            self.rnd(self.B, views=a + "/views-1.md"),
            self.rnd(self.plain, views=a + "/views-1.md"),
            self.rnd(self.root, views=a + "/views-1.md"),
            self.rnd(a + "/", views=a + "/views-1.md"),
            f"bash {ADVISOR_SH} review main",
            f"HERDR_ENV=0 bash {ADVISOR_SH} review main",
        ]])

    def test_monitor_denies_the_round_call_with_a_shell_character(self):
        self.monitors()
        a = self.A
        scripts = os.path.dirname(ADVISOR_SH)
        good = self.rnd(a)
        self.deny_rows([self.bash_row(c) for c in [
            good.replace(scripts + "/", scripts + "/$(id)/../"),
            good.replace(" " + a + "/views-1.md", "\n" + a + "/views-1.md"),
            good.replace(" round ", " round; "),
            good.replace(" round ", " round & "),
            good.replace(" round ", " round | "),
            good.replace(" round ", " round `id` "),
        ]])

    def test_monitor_denies_the_round_call_with_no_agent_id_or_an_empty_one(self):
        self.monitors(owner_a="")
        for label, agent_id in (("no agent_id", None), ("empty agent_id", "")):
            with self.subTest(label):
                self.deny_rows([self.bash_row(self.rnd(self.A))], agent_id=agent_id)

    def test_monitor_denies_the_round_call_on_a_symlinked_owner(self):
        self.monitors()
        folder = self.mon_dir("t004", "E2")
        write(os.path.join(self.tmp, "owner-target"), ID_A)
        os.symlink(os.path.join(self.tmp, "owner-target"), os.path.join(folder, "owner"))
        self.deny_rows([self.bash_row(self.rnd(folder))])

    def test_monitor_denies_the_round_call_on_a_revoked_folder(self):
        self.monitors()
        write(os.path.join(self.A, "revoked"))
        self.deny_rows([self.bash_row(self.rnd(self.A))])

    def never(self, text, hook=HOOK):
        self.assertTrue(os.path.isfile(hook), "hooks/st-approve.py does not exist yet")
        return subprocess.run([sys.executable, hook, "--never"], input=text.encode(), capture_output=True,
                              timeout=20).returncode

    def test_never_exits_0_on_the_never_list(self):
        clean = "bash tests/test_x.sh"
        for text in ("git push origin x", "cat .env", "curl https://x", "git pu'sh' origin x",
                     f"bash {LOCK_SH} -- git push origin x", "x && git\n  push origin x", "git \\\n  push origin x",
                     "git -C /home/u/Desktop/a-long-project-name/repo-t004\n  push origin worker-t004",
                     "git reset \\\n  --hard HEAD~3", "git pu\nsh origin x",
                     "─" * 40 + "\n Bash command\n\n   cat /home/u/Desktop/stratum-t004/specs/022-worker-monitors/"
                     "contracts/../../.en\n   v.local\n   Show the local settings\n\n Do you want to proceed?\n"
                     " ❯ 1. Yes\n   2. No\n"):
            with self.subTest(text=text):
                self.assertEqual((self.never(text), self.never(clean)), (0, 4))

    def test_never_exits_4_when_clean(self):
        for text in ("bash tests/test_x.sh", f"bash {LOCK_SH} -- bash tests/test_x.sh",
                     "Bash command\n  bash tests/test_x.sh\n  Run the tests\nDo you want to proceed?\n❯ 1. Yes\n  2. No",
                     "Rule Bash(test -f specs/022-worker-monitors/probe.txt) from user settings overrides auto mode.\n"
                     "Bash command\n  test -f specs/022-worker-monitors/probe.txt\n  Check the probe file\n"
                     "Do you want to proceed?\n❯ 1. Yes\n  2. No"):
            with self.subTest(text=text):
                self.assertEqual(self.never(text), 4)

    def test_never_strips_a_plugin_root_under_dot_claude(self):
        copy = os.path.join(self.tmp, ".claude", "plug", "hooks", "st-approve.py")
        os.makedirs(os.path.dirname(copy))
        shutil.copy(HOOK, copy)
        lock = os.path.join(self.tmp, ".claude", "plug", "scripts", "st-lock.sh")
        self.assertEqual(self.never(f"bash {lock} -- bash tests/test_x.sh", hook=copy), 4)

    def test_push_stays_on_the_never_list(self):
        self.assertEqual(self.never("git push origin repo-feat"), 0)
        self.assertEqual(self.never("git push -u origin repo-feat"), 0)

    def plugin_link(self):
        link = os.path.join(self.tmp, "plug")
        os.symlink(os.path.realpath(PLUGIN), link)
        return link

    def script_copy(self):
        path = os.path.join(self.tmp, "copy", "scripts", "st-decisions.py")
        write(path)
        return path

    def record_refused_calls(self):
        name_quoted = os.path.join(os.path.dirname(RECORD_PY), '"st-decisions.py"')
        return [RECORD_ADD, RECORD_REASON_CALL, f"cd x && {RECORD_ADD}",
                f"python3 {name_quoted} add --answer 'SQLite'",
                f"python3 {self.script_copy()} add --answer 'SQLite'", *RECORD_SPLIT]

    def test_RH1_exact_call_allowed(self):
        folder = self.main_session()
        linked = os.path.join(self.plugin_link(), "scripts", "st-decisions.py")
        add = f"python3 {RECORD_PY} add"
        inputs = [{"command": c} for c in (
            RECORD_ADD,
            f"python3 '{RECORD_PY}' add --answer 'SQLite'",
            f"{add} --question 'Which store' --options 'a, b' --recommended a --answer b --agreed no --by user "
            "--reason 'less code'",
            f"{add} --answer 'the user'\\''s choice'",
            f"{add} --answer 'first line\nsecond line'",
            f"{add} --answer 'costs $5'",
            f"{add} --answer 'use `id` here'",
            f"{add} --answer 'run $(id) later'",
            f"{add} --answer SQLite --why",
            RECORD_REASON_CALL,
            f"python3 {linked} add --answer 'SQLite'")]
        inputs.append({"command": RECORD_ADD, "description": "Record the answer", "timeout": 5000})
        for ti in inputs:
            with self.subTest("RH1", ti=ti):
                self.assertAllowed(self.pre("Bash", ti, folder, env={}))

    def test_RH2_exact_call_that_names_locked_files(self):
        folder = self.main_session()
        for text in ("edit .stratum/typed by hand", "keep st-grant.json", ".stratum/typed and st-grant.json"):
            command = f"python3 {RECORD_PY} add --question '{text}' --answer no"
            with self.subTest("RH2", command=command):
                self.assertAllowed(self.pre_bash(command, folder, env={}))

    def test_RH3_other_forms_are_silent(self):
        folder = self.main_session()
        add = "add --answer SQLite"
        other = os.path.join(os.path.dirname(RECORD_PY), "st-other.py")
        for command in (
                f"{RECORD_ADD} && id",
                f"{RECORD_ADD}; id",
                f"{RECORD_ADD}\nid",
                f"{RECORD_ADD} | cat",
                f"{RECORD_ADD} > /tmp/x",
                f"{RECORD_ADD} < /tmp/x",
                f"{RECORD_ADD} &",
                f"{RECORD_ADD} --reason $(id)",
                f'python3 {RECORD_PY} add --answer "SQLite"',
                f"ST_DECISIONS_DIR=/tmp/x {RECORD_ADD}",
                f"bash -c 'python3 {RECORD_PY} {add}'",
                f"python3 -c 'import os; os.system(\"python3 {RECORD_PY} {add}\")'",
                f"python3 {other} {add}",
                f"python3 {self.script_copy()} {add}",
                f"{RECORD_ADD} --force yes",
                f"python3 {RECORD_PY} add --answer 'a''b'",
                f"{RECORD_ADD} # x",
                f"python3 scripts/st-decisions.py {add}",
                f"python3 ~/plugin/scripts/st-decisions.py {add}",
                *RECORD_SPLIT,
                f"python3 {RECORD_PY} setting on"):
            with self.subTest("RH3", command=command):
                self.assertSilent(self.pre_bash(command, folder, env={}))

    def test_RH4_redirect_to_a_grant_file_stays_locked(self):
        folder = self.main_session()
        command = (f"python3 {RECORD_PY} add --answer 'see .stratum/st-grant.json' "
                   "> .stratum/st-grant.json")
        self.assertDenied(self.pre_bash(command, folder, env={}), GRANT_REASON)

    def test_RH5_other_input_keys_are_silent(self):
        folder = self.main_session()
        for key in ("run_in_background", "dangerouslyDisableSandbox"):
            with self.subTest("RH5", key=key):
                self.assertSilent(self.pre("Bash", {"command": RECORD_ADD, key: True}, folder, env={}))

    def test_RH6_worker_call_refused(self):
        calls = self.record_refused_calls()
        for wt in (self.make_worker(), self.make_marker_worker()):
            for cwd in (wt, os.path.join(wt, "src")):
                for command in calls:
                    with self.subTest("RH6", cwd=cwd, command=command):
                        self.assertDenied(self.pre_bash(command, cwd, env={}), RECORD_REASON)

    def test_RH7_subagent_call_refused(self):
        folder = self.main_session()
        calls = self.record_refused_calls()
        for agent_id, agent_type in ((ID_A, None), (ID_A, MONITOR), (None, MONITOR)):
            for command in calls:
                with self.subTest("RH7", agent_id=agent_id, agent_type=agent_type, command=command):
                    run = self.monitor("Bash", {"command": command}, agent_id, agent_type, folder)
                    self.assertDenied(run, RECORD_REASON)

    def test_RH8_reads_and_tests_stay_silent(self):
        folder = self.main_session()
        wt = self.make_worker()
        calls = [("Bash", {"command": c}) for c in (
            "cat scripts/st-decisions.py", "grep -n 'st-decisions.py add' README.md",
            "python3 tests/test_decisions.py")]
        calls.append(("Read", {"file_path": RECORD_PY}))
        for tool, ti in calls:
            with self.subTest("RH8", session="worker", ti=ti):
                self.assertSilent(self.pre(tool, ti, wt, env={}))
            with self.subTest("RH8", session="subagent", ti=ti):
                self.assertSilent(self.monitor(tool, ti, ID_A, None, folder))

    def test_RH9_write_of_the_call_is_silent(self):
        folder = self.main_session()
        for ti in ({"file_path": os.path.join(folder, "notes.md"), "content": RECORD_ADD}, {"command": RECORD_ADD}):
            with self.subTest("RH9", ti=ti):
                self.assertSilent(self.pre("Write", ti, folder, env={}))

    def test_RH10_permission_request_is_silent(self):
        folder = self.main_session()
        self.assertSilent(self.bash(RECORD_ADD, folder, env={}))

    def test_RH11_read_of_the_rule_file_allowed(self):
        folder = self.main_session()
        linked = os.path.join(self.plugin_link(), "skills", "st", "record.md")
        for ti in ({"file_path": RECORD_MD}, {"file_path": RECORD_MD, "offset": 1, "limit": 5},
                   {"file_path": linked}):
            with self.subTest("RH11", ti=ti):
                self.assertAllowed(self.pre("Read", ti, folder, env={}))

    def test_RH12_other_reads_and_edit_are_silent(self):
        folder = self.main_session()
        skill = os.path.dirname(RECORD_MD)
        other = os.path.join(self.tmp, "other", "skills", "st", "record.md")
        write(other)
        link = os.path.join(self.tmp, "link")
        os.symlink(skill, link)
        plugin = os.path.realpath(PLUGIN)
        for tool, ti, cwd in (
                ("Read", {"file_path": os.path.join(skill, "background.md")}, folder),
                ("Read", {"file_path": os.path.join(skill, "SKILL.md")}, folder),
                ("Read", {"file_path": other}, folder),
                ("Read", {"file_path": "skills/st/record.md"}, plugin),
                ("Read", {"file_path": link + "/../st/record.md"}, folder),
                ("Edit", {"file_path": RECORD_MD, "old_string": "a", "new_string": "b"}, folder)):
            with self.subTest("RH12", tool=tool, ti=ti):
                self.assertSilent(self.pre(tool, ti, cwd, env={}))

    def test_RH13_rule_read_outside_the_main_session(self):
        folder = self.main_session()
        ti = {"file_path": RECORD_MD}
        for wt in (self.make_worker(), self.make_marker_worker()):
            with self.subTest("RH13", worker=wt):
                self.assertSilent(self.pre("Read", ti, wt, env={}))
        with self.subTest("RH13", session="subagent"):
            self.assertSilent(self.monitor("Read", ti, ID_A, None, folder))
        with self.subTest("RH13", session="monitor without agent_id"):
            self.assertMonitorDeny(self.monitor("Read", ti, None, MONITOR, folder))

    def test_RH14_odd_input_still_reaches_the_locks(self):
        folder = self.main_session()
        wt = self.make_worker()
        rows = [("Read", {"file_path": os.path.join(wt, ".stratum", "approve", "x" + bad)}, wt, DENY_REASON)
                for bad in ("\ud800", "\x00")]
        rows.append(("Bash", {"command": ["echo x > .stratum/st-grant.json"]}, folder, GRANT_REASON))
        for tool, ti, cwd, reason in rows:
            with self.subTest("RH14", ti=ascii(ti)):
                body = {"hook_event_name": "PreToolUse", "session_id": "S1", "cwd": cwd,
                        "tool_name": tool, "tool_input": ti}
                self.assertDenied(self.run_hook(json.dumps(body).encode(), cwd, env={}), reason)

    def test_RH15_branch_name_alone_is_no_worker_here(self):
        folder = self.make_branch_repo("pool", "worker-pool-fix")
        os.makedirs(os.path.join(folder, ".stratum"))
        with self.subTest("RH15", call="exact"):
            self.assertAllowed(self.pre_bash(RECORD_ADD, folder, env={}))
        with self.subTest("RH15", call="rule"):
            self.assertAllowed(self.pre("Read", {"file_path": RECORD_MD}, folder, env={}))
        with self.subTest("RH15", call="lock"):
            self.assertDenied(self.pre_bash("echo f > .stratum/worker", folder, env={}))


if __name__ == "__main__":
    unittest.main()
