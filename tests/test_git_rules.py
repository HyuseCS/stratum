import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True

ROOT = os.path.realpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SCRIPT = os.path.join(ROOT, "scripts", "st-rules.py")
TEMPLATE = os.path.join(ROOT, "templates", "git-rules.json")

DENY = [
    "git* --no-verify*",
    "git* -c core.hooksPath*",
    "git* -c core.hookspath*",
    "git add* -A*",
    "git add* --all*",
    "git add* .",
    "git add* . *",
    "git commit -n*",
    "git commit -an*",
    "git commit* -n",
    "git commit* -n *",
    "git push* --delete*",
    "git push* -d*",
    "git push* :**",
    "git push* --mirror*",
    "git push* --prune*",
]
ASK = [
    "git push* --force*",
    "git push* -f*",
    "git push* -uf*",
    "git push* +*",
    "git push*main",
    "git push*main *",
    "git push*master",
    "git push*master *",
    "git push",
    "git push -q",
    "git push* origin",
    "git push* HEAD",
    "git push* --all*",
    "git push* --tags*",
    "git push* @*",
    "git push*$*",
    "git push* --follow-tags*",
    "git push* origin -*",
    "git push* HEAD *",
    "git push -u",
    "git push -v",
    "git push --quiet",
    "git push* v*.*",
    "git push* tag *",
    "git push* tags/*",
    "git push*refs/tags/*",
]
FORCE = ["git push* --force*", "git push* -f*", "git push* -uf*", "git push* +*"]
OLD = {
    "reset_hard": ["git reset* --hard*"],
    "clean": ["git clean* -*f*"],
    "discard": [
        "git checkout* .",
        "git checkout* . *",
        "git restore* .",
        "git restore* . *",
        "git checkout* -f*",
        "git checkout* --force*",
        "git switch* -f*",
        "git switch* --force*",
        "git switch* --discard-changes*",
    ],
    "branch_delete": ["git branch* -d*", "git branch* -D*", "git branch* --delete*"],
    "worktree_remove": ["git worktree remove*"],
    "worktree_prune": ["git worktree prune*"],
    "force_push": FORCE,
}


def twins(pattern):
    if pattern.startswith("git* "):
        return [pattern]
    return [pattern, "git -* " + pattern[len("git "):]]


def rule_set(patterns):
    return {"Bash(%s)" % p for pattern in patterns for p in twins(pattern)}


def wanted(develop=None, remotes=()):
    rules = [("deny", "Bash(%s)" % p) for pattern in DENY for p in twins(pattern)]
    rules += [("ask", "Bash(%s)" % p) for pattern in ASK for p in twins(pattern)]
    if develop:
        for pattern in ("git push*" + develop, "git push*" + develop + " *"):
            rules += [("ask", "Bash(%s)" % p) for p in twins(pattern)]
    for remote in remotes:
        for pattern in ("git push* " + remote, "git push* " + remote + " -*"):
            rules += [("ask", "Bash(%s)" % p) for p in twins(pattern)]
    return rules


def kind_list(rules, kind):
    return sorted(rule for k, rule in rules if k == kind)


def lines_of(rules):
    return sorted("%s\t%s" % (kind, rule) for kind, rule in rules)


def settings(rules):
    return {"permissions": {"deny": [r for k, r in rules if k == "deny"],
                            "ask": [r for k, r in rules if k == "ask"]}}


def project_file(folder):
    return os.path.join(folder, ".claude", "settings.json")


def local_file(folder):
    return os.path.join(folder, ".claude", "settings.local.json")


def guard_file(folder):
    return os.path.join(folder, ".stratum", "git-guard.json")


def write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Path(path).write_text(json.dumps(data, indent=2) + "\n")


def read_json(path):
    return json.loads(Path(path).read_text())


