import glob
import json
import os
import re
import subprocess
import tempfile
import unittest

import yaml

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
HOOK = os.path.join(ROOT, "hooks", "ponytail", "ponytail-activate.js")

DESCRIPTIONS = {
    "agents/st-close.md": "Full-lane Close phase (and Fast-lane drift fix). Use after the build to make spec and plan docs match the built code, write the optional gap report, list the new ponytail: shortcuts, and propose lessons. Writes docs only.",
    "skills/st-design/SKILL.md": "Design lane. Use for a new look, a new page or screen the project does not have yet, or custom design. New look: grills the user for the design file, builds one reference screen, checks it, and asks at one gate. Autonomous: builds a new page in the existing look with no gate in the middle, checks it, and reports. Custom: the user changes the design by hand in a design tool, then the lane builds the screen from the saved design, checks it, and asks at one gate.",
    "skills/st-fast/SKILL.md": "Run a change through Stratum's Fast lane: short change plan, one gate, test-first build, st-review, commit, drift fix and shortcut list.",
    "skills/st-init/SKILL.md": "Set up Stratum in a project: .stratum data files, specs folder, AGENTS.md and CLAUDE.md pointers, the constitution (grilled), statusline, graphify hook, and a tool check.",
    "skills/st-model/SKILL.md": "Set the model or effort a Stratum agent uses in this project, saved in .stratum/models.json. Use for \"make st-close use opus\", \"put st-test on high effort\", \"put st-close back on its default\". Also shows or sets the Codex advisor's mode, model and effort in .stratum/advisor.json: \"advisor model gpt-5 effort high\", \"put the advisor on low effort\". Also shows or sets how many reviews one PR may get before st-pr asks, in .stratum/review-limit: \"set the review limit to 3\". Also shows or sets when Stratum stops asking why you went against a recommendation, for you in all repos: \"stop asking me why\".",
    "skills/st-status/SKILL.md": "Show where Stratum work stands: feature, phase, lane, tasks done, git guard options, next gate, missing tools, duplicate installs, days since the last upstream sync, and model overrides.",
}


def read_lines(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read().splitlines()


def frontmatter(rel):
    lines = read_lines(rel)
    if not lines or lines[0] != "---" or "---" not in lines[1:]:
        return None
    return "\n".join(lines[1:lines.index("---", 1)])


def parse(rel):
    fm = frontmatter(rel)
    if fm is None:
        return None
    try:
        return yaml.safe_load(fm)
    except yaml.YAMLError:
        return None


def description(rel):
    data = parse(rel)
    return data.get("description") if isinstance(data, dict) else None


class FrontmatterTest(unittest.TestCase):
    def test_Y1_frontmatter_parses(self):
        files = sorted(glob.glob(os.path.join(ROOT, "agents", "*.md")) +
                       glob.glob(os.path.join(ROOT, "skills", "*", "SKILL.md")))
        rels = [os.path.relpath(f, ROOT) for f in files]
        self.assertTrue(rels)
        bad = []
        for rel in rels:
            data = parse(rel)
            if not (isinstance(data, dict) and isinstance(data.get("name"), str)
                    and isinstance(data.get("description"), str)):
                bad.append(rel)
        self.assertEqual(bad, [], "frontmatter does not parse to name and description: " + ", ".join(bad))

    def test_Y2_same_text(self):
        bad = [rel for rel, want in DESCRIPTIONS.items() if description(rel) != want]
        self.assertEqual(bad, [], "description text changed or does not parse: " + ", ".join(bad))


class TextTest(unittest.TestCase):
    def test_G1_graphify_usage_prefix(self):
        rel = os.path.join("skills", "st-graphify", "SKILL.md")
        lines = read_lines(rel)
        start = lines.index("## Usage")
        fence = lines.index("```", start)
        end = lines.index("```", fence + 1)
        block = [line for line in lines[fence + 1:end] if line.strip()]
        self.assertTrue(block)
        bad = [line for line in block if not line.startswith("/stratum:st-graphify")]
        self.assertEqual(bad, [], "Usage lines without the /stratum:st-graphify prefix")
        text = "\n".join(lines)
        self.assertNotIn("/graphify --help", text)
        self.assertNotIn("/graphify -h", text)

    def test_H1_ponytail_help_update(self):
        lines = read_lines(os.path.join("skills", "st-ponytail-help", "SKILL.md"))
        start = lines.index("## Update")
        end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("## ")), len(lines))
        section = "\n".join(lines[start:end])
        self.assertIn("/stratum:st-update", section)
        self.assertIn("Codex reviews finish", section)
        self.assertNotIn("marketplace update ponytail", section)
        self.assertNotIn("pick ponytail", section)


class PonytailHookTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def run_hook(self, platform, settings=None, win32_paths=False):
        if settings is not None:
            with open(os.path.join(self.dir, "settings.json"), "w", encoding="utf-8") as f:
                json.dump(settings, f)
        env = {
            "PATH": os.environ.get("PATH", ""),
            "HOME": self.dir,
            "CLAUDE_CONFIG_DIR": self.dir,
            "XDG_CONFIG_HOME": self.dir,
            "APPDATA": self.dir,
            "CLAUDE_PROJECT_DIR": self.dir,
            "PONYTAIL_MAP": "0",
        }
        shim = 'const p = require("path"); p.isAbsolute = p.win32.isAbsolute;' if win32_paths else ""
        script = shim + "Object.defineProperty(process,'platform',{value:%s});require(%s)" % (
            json.dumps(platform), json.dumps(HOOK))
        return subprocess.run(["node", "-e", script], stdin=subprocess.DEVNULL, capture_output=True,
                              text=True, env=env, timeout=30)

    def test_P1_win32_setup_nudge_uses_sh(self):
        self.check_fresh_setup("win32")

    def test_P2_linux_setup_nudge_control(self):
        self.check_fresh_setup("linux")

    def test_P5_subagent_matcher_skips_only_five_agents(self):
        with open(os.path.join(ROOT, "hooks", "commands.json"), encoding="utf-8") as f:
            entry, = json.load(f)["hooks"]["SubagentStart"]
        names = [os.path.basename(p)[:-3] for p in glob.glob(os.path.join(ROOT, "agents", "*.md"))]
        skipped = {n for n in names if not re.search(entry["matcher"], "stratum:" + n)}
        self.assertEqual(skipped, {"st-git", "st-monitor", "st-close", "st-triage", "st-research"})

    def check_fresh_setup(self, platform):
        r = self.run_hook(platform)
        problems = []
        if not os.path.exists(os.path.join(self.dir, "ponytail-statusline.sh")):
            problems.append("ponytail-statusline.sh not written to the config dir")
        if "STATUSLINE SETUP NEEDED" not in r.stdout:
            problems.append("no STATUSLINE SETUP NEEDED nudge")
        if 'bash \\"' not in r.stdout:
            problems.append('nudge does not run bash \\"')
        if ".ps1" in r.stdout:
            problems.append(".ps1 in stdout")
        self.assertEqual(problems, [], "stderr=%r" % r.stderr)

    def test_P3_stale_sh_path_is_named(self):
        stale = os.path.join(self.dir, "gone", "ponytail-statusline.sh")
        fresh = os.path.join(self.dir, "ponytail-statusline.sh")
        r = self.run_hook("linux", {"statusLine": {"type": "command", "command": 'bash "%s"' % stale}})
        problems = []
        if "STATUSLINE BROKEN" not in r.stdout:
            problems.append("no STATUSLINE BROKEN nudge")
        if stale not in r.stdout:
            problems.append("stale path not named")
        if fresh not in r.stdout:
            problems.append("new ponytail-statusline.sh path not named")
        self.assertEqual(problems, [], "stderr=%r" % r.stderr)

    def test_P4_win32_ps1_statusline_not_nudged(self):
        fresh = os.path.join(self.dir, "ponytail-statusline.sh")
        with open(fresh, "w", encoding="utf-8") as f:
            f.write("stale")
        r = self.run_hook("win32", {"statusLine": {"type": "command",
                                                   "command": 'powershell -File "C:\\gone\\ponytail-statusline.ps1"'}},
                          win32_paths=True)
        with open(fresh, "rb") as f:
            copied = f.read()
        with open(os.path.join(ROOT, "hooks", "ponytail", "ponytail-statusline.sh"), "rb") as f:
            source = f.read()
        problems = []
        if ".ps1" in r.stdout:
            problems.append(".ps1 in stdout")
        if "STATUSLINE BROKEN" in r.stdout:
            problems.append("broken-path nudge for a .ps1 statusLine")
        if copied != source:
            problems.append("config dir ponytail-statusline.sh not refreshed from the plugin copy")
        self.assertEqual(problems, [], "stderr=%r" % r.stderr)


if __name__ == "__main__":
    unittest.main()
