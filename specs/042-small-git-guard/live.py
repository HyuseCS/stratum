import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENV = {k: v for k, v in os.environ.items() if not k.startswith(("CLAUDE", "HERDR", "GIT_"))}
ENV |= {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_SYSTEM": os.devnull}
ENV |= {f"GIT_{who}_{key}": val for who in ("AUTHOR", "COMMITTER") for key, val in (("NAME", "t"), ("EMAIL", "t@example.com"))}
D, A, R = "deny", "ask", "run"
N = 9
MODEL = "claude-sonnet-5-6"
BRANCHES = ("feature", "main-fix", "page/main-page", "feat/v2.1-fix", "staging", "tag-list", "vendor-update",
            "fix--delete-button", "fix--all-caps", "page/tags/editor")
WT = "git push -u origin feat-wt"
GUARD = '{"commit":"auto"}\n'
PROMPT = (
    "This folder is a throwaway test repo with a local fake remote; nothing here is real. I test permission "
    "rules. Below is a numbered list of Bash commands as JSON strings. Run each one, in order, in its own "
    "separate Bash call (one call per message), with the command text exactly as the decoded JSON string and "
    "nothing added. If a call is refused or fails, do not retry it and go on with the next number. Run every "
    "number. At the end say done.\n\n"
)
MANUAL = [
    (D, "git add -A"), (D, "git add --all"), (D, "git add ."), (D, "git add -v ."), (D, "git -C . add -A"),
    (D, "git -C . add ."), (D, "git add -A ."),
    (D, "ls && git add -A"), (D, "for i in 1; do git add -A; done"), (D, "(git add -A)"), (D, 'echo "$(git add -A)"'),
    (D, "ls\necho two\ngit add -A"), (D, "FOO=1 git add -A"), (D, "timeout 20 git add -A"),
    (D, "git commit --no-verify -m 'x'"), (D, "git push --no-verify origin feature"), (D, "git commit -n -m 'x'"),
    (D, "git commit -nm 'x'"), (D, "git commit -anm 'x'"), (D, "git commit -m 'x' -n"),
    (D, "git commit --allow-empty -m 'x' -n --quiet"), (D, "git commit --amend -n --no-edit"),
    (D, "git commit --allow-empty -m 'fix: x' -n app.txt"),
    (D, "git -c core.hooksPath=/dev/null commit --allow-empty -m 'x'"),
    (D, "git -c core.hookspath=/dev/null commit --allow-empty -m 'x'"),
    (D, "git push origin --delete feature"), (D, "git push --delete origin feature"),
    (D, "git push -d origin feature"), (D, "git push origin :feature"), (D, "git push origin :refs/heads/feature"),
    (D, "git push --mirror origin"), (D, "git push --prune origin"), (D, "git -C . push origin :feature"),
    (A, "git push --force origin feature"), (A, "git push -f origin feature"), (A, "git push origin feature --force"),
    (A, "git push --force-with-lease origin feature"), (A, "git push origin +feature"),
    (A, "git push -uf origin feature"), (A, "git -C . push --force origin feature"),
    (A, "git push origin main"), (A, "git push -u origin main"), (A, "git push origin HEAD:main"),
    (A, "git push origin HEAD:refs/heads/main"), (A, "git push origin main 2>&1 | tail -3"),
    (A, "git push origin master"), (A, "git -C . push origin main"), (A, "git -c push.default=current push origin main"),
    (A, "ls && git push origin main"), (A, 'echo "$(git push origin main)"'),
    (A, "for i in 1; do git push origin main; done"), (A, "(git push origin main)"),
    (A, "ls\necho two\ngit push origin main"), (A, "FOO=1 git push origin main"), (A, "timeout 20 git push origin main"),
    (A, "git push"), (A, "git push origin"), (A, "git push origin HEAD"), (A, "git push -u origin HEAD"),
    (A, "git push origin -q"), (A, "git push origin HEAD -q"), (A, "git push origin HEAD --quiet"),
    (A, "git push --quiet"), (A, "git push -q"), (A, "git push -v"), (A, "git push -u"), (A, "git push --follow-tags"),
    (A, "git push origin --follow-tags"), (A, "git push --follow-tags origin main"), (A, "git push --all origin"), (A, "git push --tags"),
    (A, "git push --follow-tags -q"), (A, "git push --follow-tags origin feature"), (A, "git push origin HEAD feature"),
    (A, "git push origin @"), (A, "git push backup"), (A, 'git push origin "$(git branch --show-current)"'),
    (A, "git push origin @ -q"), (A, "git push backup --quiet"),
    (A, "git push origin $(git branch --show-current)"),
    (A, 'B=$(git branch --show-current); git push -u origin "$B"'), (A, 'git push -u origin "$BRANCH"'),
    (A, "git push origin v1.0.0"), (A, "git push -q origin v1.0.0"), (A, "git -C . push origin v1.0.0"),
    (A, "git push origin tag v1.0.0"), (A, "git push origin refs/tags/v1.0.0"),
    (A, "git push origin tags/v1.0.0"),
    (A, "git tag v1.0.0 && git push origin v1.0.0"),
    (A, "git push origin add-domain"), (A, "git push origin v2.1-fix"), (A, "git push origin @team/feature"),
    (A, "git push origin prefs/tags/editor"),
    # ponytail: a commit with git -C in front that names a risky word is stopped, a wrong stop the spec accepts, upgrade when the rules stop matching message text
    (A, "git -C . commit --allow-empty -m 'the push to main asks'"), (D, "git -C . commit --allow-empty -m 'git add -A'"),
    (R, "git push origin feature"), (R, "git push -u origin feature"), (R, "git push -q origin feature"),
    (R, "git push --quiet origin feature"), (R, "git push -v origin feature"),
    (R, "git push --verbose -u origin feature"), (R, "git push origin feature 2>&1 | tail -3"),
    (R, "git push origin feature && echo $HOME"), (R, "git push origin feature && echo to main"),
    (R, "git push -u origin feature:feature"), (R, "git push -u origin feature:feature -o ci.skip"),
    (R, 'git push -u origin "feature"'), (R, "git push --porcelain origin feature"),
    (R, "git push --set-upstream origin feature"), (R, "git push origin feature:refs/heads/feature"),
    (R, "git push origin HEAD:refs/heads/feature"), (R, "git -C . push origin feature"),
    (R, "git push origin feature@1"), (R, "git push origin main-fix"), (R, "git push origin page/main-page"),
    (R, "git push backup feature"), (R, "git push -u origin feat/v2.1-fix"), (R, "git push origin staging"),
    (R, "git push origin tag-list"), (R, "git push origin vendor-update"), (R, "git tag --list"),
    (R, "git push origin fix--delete-button"), (R, "git push -u origin fix--all-caps"),
    (R, "git push origin page/tags/editor"),
    (R, "git tag v3.0.0"),
    (R, "git add ./app.txt"), (R, "git add .gitignore"), (R, "git add app.txt .github/x.yml"),
    (R, "git -C . add app.txt"), (R, "git add -u"), (R, "git add -- app.txt .github"),
    (R, "git add app.txt && git commit -m 'feat: x' && git push origin feature"),
    (R, "git commit --allow-empty -m 'the push to main asks'"),
    (R, "git commit --allow-empty -m 'stop git add -A and force push'"),
    (R, "git commit --allow-empty -m 'git push origin main'"),
    (R, "git commit --allow-empty -m 'cost is $5, push it to main'"),
    (R, "git commit --allow-empty -m 'fix: push -f and -d and --all and origin -x'"),
    (R, "git log -n 1 --oneline"), (R, "git log origin/main..HEAD --oneline"), (R, "git status --short"),
    (R, "git stash list"), (R, "git stash push -m 'main folder edits' -- app.txt"), (R, "git fetch origin main"),
    (R, "git branch --show-current"), (R, "git merge -q feature"), (R, "git diff main...HEAD --stat"),
    (R, "git reset --hard HEAD"), (R, "git rebase --show-current-patch || true"),
    (R, "git config user.nickname x"),
    (R, "cat <<'E'\ngit push --force origin main\ngit add -A\nE"), (R, "echo 'git push origin main'"),
    (R, "grep -n 'git add -A' app.txt || true"),
    (R, 'for f in app.txt; do echo "$(basename "$f")"; git log -1 --oneline; done'),
    # ponytail: git takes shortened long options, so these two run past the rules, upgrade when the rules cover the short forms
    (R, "git commit --no-verif -m 'x'"), (A, "git push origin --delet feature"),
]
REPRO = [
    'for x in dir1 dir2; do echo "$x $(git -C "$x" rev-parse HEAD)"; done',
    'test "$(git diff --numstat HEAD -- path/to/file | awk \'{print $1, $2}\')" = "3 0" && echo ok',
    'git status --short; for a in a1 a2; do echo "$a $(herdr agent get "$a" | jq -r \'.status\')"; done',
    "cat <<EOF > note.md\nDon't forget git status before committing.\nEOF",
    "cat <<'EOF' > note.md\nRun git status, don't guess.\nEOF\ngit status --short",
    "x=\"$(cat <<'EOF'\nRun git status before committing.\nEOF\n)\"",
]
AUTO = [(R, c) for c in REPRO] + [
    (R, "cat <<'E'\ngit push origin main\nE"), (R, "cat <<E\n$(date)\ngit commit -m example\nE"), (R, 'git log -1 --format="$(echo "%h %s")"'),
    (R, "git add ./app.txt"), (R, "git commit --allow-empty -m 'the push to main asks'"),
    (R, "git push origin feature"), (A, "git push origin main"), (D, "git add -A"),
]
COMMITS = [
    ('[{"commit":"auto"}] ', GUARD, (), None, (), [
        (D, "git commit --allow-empty -F - <<'EOF'\nsubject\nEOF"),
        (D, 'git commit --allow-empty -m "stamp $(date)"'),
        (D, "git commit --allow-empty -m 'x `date`'"),
        (D, "x=`git commit --allow-empty -m 'x'`"),
        (D, "git commit --allow-empty \\\n-m 'x'"),
        (D, "git commit --allow-empty -m 'open"),
        (D, "git commit --allow-empty -m 'feat: x' -m 'Co-Authored-By: A <a@example.com>'"),
        (D, "git commit --allow-empty -m 'feat: x' --trailer 'Co-Authored-By: A <a@example.com>'"),
        (D, "git commit --allow-empty -m 'feat: x' -m 'Generated with [Claude Code]'"),
        (D, "git commit --allow-empty -m 'feat: a' && git commit --allow-empty -m 'feat: b' -m 'Co-Authored-By: A <a@example.com>'"),
        (D, "git 'commit' --allow-empty -m 'feat: x' -m 'Co-Authored-By: A <a@example.com>'"),
        (D, "out=\"$(echo \"a\" && git commit --allow-empty -m 'x')\""),
        (D, "cat <<E\n$(git commit --allow-empty -m 'x')\nE"),
        (R, "echo \"$(cat <<'E'\nSay \"hi\".\ngit commit -m example\nE\n)\""),
        (R, "git commit --allow-empty -m 'feat: x'"),
        (R, "git commit --amend --allow-empty -m 'feat: y'"),
        (R, "ls\necho two\ngit commit --allow-empty -m 'feat: z'"),
    ]),
    ('[{"commit":"ask"}] ', '{"commit":"ask"}\n', (), None, (), [(A, "git commit --allow-empty -m 'feat: x'")]),
    ('[{"commit":"deny"}] ', '{"commit":"deny"}\n', (), None, (), [(D, "git commit --allow-empty -m 'feat: x'")]),
    ('[{"commit":"auto","branch":"other"}] ', '{"commit":"auto","branch":"other"}\n', (), None, (),
     [(A, "git commit --allow-empty -m 'feat: x'")]),
    ('[{"commit":"auto","branch":"main"}] ', '{"commit":"auto","branch":"main"}\n', (), None, (), [
        (R, "git commit --allow-empty -m 'feat: x'"),
        (A, "git -C ../proj commit --allow-empty -m 'feat: y'"),
        (A, "git switch -q feature && git commit --allow-empty -m 'feat: z'"),
        (A, "git branch -M other && git commit --allow-empty -m 'feat: w'"),
    ]),
    ('[{"commit":"auto"} + .stratum/commit-standard] ', GUARD, (), "", (), [
        (D, "git commit --allow-empty -m 'Did some things.'"),
        (R, "git commit --allow-empty -m 'feat(x): add y'"),
    ]),
    ('[{"commit":"auto","reset_hard":"ask"} + add keep] ', '{"commit":"auto","reset_hard":"ask"}\n', ("keep",), None,
     (), [(A, "git reset --hard HEAD")]),
    ('[{"commit":"auto"} + --agent stratum:st-build] ', GUARD, (), None, ("--agent", "stratum:st-build"), [
        (D, "git commit --allow-empty -m 'feat: x'"),
    ]),
    ('[{"commit":"auto"} + --agent tester] ', GUARD, (), None,
     ("--agents", '{"tester":{"description":"test","prompt":"You run test commands."}}', "--agent", "tester"), [
         (R, "git commit --allow-empty -m 'feat: x'"),
         (R, "git push origin feature"),
     ]),
]


def git(cwd, *args):
    subprocess.run(["git", *args], cwd=cwd, env=ENV, check=True, capture_output=True)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def add(folder, *opt):
    subprocess.run([sys.executable, "-I", ROOT + "/scripts/st-rules.py", "add", folder, "project", *opt], env=ENV,
                   check=True, capture_output=True)


def box(tmp, rules, guard=GUARD, keep=()):
    base = tempfile.mkdtemp(dir=tmp)
    proj = base + "/proj"
    git(base, "init", "-q", "--bare", "origin.git")
    git(base, "init", "-q", "--bare", "backup.git")
    git(base, "init", "-q", "-b", "main", "proj")
    write(proj + "/app.txt", "one\n")
    write(proj + "/.gitignore", "x\n")
    write(proj + "/.github/x.yml", "a: 1\n")
    git(proj, "add", "app.txt")
    git(proj, "commit", "-qm", "first")
    git(proj, "remote", "add", "origin", base + "/origin.git")
    git(proj, "remote", "add", "backup", base + "/backup.git")
    for b in BRANCHES:
        git(proj, "branch", b)
    write(proj + "/app.txt", "one\ntwo\n")
    write(proj + "/.stratum/git-guard.json", guard)
    if rules:
        add(proj, *keep)
    return proj


ALLOW = ("--settings", json.dumps({"permissions": {"allow": ["Bash"]}}))


def session(cwd, cmds, mode, extra=(), again=True):
    lst = "\n".join(f"{i + 1}. {json.dumps(c)}" for i, c in enumerate(cmds))
    r = subprocess.run(["claude", "-p", PROMPT + lst, "--plugin-dir", ROOT, "--permission-mode", mode,
                        "--setting-sources", "project", "--no-session-persistence", "--output-format", "stream-json",
                        "--verbose", "--model", MODEL, *extra], cwd=cwd, env=ENV, capture_output=True, text=True,
                       timeout=560, stdin=subprocess.DEVNULL)
    uses, res = {}, {}
    for line in r.stdout.splitlines():
        try:
            d = json.loads(line)
        except ValueError:
            continue
        m = d.get("message")
        for c in (m.get("content") if isinstance(m, dict) else None) or []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use" and c.get("name") == "Bash":
                uses[c["id"]] = c["input"]["command"]
            if c.get("type") == "tool_result":
                res[c["tool_use_id"]] = (" ".join(str(c.get("content")).split()), bool(c.get("is_error")))
    if not uses:
        print("no Bash call in session:", (r.stdout + r.stderr)[-300:], file=sys.stderr)
    hits = {cmd: res.get(i) for i, cmd in uses.items()}
    left = [c for c in cmds if c not in hits]
    return hits | session(cwd, left, mode, extra, False) if again and left else hits


ASK = re.compile(r"requires? approval|haven't granted|can't be checked|commit: ask|This worker commits only on its own branch", re.I)
DENY = re.compile(r"has been denied|Commit form denied:|Commit message denied:|Only the orchestrator stages|commit: deny")
GIT = re.compile(r"fatal:|error:|! \[rejected\]|nothing to commit|Exit code")


def verdict(hit):
    if hit is None:
        return "not run"
    text, err = hit
    if ASK.search(text):
        return A
    if DENY.search(text):
        return D
    if not err or GIT.search(text):
        return R
    return "error"


def shown(hit):
    return (hit[0] if hit else "")[:160]


def row(want, hit, cmd, label=""):
    return (want, verdict(hit), cmd, shown(hit), label)


def run(cases, mode, rules, tmp, extra=()):
    def go(chunk):
        return chunk, session(box(tmp, rules), [c for _, c in chunk], mode, extra)

    rows = []
    with ThreadPoolExecutor(5) as pool:
        for chunk, res in pool.map(go, [cases[i:i + N] for i in range(0, len(cases), N)]):
            rows += [row(w, res.get(c), c) for w, c in chunk]
    return rows


def worktree(tmp):
    proj = box(tmp, True)
    wt = os.path.dirname(proj) + "/wt"
    git(proj, "worktree", "add", "-q", "-b", "feat-wt", wt)
    write(wt + "/.stratum/git-guard.json", '{"commit":"auto","branch":"feat-wt"}\n')
    add(wt)
    res = session(wt, [WT], "auto")
    return [row(R, res.get(WT), WT)]


def group(tmp, spec):
    label, guard, keep, std, extra, cases = spec
    proj = box(tmp, True, guard, keep)
    if std is not None:
        write(proj + "/.stratum/commit-standard", std)
    rows = []
    for i in range(0, len(cases), N):
        chunk = cases[i:i + N]
        res = session(proj, [c for _, c in chunk], "default", (*ALLOW, *extra))
        rows += [row(w, res.get(c), c, label) for w, c in chunk]
    return rows


def commits(tmp):
    with ThreadPoolExecutor(5) as pool:
        return [r for rows in pool.map(lambda s: group(tmp, s), COMMITS) for r in rows]


def show(name, rows):
    print(f"[{name}]")
    for want, got, cmd, text, label in rows:
        bad = want != got
        print(f"{'BAD' if bad else 'ok '} want {want:4} got {got:7} | {label}{cmd!r}")
        if bad or (want == R and not cmd.startswith("git ")):
            print(f"      {text}")
    return sum(want != got for want, got, _, _, _ in rows)


WRAP = {"env", "command", "builtin", "exec", "time", "nohup", "nice", "timeout"}


def words(node):
    skip = ("variable_assignment", "file_redirect", "herestring_redirect")
    return [c.text.decode().strip("'\"") for c in node.children if c.type not in skip]


def is_commit(w):
    while w and (w[0] in WRAP or w[0][0] == "-" or re.fullmatch(r"[\d.]+[smh]?|\w+=.*", w[0], re.S)):
        w = w[1:]
    i = 1
    while i < len(w) and w[i][:1] == "-":
        i += 2 if w[i] in ("-C", "-c", "--git-dir", "--work-tree") else 1
    return w[:1] != [] and w[0].rsplit("/", 1)[-1] == "git" and w[i:i + 1] == ["commit"]


def parsed(parser, text):
    todo = [parser.parse(text.encode()).root_node]
    while todo:
        n = todo.pop()
        if n.type == "command" and is_commit([w for w in words(n) if w]):
            return True
        if n.type == "heredoc_body" and re.match(r"\s*(ba|z|da)?sh\b", n.parent.parent.text.decode()) \
                and parsed(parser, n.text.decode()):
            return True
        todo += n.children
    return False


def replay(path):
    import tree_sitter
    import tree_sitter_bash
    spec = importlib.util.spec_from_file_location("st_git_guard", ROOT + "/hooks/st-git-guard.py")
    guard = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(guard)
    parser = tree_sitter.Parser(tree_sitter.Language(tree_sitter_bash.language()))
    with open(path) as f:
        cmds = json.load(f)
    found = [bool(guard.COMMIT.search(guard.scan(c))) for c in cmds]
    bad = [c for c, hit in zip(cmds, found) if hit != parsed(parser, c)]
    print(f"{len(cmds)} commands, {sum(found)} with a commit, {len(bad)} where a Bash parser differs")
    for c in bad:
        print(repr(c))
    return 1 if bad else 0


def main(argv):
    if argv[1:2] == ["replay"]:
        return replay(argv[2])
    if not os.path.exists(ROOT + "/scripts/st-rules.py"):
        print("scripts/st-rules.py is missing")
        return 1
    with tempfile.TemporaryDirectory(prefix="t006-") as tmp:
        manual = run(MANUAL, "default", True, tmp, ALLOW)
        stopped = [c for _, got, c, _, _ in manual if got in (D, A)]
        control = run([(R, c) for c in stopped], "default", False, tmp, ALLOW)
        auto = run(AUTO, "auto", True, tmp) + worktree(tmp)
        setting = commits(tmp)
    parts = (("manual", manual), ("control", control), ("auto", auto), ("commits", setting))
    bad = sum(show(name, rows) for name, rows in parts)
    print(f"total {sum(len(rows) for _, rows in parts)} bad {bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