class GitRulesTest(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.home = self.folder("home")
        self.config = self.folder("config")
        self.gitconfig = os.path.join(self.tmp, "gitconfig")
        Path(self.gitconfig).touch()

    def folder(self, name):
        path = os.path.join(self.tmp, name)
        os.makedirs(path, exist_ok=True)
        return path

    def env(self, project):
        env = {k: v for k, v in os.environ.items()
               if not k.startswith(("GIT_", "CLAUDE_PLUGIN_OPTION_"))}
        env.update(HOME=self.home, CLAUDE_CONFIG_DIR=self.config, CLAUDE_PROJECT_DIR=project,
                   GIT_CONFIG_GLOBAL=self.gitconfig, GIT_CONFIG_SYSTEM=self.gitconfig)
        return env

    def git(self, cwd, *args):
        r = subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", *args],
                           cwd=cwd, env=self.env(cwd), capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout.strip()

    def require_script(self):
        if not os.path.isfile(SCRIPT):
            self.fail("scripts/st-rules.py is missing")

    def run_rules(self, *args, **more):
        folder = args[1] if len(args) > 1 else self.tmp
        return subprocess.run([sys.executable, "-I", SCRIPT, *args], cwd=self.tmp,
                              env={**self.env(folder), **more}, capture_output=True, text=True, timeout=60)

    def show(self, folder):
        r = self.run_rules("show", folder)
        self.assertEqual(r.returncode, 0, r.stderr)
        return sorted(r.stdout.splitlines())

    def check(self, folder):
        r = self.run_rules("check", folder)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def user_file(self):
        return os.path.join(self.config, "settings.json")

    def place(self, repo, layout):
        paths = {"project": project_file(repo), "local": local_file(repo), "user": self.user_file()}
        for name, rules in layout.items():
            write_json(paths[name], settings(rules))

    def make_repo(self, name):
        path = os.path.join(self.tmp, name)
        os.makedirs(path)
        self.git(path, "init", "-q", "-b", "main")
        Path(path, "README.md").write_text("x\n")
        self.git(path, "add", "README.md")
        self.git(path, "commit", "-q", "-m", "init")
        return path

    def make_worktree(self, main, name):
        path = os.path.join(self.tmp, name)
        self.git(main, "worktree", "add", "-q", "-b", name, path)
        return path

    def make_origin(self, name, head="main"):
        src = self.make_repo(name + "-src")
        self.git(src, "branch", "develop")
        bare = os.path.join(self.tmp, name + ".git")
        self.git(self.tmp, "clone", "-q", "--bare", src, bare)
        self.git(bare, "symbolic-ref", "HEAD", "refs/heads/" + head)
        return bare

    def make_clone(self, bare, name):
        path = os.path.join(self.tmp, name)
        self.git(self.tmp, "clone", "-q", bare, path)
        return path

    def test_rs01_rules_file_has_the_lists(self):
        if not os.path.isfile(TEMPLATE):
            self.fail("templates/git-rules.json is missing")
        text = Path(TEMPLATE).read_text()
        data = json.loads(text)
        self.assertEqual(sorted(data), ["ask", "deny", "old"])
        self.assertEqual(sorted(data["deny"]), sorted(DENY))
        self.assertEqual(sorted(data["ask"]), sorted(ASK))
        self.assertEqual(sorted(data["old"]), sorted(OLD))
        self.assertEqual({k: sorted(v) for k, v in data["old"].items()},
                         {k: sorted(v) for k, v in OLD.items()})
        self.assertNotIn("Bash(", text)
        patterns = data["deny"] + data["ask"] + [p for v in data["old"].values() for p in v]
        for pattern in patterns:
            self.assertFalse(pattern.startswith("git -* "), pattern)

    def test_rs02_show_lists_all_81_in_empty_project(self):
        self.require_script()
        repo = self.make_repo("repo")
        lines = self.show(repo)
        expected = lines_of(wanted())
        self.assertEqual(len(expected), 81)
        self.assertEqual(sum(1 for line in lines if line.startswith("deny\t")), 29)
        self.assertEqual(sum(1 for line in lines if line.startswith("ask\t")), 52)
        self.assertIn("ask\tBash(git push)", lines)
        self.assertIn("ask\tBash(git -* push)", lines)
        self.assertIn("deny\tBash(git* --no-verify*)", lines)
        self.assertNotIn("deny\tBash(git -* --no-verify*)", lines)
        self.assertEqual(lines, expected)

    def test_rs03_check_line(self):
        self.require_script()
        repo = self.make_repo("repo")
        os.makedirs(os.path.join(repo, ".stratum"))
        out = self.check(repo)
        lines = out.splitlines()
        self.assertEqual(len(lines), 1, out)
        self.assertIn("81 rules", lines[0])
        self.assertIn("/stratum:st-update", lines[0])

        main = self.make_repo("main")
        wt = self.make_worktree(main, "wt")
        os.makedirs(os.path.join(wt, ".stratum"))
        out = self.check(wt)
        lines = out.splitlines()
        self.assertEqual(len(lines), 1, out)
        self.assertIn("/stratum:st-init", lines[0])
        self.assertNotIn("/stratum:st-update", lines[0])

        plain = self.folder("plain")
        self.assertEqual(self.check(plain), "")

    def test_rs04_rules_in_any_file_count(self):
        self.require_script()
        rules = wanted()
        layouts = {
            "project": {"project": rules},
            "local": {"local": rules},
            "user": {"user": rules},
            "split": {"project": rules[0::3], "local": rules[1::3], "user": rules[2::3]},
        }
        for name, layout in layouts.items():
            with self.subTest(layout=name):
                self.config = self.folder("config-" + name)
                repo = self.make_repo("repo-" + name)
                self.place(repo, layout)
                self.assertEqual(self.check(repo), "")
                self.assertEqual(self.show(repo), [])

        self.config = self.folder("config-one")
        repo = self.make_repo("repo-one")
        rest = [(k, r) for k, r in rules if r != "Bash(git add* -A*)"]
        self.place(repo, {"project": rest})
        self.assertEqual(self.show(repo), ["deny\tBash(git add* -A*)"])
        self.assertRegex(self.check(repo), r"(?<!\d)1 rules")

    def test_rs05_ask_in_deny_counts_deny_in_ask_does_not(self):
        self.require_script()
        rules = wanted()
        repo = self.make_repo("repo-ask-in-deny")
        self.place(repo, {"project": [("deny", r) for _, r in rules]})
        self.assertEqual(self.check(repo), "")
        self.assertEqual(self.show(repo), [])

        other = self.make_repo("repo-deny-in-ask")
        moved = [("ask" if r == "Bash(git add* -A*)" else k, r) for k, r in rules]
        self.place(other, {"project": moved})
        self.assertEqual(self.show(other), ["deny\tBash(git add* -A*)"])
        self.assertRegex(self.check(other), r"(?<!\d)1 rules")

    def test_rs06_linked_worktree_reads_main_local_file(self):
        self.require_script()
        main = self.make_repo("main")
        wt = self.make_worktree(main, "wt")
        rules = wanted()
        write_json(local_file(main), settings(rules))
        self.assertEqual(self.check(wt), "")
        self.assertEqual(self.show(wt), [])

        os.remove(local_file(main))
        write_json(project_file(main), settings(rules))
        self.assertEqual(self.check(main), "")
        self.assertEqual(self.show(main), [])
        out = self.check(wt)
        self.assertEqual(len(out.splitlines()), 1, out)
        self.assertIn("81 rules", out)
        self.assertEqual(self.show(wt), lines_of(rules))

    def test_rs07_origin_head_branch(self):
        self.require_script()
        dev = self.make_clone(self.make_origin("dev", head="develop"), "dev-work")
        self.assertEqual(self.git(dev, "symbolic-ref", "refs/remotes/origin/HEAD"),
                         "refs/remotes/origin/develop")
        self.assertEqual(self.show(dev), lines_of(wanted(develop="develop")))
        self.assertEqual(len(self.show(dev)), 85)

        main = self.make_clone(self.make_origin("mainbare"), "main-work")
        self.assertEqual(self.git(main, "symbolic-ref", "refs/remotes/origin/HEAD"),
                         "refs/remotes/origin/main")
        self.assertEqual(self.show(main), lines_of(wanted()))

        unset = self.make_repo("unset")
        self.git(unset, "remote", "add", "origin", self.make_origin("unsetbare"))
        self.git(unset, "fetch", "-q", "origin")
        self.git(unset, "remote", "set-head", "origin", "--delete")
        self.assertEqual(self.show(unset), lines_of(wanted()))

    def test_rs08_stricter_old_values(self):
        self.require_script()
        repo = self.make_repo("repo")
        write_json(project_file(repo), settings(wanted()))
        write_json(guard_file(repo), {"commit": "auto", "reset_hard": "ask", "force_push": "deny"})
        self.assertEqual(self.show(repo), sorted(["old\treset_hard=ask", "old\tforce_push=deny"]))

        write_json(guard_file(repo), {"commit": "auto", "force_push": "ask", "push": "auto", "clean": "auto"})
        self.assertEqual(self.show(repo), [])

        other = self.make_repo("other")
        write_json(local_file(other), settings(wanted()))
        write_json(guard_file(other), {"commit": "auto", "reset_hard": "ask"})
        wt = self.make_worktree(other, "other-wt")
        self.assertEqual(self.show(wt), ["old\treset_hard=ask"])

    def test_rs09_subfolder_names_local_add(self):
        self.require_script()
        top = self.make_repo("top")
        sub = self.folder("top/sub")
        write_json(project_file(top), settings(wanted()))
        line = self.check(sub).strip()
        self.assertIn("'%s' add '%s' local" % (SCRIPT, sub), line)
        r = self.run_rules("add", sub, "local")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.check(sub), "")

    def test_rs09b_subfolder_with_old_settings_names_update(self):
        self.require_script()
        top = self.make_repo("top")
        sub = self.folder("top/sub")
        write_json(project_file(top), settings(wanted()))
        write_json(guard_file(top), {"reset_hard": "ask"})
        line = self.check(sub).strip()
        self.assertIn("81 rules", line)
        self.assertIn("reset_hard", line)
        self.assertIn("that /stratum:st-update solves it", line)
        self.assertNotIn(" local", line)

    def test_rs21_kept_rules_hold_on_each_branch_and_in_a_subfolder(self):
        self.require_script()
        main = self.make_repo("main")
        write_json(guard_file(main), {"commit": "auto", "reset_hard": "deny", "clean": "ask"})
        for where in ("project", "local"):
            r = self.run_rules("add", main, where, "keep")
            self.assertEqual(r.returncode, 0, r.stderr)
        write_json(guard_file(main), {"commit": "auto"})
        perms = read_json(local_file(main))["permissions"]
        self.assertEqual(sorted(rule_set(OLD["reset_hard"]) - set(perms["deny"])), [])
        self.assertEqual(sorted(rule_set(OLD["clean"]) - set(perms["ask"])), [])
        wt = self.make_worktree(main, "other-branch")
        self.assertFalse(os.path.exists(project_file(wt)))
        for folder in (main, self.folder("main/sub"), wt):
            with self.subTest(folder=folder):
                self.assertEqual(self.check(folder), "")

    def test_rs10_add_project_keeps_entries(self):
        self.require_script()
        rules = wanted()
        new = self.make_repo("new")
        r = self.run_rules("add", new, "project")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stdout.strip(), "changed .claude/settings.json")
        path = project_file(new)
        self.assertEqual(stat.S_IMODE(os.stat(path).st_mode), 0o644)
        data = read_json(path)
        self.assertEqual(sorted(data["permissions"]["deny"]), kind_list(rules, "deny"))
        self.assertEqual(sorted(data["permissions"]["ask"]), kind_list(rules, "ask"))
        self.assertEqual(Path(path).read_text(), json.dumps(data, indent=2) + "\n")
        self.assertEqual(self.check(new), "")

        old = self.make_repo("old")
        path = project_file(old)
        write_json(path, {"env": {"KEEP": "1"}, "permissions": {"allow": ["Bash(ls)"], "deny": ["Bash(rm -rf /)"]}})
        os.chmod(path, 0o640)
        r = self.run_rules("add", old, "project")
        self.assertEqual(r.returncode, 0, r.stderr)
        data = read_json(path)
        self.assertEqual(list(data), ["env", "permissions"])
        self.assertEqual(data["env"], {"KEEP": "1"})
        self.assertEqual(data["permissions"]["allow"], ["Bash(ls)"])
        deny = data["permissions"]["deny"]
        self.assertEqual(deny[0], "Bash(rm -rf /)")
        self.assertEqual(sorted(deny[1:]), kind_list(rules, "deny"))
        self.assertEqual(sorted(data["permissions"]["ask"]), kind_list(rules, "ask"))
        self.assertEqual(stat.S_IMODE(os.stat(path).st_mode), 0o640)

    def test_rs11_second_add_is_same(self):
        self.require_script()
        repo = self.make_repo("repo")
        r = self.run_rules("add", repo, "project")
        self.assertEqual(r.returncode, 0, r.stderr)
        path = project_file(repo)
        old_time = 1_000_000_000_000_000_000
        os.utime(path, ns=(old_time, old_time))
        before = Path(path).read_bytes()
        r = self.run_rules("add", repo, "project")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stdout.strip(), "same .claude/settings.json")
        self.assertEqual(Path(path).read_bytes(), before)
        self.assertEqual(os.stat(path).st_mtime_ns, old_time)

    def test_rs12_add_local_writes_main_checkout_only(self):
        self.require_script()
        rules = wanted()
        main = self.make_repo("main")
        wt = self.make_worktree(main, "wt")
        r = self.run_rules("add", wt, "local")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertTrue(r.stdout.strip().endswith("settings.local.json"), r.stdout)
        perms = read_json(local_file(main))["permissions"]
        self.assertEqual(sorted(perms["deny"]), kind_list(rules, "deny"))
        self.assertEqual(sorted(perms["ask"]), kind_list(rules, "ask"))
        self.assertFalse(os.path.exists(local_file(wt)))
        self.assertFalse(os.path.exists(project_file(wt)))
        self.assertFalse(os.path.exists(project_file(main)))
        self.assertEqual(self.check(wt), "")

        sup = self.make_repo("super")
        self.git(sup, "-c", "protocol.file.allow=always", "submodule", "add", "-q", main, "sub")
        bare = self.make_origin("bare")
        linked = self.make_worktree(bare, "bare-wt")
        for folder, gitdir in ((os.path.join(sup, "sub"), os.path.join(sup, ".git", "modules", "sub")),
                               (linked, bare)):
            with self.subTest(folder=folder):
                r = self.run_rules("add", folder, "local")
                self.assertEqual(r.returncode, 0, r.stderr)
                self.assertFalse(os.path.exists(os.path.join(gitdir, ".claude")))
                perms = read_json(local_file(folder))["permissions"]
                self.assertEqual(sorted(perms["deny"]), kind_list(rules, "deny"))
                self.assertEqual(sorted(perms["ask"]), kind_list(rules, "ask"))
                self.assertEqual(self.check(folder), "")

    def test_rs13_add_keep(self):
        self.require_script()
        rules = wanted()
        guard = {"commit": "auto", "reset_hard": "ask", "clean": "deny", "force_push": "deny"}

        repo = self.make_repo("keep")
        write_json(guard_file(repo), guard)
        guard_before = Path(guard_file(repo)).read_bytes()
        r = self.run_rules("add", repo, "project", "keep")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(Path(guard_file(repo)).read_bytes(), guard_before)
        perms = read_json(project_file(repo))["permissions"]
        deny_expected = set(kind_list(rules, "deny")) | rule_set(FORCE) | rule_set(OLD["clean"])
        ask_expected = (set(kind_list(rules, "ask")) - rule_set(FORCE)) | rule_set(OLD["reset_hard"])
        self.assertEqual(sorted(deny_expected - set(perms["deny"])), [])
        self.assertEqual(sorted(ask_expected - set(perms["ask"])), [])

        plain = self.make_repo("short")
        write_json(guard_file(plain), guard)
        guard_before = Path(guard_file(plain)).read_bytes()
        r = self.run_rules("add", plain, "project")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(Path(guard_file(plain)).read_bytes(), guard_before)
        perms = read_json(project_file(plain))["permissions"]
        self.assertEqual(sorted(perms["deny"]), kind_list(rules, "deny"))
        self.assertEqual(sorted(perms["ask"]), kind_list(rules, "ask"))

    def test_rs14_refuses_bad_settings_files(self):
        self.require_script()
        cases = {
            "bad json": "{bad",
            "array": "[1]",
            "permissions text": '{"permissions": "x"}',
            "deny text": '{"permissions": {"deny": "Bash(x)", "ask": []}}',
            "ask text": '{"permissions": {"deny": [], "ask": "Bash(x)"}}',
        }
        for index, (name, text) in enumerate(cases.items()):
            with self.subTest(case=name):
                repo = self.make_repo("repo%d" % index)
                path = project_file(repo)
                os.makedirs(os.path.dirname(path))
                Path(path).write_text(text)
                before = Path(path).read_bytes()
                r = self.run_rules("add", repo, "project")
                self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
                self.assertIn("skip:", r.stderr)
                self.assertIn(".claude/settings.json", r.stderr)
                self.assertEqual(Path(path).read_bytes(), before)
                self.assertEqual(os.listdir(os.path.dirname(path)), ["settings.json"])

    def assert_refused(self, folder, where):
        fn = ".claude/settings.json" if where == "project" else ".claude/settings.local.json"
        r = self.run_rules("add", folder, where)
        self.assertEqual((r.returncode, r.stdout), (3, ""), r.stderr)
        self.assertEqual(r.stderr, "skip: " + fn + " is a link or the user settings file: Stratum writes no "
                                   "rules there, add them by hand\n")

    def test_rs15_refuses_settings_link_to_user_file(self):
        self.require_script()
        write_json(self.user_file(), {"env": {"KEEP": "1"}})
        before = Path(self.user_file()).read_bytes()
        linked = self.make_repo("linked")
        os.makedirs(os.path.dirname(project_file(linked)))
        os.symlink(self.user_file(), project_file(linked))
        self.assert_refused(linked, "project")
        self.assertEqual(Path(self.user_file()).read_bytes(), before)
        self.assertEqual(os.listdir(self.config), ["settings.json"])

        outside = os.path.join(self.folder("elsewhere"), "other.json")
        write_json(outside, {"env": {"KEEP": "1"}})
        before = Path(outside).read_bytes()
        away = self.make_repo("away")
        os.makedirs(os.path.dirname(project_file(away)))
        os.symlink(outside, project_file(away))
        self.assert_refused(away, "project")
        self.assertEqual(Path(outside).read_bytes(), before)
        self.assertEqual(os.listdir(os.path.dirname(outside)), ["other.json"])
        self.assertTrue(os.path.islink(project_file(away)))

        top = self.make_repo("top")
        self.home = top
        self.config = os.path.join(top, ".claude")
        write_json(self.user_file(), {"env": {"KEEP": "1"}})
        before = Path(self.user_file()).read_bytes()
        self.assert_refused(top, "project")
        self.assertEqual(Path(self.user_file()).read_bytes(), before)
        self.assertEqual(os.listdir(self.config), ["settings.json"])

    def test_rs16_remote_gets_push_rule(self):
        self.require_script()
        repo = self.make_repo("repo")
        self.git(repo, "remote", "add", "origin", self.make_origin("origin"))
        self.git(repo, "remote", "add", "backup", self.make_origin("backup"))
        self.assertEqual(self.show(repo), lines_of(wanted(remotes=["backup"])))

    def test_rs17_refuses_links_inside_checkout(self):
        self.require_script()
        cases = (("project", "config/claude.json", ".claude/settings.json", "../config/claude.json"),
                 ("local", ".claude/settings.json", ".claude/settings.local.json", "settings.json"),
                 ("project", "config/settings.json", ".claude", "config"))
        for index, (where, real, link, target) in enumerate(cases):
            with self.subTest(link=link):
                repo = self.make_repo("repo%d" % index)
                real, link = os.path.join(repo, real), os.path.join(repo, link)
                write_json(real, {"env": {"KEEP": "1"}})
                before = Path(real).read_bytes()
                os.makedirs(os.path.dirname(link), exist_ok=True)
                os.symlink(target, link)
                files = sorted(os.listdir(os.path.dirname(real)))
                self.assert_refused(repo, where)
                self.assertEqual(Path(real).read_bytes(), before)
                self.assertEqual(sorted(os.listdir(os.path.dirname(real))), files)
                self.assertEqual(os.readlink(link), target)

    def test_rs18_worktree_link_to_main_local_file(self):
        self.require_script()
        main = self.make_repo("main")
        wt = self.make_worktree(main, "wt")
        write_json(local_file(main), {"env": {"KEEP": "1"}})
        os.makedirs(os.path.dirname(local_file(wt)))
        os.symlink(local_file(main), local_file(wt))
        r = self.run_rules("add", wt, "local")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stdout.strip(), "changed .claude/settings.local.json")
        self.assertEqual(read_json(local_file(main))["env"], {"KEEP": "1"})
        self.assertEqual(os.readlink(local_file(wt)), local_file(main))
        self.assertEqual(self.show(wt), [])

    def test_rs19_remote_of_one_worktree(self):
        self.require_script()
        main = self.make_repo("main")
        wt = self.make_worktree(main, "wt")
        self.git(main, "config", "extensions.worktreeConfig", "true")
        self.git(wt, "config", "--worktree", "remote.backup.url", self.make_origin("backup"))
        lost = [r for r in wanted(remotes=["backup"]) if r not in wanted()]
        self.assertEqual(self.run_rules("add", main, "local").returncode, 0)
        self.assertEqual(self.show(main), [])
        self.assertEqual(self.show(wt), lines_of(lost))
        self.assertEqual(self.run_rules("add", wt, "local").returncode, 0)
        self.assertEqual(self.show(main), [])
        self.assertEqual(self.show(wt), [])

    def test_rs20_check_names_init_where_update_refuses(self):
        self.require_script()
        sup = self.make_repo("super")
        self.git(sup, "-c", "protocol.file.allow=always", "submodule", "add", "-q", self.make_repo("lib"), "sub")
        for folder in (os.path.join(sup, "sub"), self.make_worktree(self.make_origin("bare"), "bare-wt")):
            with self.subTest(folder=folder):
                os.makedirs(os.path.join(folder, ".stratum"))
                out = self.check(folder)
                self.assertIn("/stratum:st-init solves it.", out)
                self.assertNotIn("/stratum:st-update", out)

    def test_rs22_failed_git_call_is_an_error(self):
        self.require_script()
        repo = self.make_repo("repo")
        for index, sub in enumerate(("remote", "worktree list", "symbolic-ref")):
            fake = os.path.join(self.folder("fake%d" % index), "git")
            Path(fake).write_text('#!/bin/sh\ncase " $* " in *" %s "*) exit 128;; esac\nexec "%s" "$@"\n'
                                  % (sub, shutil.which("git")))
            os.chmod(fake, 0o755)
            path = os.path.dirname(fake) + os.pathsep + os.environ["PATH"]
            for args in (("show", repo), ("check", repo), ("add", repo, "local")):
                with self.subTest(fails=sub, command=args[0]):
                    r = self.run_rules(*args, PATH=path)
                    self.assertEqual((r.returncode, r.stdout), (1, ""), r.stderr)
                    self.assertIn("git " + sub, r.stderr)
                    self.assertFalse(os.path.exists(os.path.join(repo, ".claude")))
        with self.subTest(fails="no git"):
            r = self.run_rules("show", repo, PATH=self.folder("empty"))
            self.assertEqual((r.returncode, r.stdout), (1, ""), r.stderr)

    def test_rs23_bad_guard_file_is_an_error(self):
        self.require_script()
        for index, text in enumerate(('{"reset_hard": "deny",}', "[1]")):
            repo = self.make_repo("repo%d" % index)
            os.makedirs(os.path.dirname(guard_file(repo)))
            Path(guard_file(repo)).write_text(text)
            for args in (("show", repo), ("check", repo), ("add", repo, "local", "keep")):
                with self.subTest(text=text, command=args[0]):
                    r = self.run_rules(*args)
                    self.assertEqual((r.returncode, r.stdout), (1, ""), r.stderr)
                    self.assertIn(".stratum/git-guard.json", r.stderr)
                    self.assertFalse(os.path.exists(os.path.join(repo, ".claude")))


if __name__ == "__main__":
    unittest.main()
