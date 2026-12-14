import contextlib
import glob
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
import unittest.mock

sys.dont_write_bytecode = True

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
AGENT_NAMES = sorted(os.path.basename(f)[:-3] for f in glob.glob(os.path.join(ROOT, "agents", "*.md")))
HOOK = os.environ.get("ST_MODELS_HOOK") or os.path.join(ROOT, "hooks", "st-models.py")


class ModelHookTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.proj = self.tmp.name
        os.makedirs(os.path.join(self.proj, ".stratum"))

    def tearDown(self):
        self.tmp.cleanup()

    def write_models(self, text):
        with open(os.path.join(self.proj, ".stratum", "models.json"), "w") as f:
            f.write(text)

    def run_hook(self, tool_input, cwd=None):
        payload = json.dumps({"cwd": cwd or self.proj, "tool_name": "Agent",
                              "tool_input": tool_input})
        r = subprocess.run([sys.executable, HOOK], input=payload,
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def rewrite(self, tool_input, cwd=None):
        out = self.run_hook(tool_input, cwd)
        self.assertTrue(out.strip(), "expected a rewrite, got empty stdout")
        return json.loads(out)["hookSpecificOutput"]

    def call(self, **extra):
        return {"description": "d", "prompt": "p", "subagent_type": "stratum:st-close", **extra}

    def test_model_only(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        out = self.rewrite(self.call())
        self.assertEqual(out["updatedInput"]["model"], "haiku")
        self.assertNotIn("effort", out["updatedInput"])

    def test_effort_only_keeps_model(self):
        self.write_models('{"st-inspect": {"effort": "high"}}')
        ti = self.call(subagent_type="stratum:st-inspect", model="sonnet")
        out = self.rewrite(ti)["updatedInput"]
        self.assertEqual(out["effort"], "high")
        self.assertEqual(out["model"], "sonnet")
        ti = self.call(subagent_type="stratum:st-inspect")
        out = self.rewrite(ti)["updatedInput"]
        self.assertEqual(out["effort"], "high")
        self.assertNotIn("model", out)

    def test_file_replaces_call_model(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        out = self.rewrite(self.call(model="sonnet"))
        self.assertEqual(out["updatedInput"]["model"], "haiku")

    def test_other_fields_kept(self):
        self.write_models('{"st-close": {"model": "haiku", "effort": "low"}}')
        ti = self.call(model="sonnet", foo=1, run_in_background=True)
        out = self.rewrite(ti)["updatedInput"]
        want = {**ti, "model": "haiku", "effort": "low"}
        self.assertEqual(out, want)

    def test_output_shape(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        out = self.rewrite(self.call())
        self.assertEqual(out["hookEventName"], "PreToolUse")
        self.assertNotIn("permissionDecision", out)

    def test_silent_cases(self):
        self.assertEqual(self.run_hook(self.call()).strip(), "")
        self.write_models('{"st-git": {"model": "haiku"}}')
        self.assertEqual(self.run_hook(self.call()).strip(), "")
        self.write_models('{"st-close": {}}')
        self.assertEqual(self.run_hook(self.call()).strip(), "")

    def test_found_from_subfolder(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        sub = os.path.join(self.proj, "deep", "er")
        os.makedirs(sub)
        out = self.rewrite(self.call(), cwd=sub)
        self.assertEqual(out["updatedInput"]["model"], "haiku")

    def test_non_stratum_agents_ignored(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        for ti in ({"description": "d", "prompt": "p", "subagent_type": "Explore"},
                   {"description": "d", "prompt": "p", "subagent_type": "st-close"},
                   {"description": "d", "prompt": "p"}):
            self.assertEqual(self.run_hook(ti).strip(), "", ti)

    def deny(self, text, tool_input=None):
        self.write_models(text)
        out = json.loads(self.run_hook(tool_input or self.call()))["hookSpecificOutput"]
        self.assertEqual(out["hookEventName"], "PreToolUse")
        self.assertEqual(out["permissionDecision"], "deny")
        self.assertNotIn("updatedInput", out)
        reason = out["permissionDecisionReason"]
        self.assertIn("models.json", reason)
        self.assertIn("Fix the file, then run the step again.", reason)
        return reason

    def warn(self, text, tool_input=None):
        self.write_models(text)
        obj = json.loads(self.run_hook(tool_input or self.call()))
        self.assertIn("systemMessage", obj)
        msg = obj["systemMessage"]
        self.assertIn("models.json", msg)
        self.assertTrue(msg.endswith("The call goes on. Fix the file."), msg)
        self.assertNotIn("permissionDecision", obj.get("hookSpecificOutput", {}))
        return msg, obj

    def test_deny_unreadable(self):
        r = self.deny("{not json")
        self.assertIn("cannot be read", r)
        self.assertIn("Expecting", r)

    def test_deny_not_object(self):
        self.assertIn("must be a JSON object", self.deny("[1]"))

    def test_warn_unknown_agent(self):
        msg, obj = self.warn('{"st-nope": {"model": "haiku"}}')
        self.assertIn("st-nope", msg)
        for a in AGENT_NAMES:
            self.assertIn(a, msg)
        self.assertNotIn("hookSpecificOutput", obj)

    def test_st_worker_key_allowed(self):
        self.write_models('{"st-worker": {"model": "sonnet"}}')
        self.assertNotIn("deny", self.run_hook(self.call(subagent_type="stratum:st-git")))
        msg, _ = self.warn('{"st-nobody": {"model": "sonnet"}}', self.call(subagent_type="stratum:st-git"))
        self.assertIn("st-nobody", msg)

    def test_st_design_key_allowed(self):
        self.write_models('{"st-design": {"model": "opus"}}')
        out = self.rewrite(self.call(subagent_type="stratum:st-design"))
        self.assertNotIn("permissionDecision", out)
        self.assertEqual(out["updatedInput"]["model"], "opus")

    def test_deny_entry_not_object(self):
        r = self.deny('{"st-close": "haiku"}')
        self.assertIn("st-close", r)
        self.assertIn("optional keys model, effort.", r)

    def test_deny_unknown_key(self):
        r = self.deny('{"st-close": {"modle": "haiku"}}')
        for w in ("modle", "st-close", "Allowed keys: model, effort."):
            self.assertIn(w, r)

    def test_deny_unknown_model(self):
        r = self.deny('{"st-close": {"model": "gpt"}}')
        for w in ("gpt", "st-close", "sonnet", "opus", "haiku", "fable"):
            self.assertIn(w, r)

    def test_warn_st_worker_unknown_model(self):
        msg, _ = self.warn('{"st-worker": {"model": "x"}}')
        self.assertIn("st-worker", msg)
        self.assertIn("Allowed: sonnet, opus, haiku, fable.", msg)

    def test_deny_unknown_effort(self):
        r = self.deny('{"st-close": {"effort": "ultra"}}')
        for w in ("ultra", "st-close", "low", "medium", "high", "xhigh", "max"):
            self.assertIn(w, r)

    def test_warn_other_agent_bad_entry(self):
        text = '{"st-git": {"model": "gpt"}, "st-close": {"model": "haiku"}}'
        msg, obj = self.warn(text)
        self.assertIn("gpt", msg)
        self.assertEqual(obj["hookSpecificOutput"]["updatedInput"]["model"], "haiku")
        self.assertIn("gpt", self.deny(text, self.call(subagent_type="stratum:st-git")))

    def test_deny_own_entry_with_other_bad(self):
        self.write_models('{"st-close": {"model": "gpt"}, "st-nobody": {}}')
        obj = json.loads(self.run_hook(self.call()))
        out = obj["hookSpecificOutput"]
        self.assertEqual(out["permissionDecision"], "deny")
        self.assertIn("gpt", out["permissionDecisionReason"])
        self.assertNotIn("st-nobody", out["permissionDecisionReason"])
        self.assertIn("st-nobody", obj["systemMessage"])
        self.assertNotIn("gpt", obj["systemMessage"].split(": ", 1)[1])
        self.assertTrue(obj["systemMessage"].endswith("\nFix the file."))
        self.assertNotIn("The call goes on.", obj["systemMessage"])

    def test_empty_object_silent(self):
        self.write_models("{}")
        self.assertEqual(self.run_hook(self.call()).strip(), "")

    def test_warn_one_line_per_problem(self):
        msg, _ = self.warn('{"st-a": {}, "st-b": {}}')
        self.assertIn("st-a", msg)
        self.assertIn("st-b", msg)
        lines = msg.split("\n")
        self.assertEqual(len(lines), 3)

    def test_warn_many_problems_capped(self):
        msg, _ = self.warn(json.dumps({"st-x%d" % i: {} for i in range(500)}))
        self.assertLess(len(msg), 3000)
        self.assertIn("and 490 more", msg)

    def test_deny_long_value_cut(self):
        r = self.deny('{"st-close": {"model": "%s"}}' % ("x" * 500))
        self.assertNotIn("x" * 100, r)

    def test_deny_model_not_string(self):
        r = self.deny('{"st-close": {"model": 1}}')
        self.assertIn("st-close", r)

    def test_deny_models_json_is_folder(self):
        os.makedirs(os.path.join(self.proj, ".stratum", "models.json"))
        out = json.loads(self.run_hook(self.call()))["hookSpecificOutput"]
        self.assertEqual(out["permissionDecision"], "deny")
        self.assertIn("cannot be read", out["permissionDecisionReason"])

    def test_deny_prompt_key(self):
        r = self.deny('{"st-close": {"prompt": "x"}}')
        self.assertIn("prompt", r)

    def test_warn_long_agent_name_cut(self):
        msg, _ = self.warn('{"%s": {}}' % ("a" * 500))
        self.assertLess(len(msg), 600)
        self.assertNotIn("a" * 500, msg)

    def test_deny_ignores_non_stratum_agent(self):
        self.write_models("{bad")
        ti = {"description": "d", "prompt": "p", "subagent_type": "Explore"}
        self.assertEqual(self.run_hook(ti).strip(), "")

    def test_valid_file_not_denied(self):
        self.write_models('{"st-close": {"model": "fable", "effort": "max"}}')
        self.assertEqual(self.rewrite(self.call())["updatedInput"]["effort"], "max")

    def test_module_constants(self):
        spec = importlib.util.spec_from_file_location("st_models", HOOK)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        self.assertEqual(mod.AGENTS, ["st-build", "st-close", "st-debug", "st-design", "st-fast", "st-git", "st-impeccable",
                                      "st-inspect", "st-monitor", "st-plan", "st-ponytail-audit", "st-ponytail-debt", "st-quick",
                                      "st-research", "st-review", "st-test", "st-triage"])
        self.assertEqual(mod.MODELS, ["sonnet", "opus", "haiku", "fable"])
        self.assertEqual(mod.EFFORTS, ["low", "medium", "high", "xhigh", "max"])

    def test_non_ascii_prompt_under_cp1252(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        ti = self.call(prompt="a \u2014 b \u00e9")
        payload = json.dumps({"cwd": self.proj, "tool_name": "Agent", "tool_input": ti}, ensure_ascii=False)
        r = subprocess.run([sys.executable, "-X", "utf8=0", HOOK], input=payload.encode("utf-8"),
                           capture_output=True, env={**os.environ, "PYTHONIOENCODING": "cp1252"})
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(json.loads(r.stdout)["hookSpecificOutput"]["updatedInput"]["prompt"], "a \u2014 b \u00e9")

    def test_models_file_with_bom(self):
        with open(os.path.join(self.proj, ".stratum", "models.json"), "wb") as f:
            f.write(b'\xef\xbb\xbf{"st-close": {"model": "haiku"}}')
        self.assertEqual(self.rewrite(self.call())["updatedInput"]["model"], "haiku")

    def test_entry_sets_only_model_and_effort(self):
        self.write_models('{"st-close": {"model": "haiku", "prompt": "X"}}')
        spec = importlib.util.spec_from_file_location("st_models", HOOK)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        mod.problems = lambda models: []
        payload = json.dumps({"cwd": self.proj, "tool_name": "Agent", "tool_input": self.call()})
        out = io.StringIO()
        stdin = io.TextIOWrapper(io.BytesIO(payload.encode("utf-8")), encoding="utf-8")
        with unittest.mock.patch("sys.stdin", stdin), contextlib.redirect_stdout(out):
            mod.main()
        updated = json.loads(out.getvalue())["hookSpecificOutput"]["updatedInput"]
        self.assertEqual(updated["model"], "haiku")
        self.assertEqual(updated["prompt"], "p")

    def test_check_error_denies(self):
        self.write_models('{"st-close": {"model": "haiku"}}')
        spec = importlib.util.spec_from_file_location("st_models", HOOK)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        mod.problems = unittest.mock.Mock(side_effect=RuntimeError("boom"))
        payload = json.dumps({"cwd": self.proj, "tool_name": "Agent", "tool_input": self.call()})
        out = io.StringIO()
        stdin = io.TextIOWrapper(io.BytesIO(payload.encode("utf-8")), encoding="utf-8")
        with unittest.mock.patch("sys.stdin", stdin), contextlib.redirect_stdout(out):
            mod.main()
        hso = json.loads(out.getvalue())["hookSpecificOutput"]
        self.assertEqual(hso["permissionDecision"], "deny")
        self.assertIn("cannot be checked: boom", hso["permissionDecisionReason"])

    def test_hook_registered(self):
        with open(os.path.join(ROOT, "hooks", "commands.json")) as f:
            entries = json.load(f)["hooks"]["PreToolUse"]
        agent = [e for e in entries if e.get("matcher") == "Agent"]
        self.assertEqual(len(agent), 1)
        cmds = [h["command"] for h in agent[0]["hooks"]]
        self.assertIn('python3 "${CLAUDE_PLUGIN_ROOT}/hooks/st-models.py"', cmds)

    def test_st_model_skill_matches_hook(self):
        spec = importlib.util.spec_from_file_location("st_models", HOOK)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        with open(os.path.join(ROOT, "skills", "st-model", "SKILL.md")) as f:
            text = f.read()
        for name in (*mod.AGENTS, *mod.MODELS, *mod.EFFORTS):
            self.assertIn("`%s`" % name, text, name)

    def test_docs_cover_feature(self):
        spec = importlib.util.spec_from_file_location("st_models", HOOK)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        with open(os.path.join(ROOT, "README.md")) as f:
            readme = f.read()
        for s in (".stratum/models.json", "templates/models.json", "st-model",
                  "CLAUDE_CODE_EFFORT_LEVEL", "2.1.292",
                  "python3 tests/test_model_hook.py", "bash tests/test_model_files.sh",
                  "A bad entry for another agent only shows a warning"):
            self.assertIn(s, readme, s)
        for name in (*mod.AGENTS, *mod.MODELS, *mod.EFFORTS):
            self.assertIn("`%s`" % name, readme, name)
        with open(os.path.join(ROOT, "DESIGN.md")) as f:
            design = f.read()
        for s in ("st-model", "hooks/st-models.py"):
            self.assertIn(s, design, s)


if __name__ == "__main__":
    unittest.main()
