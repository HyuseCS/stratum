import fcntl
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

sys.dont_write_bytecode = True

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
HOOK = os.path.join(ROOT, "hooks", "st-phase.py")
CMD = 'python3 "${CLAUDE_PLUGIN_ROOT}/hooks/st-phase.py"'
MARK = 'Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.'
OFFER = 'OK to build? Answer "yes", or "yes, commit auto".'
FAST_GATE = 'Plan: x. Answer "yes", or "yes, commit auto".'
OFF = "Stratum: auto gates off."
NOTIFY = [{"type": "user", "origin": {"kind": "task-notification"}, "message": {
    "role": "user", "content": "<task-notification> <task-id>a1</task-id> <status>completed</status></task-notification>"}},
          {"type": "assistant", "message": {"role": "assistant", "content": [
              {"type": "text", "text": "The advisor run is done. Still waiting on your answer."}]}}]
LOCAL = [{"type": "user", "message": {"role": "user", "content": "<command-name>/context</command-name>"}},
         {"type": "user", "message": {"role": "user", "content": "<local-command-stdout>ctx</local-command-stdout>"}}]


def prompt_line(text, pid="p1"):
    return {"type": "user", "promptId": pid, "message": {"role": "user", "content": text}}


def result_line(text, pid="p1"):
    return {"type": "user", "promptId": pid, "message": {"role": "user",
            "content": [{"type": "tool_result", "tool_use_id": "t1", "content": text}]}}


def meta_line(text, pid="p1"):
    return {"type": "user", "promptId": pid, "isMeta": True,
            "message": {"role": "user", "content": [{"type": "text", "text": text}]}}


def reply_line(text):
    return {"type": "assistant", "message": {"role": "assistant", "content": [{"type": "text", "text": text}]}}


def tool_line(name, **fields):
    return {"type": "assistant", "message": {"role": "assistant", "content": [
        {"type": "tool_use", "id": "toolu_1", "name": name, "input": fields}]}}


def skill_line(skill, args="x"):
    return tool_line("Skill", skill=skill, args=args)


def sidechain_line(text):
    return {**reply_line(text), "isSidechain": True}


def blob_line(text):
    return {"type": "api-request-blob", "message": {"content": [{"type": "text", "text": text}]}}


def state_path(folder):
    return os.path.join(folder, ".stratum", "state.json")


class PhaseHookTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.proj = self.tmp.name
        os.makedirs(os.path.join(self.proj, ".stratum"))
        self.state = os.path.join(self.proj, ".stratum", "state.json")
        self.stamp_file = self.stamp_path("s1")
        self.grant_file = os.path.join(self.proj, ".stratum", "st-grant.json")
        self.env = {}

    def tearDown(self):
        self.tmp.cleanup()

    def stamp_path(self, sid):
        return os.path.join(self.proj, ".stratum", "st-typed.json" if sid is None else os.path.join("typed", sid + ".json"))

    def write_state(self, **state):
        with open(self.state, "w") as f:
            json.dump(state, f, indent=2)

    def raw(self):
        with open(self.state) as f:
            return f.read()

    def read_state(self):
        with open(self.state) as f:
            return json.load(f)

    def hook_env(self):
        return {**{k: v for k, v in os.environ.items() if k not in ("CLAUDE_PROJECT_DIR", "CLAUDE_PLUGIN_OPTION_COMMIT")},
                "GIT_CEILING_DIRECTORIES": os.path.dirname(self.proj), **self.env}

    def run_hook(self, payload, cwd=None):
        if isinstance(payload, dict):
            payload = json.dumps({"cwd": cwd or self.proj, **payload})
        r = subprocess.run([sys.executable, HOOK], input=payload, capture_output=True, text=True, timeout=10,
                           env=self.hook_env())
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout

    def prompt(self, text, cwd=None, sid="s1"):
        return self.run_hook({"hook_event_name": "UserPromptSubmit", "prompt": text, "session_id": sid}, cwd)

    def skill(self, name, sid="s1", args="x"):
        return self.run_hook({"hook_event_name": "PreToolUse", "tool_name": "Skill", "session_id": sid,
                              "tool_input": {"skill": name, "args": args}})

    def context(self, out, event):
        out = json.loads(out)["hookSpecificOutput"]
        self.assertEqual(out["hookEventName"], event)
        self.assertNotIn("permissionDecision", out)
        self.assertEqual(len(out["additionalContext"].splitlines()), 1)
        return out["additionalContext"]

    def send(self, event, cwd=None, **fields):
        return self.run_hook({"hook_event_name": event, "session_id": "s1", "prompt_id": "p1",
                              **{k: v for k, v in fields.items() if v is not None}}, cwd)

    def pre_skill(self, name, transcript=None, cwd=None):
        return self.send("PreToolUse", cwd, tool_name="Skill", tool_input={"skill": name},
                         transcript_path=transcript)

    def pre_agent(self, transcript=None, cwd=None, agent_id=None):
        return self.send("PreToolUse", cwd, tool_name="Agent", tool_input={"prompt": "p"},
                         transcript_path=transcript, agent_id=agent_id)

    def post_tool(self, tool, transcript=None, cwd=None, agent_id=None):
        return self.send("PostToolUse", cwd, tool_name=tool, tool_input={"prompt": "p"},
                         transcript_path=transcript, agent_id=agent_id)

    def stop_event(self, transcript=None, cwd=None, last=None, agent_id=None):
        return self.send("Stop", cwd, transcript_path=transcript, last_assistant_message=last, agent_id=agent_id)

    def transcript(self, *lines):
        path = os.path.join(self.proj, "transcript.jsonl")
        with open(path, "w") as f:
            f.writelines(json.dumps(line) + "\n" for line in lines)
        return path

    def put(self, path, **state):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            json.dump(state, f, indent=2)

    def read_text(self, path):
        with open(path) as f:
            return f.read()

    def reset(self, risk="normal"):
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full", risk=risk)
        return self.raw()

    def make_worktree(self):
        main = os.path.join(self.proj, "main")
        linked = os.path.join(self.proj, "linked")
        env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}
        os.makedirs(main)
        for args in (["init", "-q"],
                     ["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-q", "--allow-empty", "-m", "x"],
                     ["worktree", "add", "-q", "--detach", linked]):
            subprocess.run(["git", "-C", main, *args], check=True, capture_output=True, env=env)
        for folder in (main, linked):
            os.makedirs(os.path.join(folder, ".stratum"))
            self.put(state_path(folder), feature_directory="specs/001-x", phase="build", lane="full", risk="normal")
        return main, linked

    def spec_folder(self, name, spec=True):
        folder = os.path.join(self.proj, "specs", name)
        os.makedirs(folder, exist_ok=True)
        if spec:
            open(os.path.join(folder, "spec.md"), "w").close()

    def test_prompt_sets_phase_keeps_keys(self):
        self.write_state(feature_directory="specs/001-x", phase="define", lane="full")
        self.assertEqual(self.context(self.prompt("/stratum:st-plan"), "UserPromptSubmit"),
                         "Start your reply with [Full lane | Plan].")
        self.assertEqual(self.read_state(), {"feature_directory": "specs/001-x", "phase": "plan", "lane": "full",
                                             "session": "s1"})

    def test_skill_sets_phase(self):
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
        self.assertEqual(self.context(self.skill("stratum:st-close"), "PreToolUse"), OFF)
        self.assertEqual(self.read_state()["phase"], "close")

    def test_full_order_is_silent(self):
        self.write_state(feature_directory="specs/001-x", phase=None, lane="full")
        for p in ("define", "plan", "plan", "inspect", "build", "build", "close"):
            self.assertEqual(self.context(self.skill("stratum:st-" + p), "PreToolUse"), OFF, p)
            self.assertEqual(self.read_state()["phase"], p)

    def test_out_of_order_warns_and_sets(self):
        self.write_state(feature_directory="specs/001-x", phase="plan", lane="full")
        w = self.context(self.prompt("/stratum:st-build add it"), "UserPromptSubmit")
        self.assertTrue(w.startswith("Start your reply with [Full lane | Build]. "), w)
        self.assertIn("out of order", w)
        self.assertIn("plan", w)
        self.assertEqual(self.read_state()["phase"], "build")
        self.write_state(feature_directory="specs/001-x", phase="define", lane="full")
        self.context(self.skill("stratum:st-close"), "PreToolUse")
        self.assertEqual(self.read_state()["phase"], "close")

    def test_define_never_warns(self):
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
        self.assertNotIn("out of order", self.prompt("/stratum:st-define new thing"))
        self.assertEqual(self.read_state()["phase"], "define")

    def test_no_feature_leaves_state(self):
        self.write_state(feature_directory=None, phase=None, lane=None)
        before = self.raw()
        self.assertEqual(self.skill("stratum:st-plan").strip(), "")
        self.assertEqual(self.raw(), before)
        self.prompt("/stratum:st-define x")
        self.assertEqual(self.read_state()["phase"], "define")

    def test_non_phase_changes_nothing(self):
        self.write_state(feature_directory="specs/001-x", phase="done", lane="full")
        before = self.raw()
        for text in ("/stratum:st", "/stratum:st-planner", "please run /stratum:st-build", "stratum:st-plan",
                     "/stratum:st-build-x", "hello", "", "/stratum:st-quick-x", "please run /stratum:st-fast", "/stratum:st-fuller"):
            self.assertEqual(self.prompt(text).strip(), "", text)
        for name in ("stratum:st-status", "stratum:st-fastx", "other:st-quick", "st-close", "other:st-build", ""):
            self.assertEqual(self.skill(name).strip(), "", name)
        self.assertEqual(self.raw(), before)

    def test_label_on_any_prompt_while_lane_runs(self):
        for phase, label in (("define", "[Full lane | Define]"), ("build", "[Full lane | Build]"),
                             ("close", "[Full lane | Close]"), ("fast", "[Fast lane]"), ("quick", "[Quick lane]")):
            self.write_state(feature_directory="specs/001-x", phase=phase, lane="full")
            before = self.raw()
            self.assertEqual(self.context(self.prompt("what next?"), "UserPromptSubmit"),
                             f"Start your reply with {label}.", phase)
            self.assertEqual(self.raw(), before)

    def test_lane_label_beats_phase(self):
        for lane, phase, label in (("fast", "build", "[Fast lane]"), ("fast", "close", "[Fast lane]"),
                                   ("quick", "build", "[Quick lane]"), ("full", "build", "[Full lane | Build]")):
            self.write_state(feature_directory="specs/001-x", phase=phase, lane=lane)
            self.assertEqual(self.context(self.prompt("what next?"), "UserPromptSubmit"),
                             f"Start your reply with {label}.", lane + "/" + phase)

    def test_held_skill_labels_until_cleared(self):
        for name in ("st-worker", "st-build"):
            self.write_state(feature_directory="specs/001-x", phase="done", lane="full")
            self.assertEqual(self.context(self.skill("stratum:" + name), "PreToolUse"), OFF, name)
            self.assertEqual(self.read_state(), {"feature_directory": "specs/001-x", "phase": "done", "lane": "none",
                                                 "skill": name, "skill_session": "s1", "session": "s1"}, name)
            self.assertEqual(self.context(self.prompt("what next?"), "UserPromptSubmit"),
                             f"Start your reply with [{name}].", name)
            self.assertEqual(self.prompt("what next?", sid="s2").strip(), "", name + " new session")
            state = self.read_state()
            state["skill"] = ""
            self.write_state(**state)
            self.assertEqual(self.prompt("what next?").strip(), "", name + " cleared")
        self.write_state(feature_directory=None, phase=None, lane=None)
        self.assertEqual(self.context(self.prompt("/stratum:st-build T001"), "UserPromptSubmit"),
                         "Start your reply with [st-build].")
        self.assertEqual(self.read_state()["phase"], None)

    def test_held_skill_keeps_running_lane(self):
        for lane, phase in (("full", "build"), ("fast", "fast")):
            self.write_state(feature_directory="specs/001-x", phase=phase, lane=lane)
            before = self.raw()
            self.skill("stratum:st-worker")
            self.assertEqual(self.raw(), before, lane)

    def test_phase_after_held_skill_is_full_lane(self):
        self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill="st-worker", skill_session="s1")
        self.assertEqual(self.context(self.prompt("/stratum:st-define x"), "UserPromptSubmit"),
                         "Start your reply with [Full lane | Define].")
        self.assertEqual(self.read_state()["lane"], "full")

    def test_typed_skill_labels_its_reply(self):
        self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill="st-worker", skill_session="s1")
        before = self.raw()
        self.assertEqual(self.context(self.prompt("/stratum:st-status"), "UserPromptSubmit"),
                         "Start your reply with [st-status].")
        self.assertEqual(self.raw(), before)
        self.assertEqual(self.skill("stratum:st-status").strip(), "")
        self.assertEqual(self.raw(), before)
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
        self.assertEqual(self.context(self.prompt("/stratum:st-status"), "UserPromptSubmit"),
                         "Start your reply with [Full lane | Build].")

    def test_mode_skill_has_no_label(self):
        for name in ("ponytail full", "ponytail-help", "shape", "theme", "model"):
            with self.subTest(name):
                self.write_state(feature_directory="specs/001-x", phase="done", lane="none")
                before = self.raw()
                self.assertEqual(self.prompt("/stratum:st-" + name).strip(), "")
                self.assertEqual(self.raw(), before)
        with self.subTest("lane label beats the mode skill"):
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.assertEqual(self.context(self.prompt("/stratum:st-ponytail full"), "UserPromptSubmit"),
                             "Start your reply with [Full lane | Build].")
        with self.subTest("held skill label stays"):
            self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill="st-worker",
                             skill_session="s1")
            before = self.raw()
            self.assertEqual(self.context(self.prompt("/stratum:st-ponytail full"), "UserPromptSubmit"),
                             "Start your reply with [st-worker].")
            self.assertEqual(self.raw(), before)
        with self.subTest("exact name, not a prefix"):
            self.write_state(feature_directory="specs/001-x", phase="done", lane="none")
            self.assertEqual(self.context(self.prompt("/stratum:st-ponytail-review"), "UserPromptSubmit"),
                             "Start your reply with [st-ponytail-review].")

    def test_no_label_when_no_lane_runs(self):
        for phase in ("done", None, "implement"):
            self.write_state(feature_directory="specs/001-x", phase=phase, lane="full")
            self.assertEqual(self.prompt("what next?").strip(), "", phase)

    def test_skill_event_never_labels(self):
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
        self.assertEqual(self.skill("stratum:st-status").strip(), "")
        self.assertEqual(self.context(self.skill("stratum:st-build"), "PreToolUse"), OFF)

    def test_lane_skills_set_lane_and_phase(self):
        keep = {"feature_directory": None, "phase": "done", "keep": 1}
        for x, before, lane, phase in (("fast", "full", "fast", "fast"), ("quick", "full", "quick", "quick"),
                                       ("full", "fast", "full", "done")):
            want = dict(keep, lane=lane, phase=phase, session="s1")
            self.write_state(lane=before, **keep)
            self.prompt("/stratum:st-" + x + " do it")
            self.assertEqual(self.read_state(), want, "prompt " + x)
            self.write_state(lane=before, **keep)
            self.assertEqual(self.context(self.skill("stratum:st-" + x), "PreToolUse"), OFF, "skill " + x)
            self.assertEqual(self.read_state(), want, "skill " + x)
        for old in ("fast", "quick"):
            want = {"feature_directory": None, "phase": None, "lane": "full", "session": "s1"}
            self.write_state(feature_directory=None, phase=old, lane=old)
            self.assertEqual(self.prompt("/stratum:st-full do it").strip(), "", "prompt full from " + old)
            self.assertEqual(self.read_state(), want, "prompt full from " + old)
            self.write_state(feature_directory=None, phase=old, lane=old)
            self.skill("stratum:st-full")
            self.assertEqual(self.read_state(), want, "skill full from " + old)
        self.write_state(lane="full", **keep)
        self.assertEqual(self.context(self.prompt("/stratum:st-fast do it"), "UserPromptSubmit"),
                         "Start your reply with [Fast lane].")
        self.write_state(lane="full", **keep)
        self.assertEqual(self.context(self.prompt("/stratum:st-quick do it"), "UserPromptSubmit"),
                         "Start your reply with [Quick lane].")

    def test_phase_sets_lane_only_when_unset(self):
        for lane in (None, ""):
            self.write_state(feature_directory="specs/001-x", phase="define", lane=lane)
            self.skill("stratum:st-plan")
            self.assertEqual(self.read_state().get("lane"), "full", repr(lane))
        self.write_state(feature_directory="specs/001-x", phase="define")
        self.skill("stratum:st-plan")
        self.assertEqual(self.read_state().get("lane"), "full", "missing")
        self.write_state(feature_directory="specs/001-x", phase="fast", lane="fast")
        self.skill("stratum:st-close")
        self.assertEqual(self.read_state(), {"feature_directory": "specs/001-x", "phase": "close", "lane": "fast",
                                             "session": "s1"})
        self.write_state(feature_directory="specs/001-x", phase="fast", lane="fast")
        self.skill("stratum:st-define")
        self.assertEqual(self.read_state(), {"feature_directory": "specs/001-x", "phase": "define", "lane": "full",
                                             "define_before": [], "session": "s1"})

    def test_agents_write_done(self):
        for name in ("st", "st-fast", "st-quick", "st-full", "st-close"):
            with open(os.path.join(ROOT, "skills", name, "SKILL.md")) as f:
                text = f.read()
            for stale in ("Write `lane`", "Set `lane`", "Set `phase`"):
                self.assertNotIn(stale, text, name)
        phrase = "set `phase` to `done` in `<project>/.stratum/state.json`"
        key = "set `phase` to `done`"
        done = "`Phase: done` on its own line"
        with self.subTest("agent st-quick does not set done"):
            with open(os.path.join(ROOT, "agents", "st-quick.md")) as f:
                self.assertNotIn(key, f.read())
        with open(os.path.join(ROOT, "agents", "st-close.md")) as f:
            self.assertNotIn(phrase, f.read())
        with self.subTest("skills say done once"):
            for name in ("st-close", "st-fast", "st-quick"):
                with open(os.path.join(ROOT, "skills", name, "SKILL.md")) as f:
                    self.assertEqual(sum(done in line for line in f.read().splitlines()), 1, name)
        with self.subTest("st-quick says done after verify and commit"):
            with open(os.path.join(ROOT, "skills", "st-quick", "SKILL.md")) as f:
                lines = f.read().splitlines()
            marks = [i for i, line in enumerate(lines) if done in line]
            self.assertEqual(len(marks), 1)
            at = marks[0]
            for step in ("st-verify.sh", "Commit the one file yourself"):
                self.assertGreater(at, max(i for i, line in enumerate(lines) if step in line and i != at), step)
            self.assertIn("After st-verify.sh passes and the commit lands", lines[at])
            self.assertIn("fails, do not say it", lines[at])

    def test_quick_goal_mode(self):
        folder = os.path.join(ROOT, "skills", "st-quick")
        goal = os.path.join(folder, "goal.md")

        def one_line(lines, pin):
            self.assertEqual(sum(pin in line for line in lines), 1, pin)

        with self.subTest("SKILL.md points to goal.md before step 1"):
            with open(os.path.join(folder, "SKILL.md")) as f:
                lines = f.read().splitlines()
            marks = [i for i, line in enumerate(lines) if "`goal.md`" in line]
            self.assertEqual(len(marks), 1)
            self.assertIn("`goal-run`", lines[marks[0]])
            self.assertLess(marks[0], next((i for i, line in enumerate(lines) if line.startswith("1. ")), -1))
        order = ("`<checker> ready edit ", "Start the `stratum:st-quick` agent", "scripts/st-verify.sh <check> <path>",
                 "scripts/st-shell-writes.sh", "`<checker> ready commit ", "Commit the one file yourself",
                 "Run the exact `pass` command", "`Phase: done`")
        with self.subTest("goal.md order pins"):
            self.assertTrue(os.path.isfile(goal))
            with open(goal) as f:
                text = f.read()
            for pin in order:
                one_line(text.splitlines(), pin)
            offsets = [text.find(pin) for pin in order]
            self.assertEqual(offsets, sorted(offsets))
        with self.subTest("goal.md other pins"):
            self.assertTrue(os.path.isfile(goal))
            with open(goal) as f:
                lines = f.read().splitlines()
            for pin in ("Goal mode needs a check; run plain Quick.", "`commit: ask`", "not a needs-user question",
                        "no second commit and no amend", "command (b) of the goal text word for word",
                        "edit in place", "the step 5 command", "git's own branch update",
                        "`.stratum/git-guard.json`", "type `/goal ` by hand", "`Goal set`", "`/goal active`"):
                one_line(lines, pin)
        with self.subTest("goal.md says done once, with the receipt"):
            self.assertTrue(os.path.isfile(goal))
            with open(goal) as f:
                marks = [line for line in f.read().splitlines() if "Phase: done" in line]
            self.assertEqual(len(marks), 1)
            self.assertIn("QUICK PASS", marks[0])
        with self.subTest("goal.md equals the goal-skill.md fence"):
            self.assertTrue(os.path.isfile(goal))
            with open(os.path.join(ROOT, "specs", "034-quick-goal-check", "contracts", "goal-skill.md")) as f:
                blocks = re.findall(r"^````markdown\n(.*?)^````$", f.read(), re.S | re.M)
            fence = [b for b in blocks if "\nTwo forms of" in b]
            self.assertEqual(len(fence), 1)
            with open(goal) as f:
                self.assertEqual(fence[0].rstrip("\n"), f.read().rstrip("\n"))
        with self.subTest("goal.md names no quickstart.md"):
            self.assertTrue(os.path.isfile(goal))
            with open(goal) as f:
                self.assertFalse([line for line in f.read().splitlines() if "quickstart.md" in line])

    def test_write_replaces_file_atomically(self):
        self.write_state(feature_directory="specs/001-x", phase="define", lane="full")
        before = os.stat(self.state).st_ino
        self.prompt("/stratum:st-plan")
        self.assertEqual(self.read_state()["phase"], "plan")
        self.assertNotEqual(os.stat(self.state).st_ino, before)
        self.assertEqual(sorted(os.listdir(os.path.dirname(self.state))), ["state.json"])

    def test_found_from_subfolder(self):
        self.write_state(feature_directory="specs/001-x", phase="define", lane="full")
        sub = os.path.join(self.proj, "a", "b")
        os.makedirs(sub)
        self.prompt("/stratum:st-plan", cwd=sub)
        self.assertEqual(self.read_state()["phase"], "plan")

    def test_no_state_file_does_nothing(self):
        self.assertEqual(self.prompt("/stratum:st-plan").strip(), "")
        self.assertEqual(self.skill("stratum:st-build").strip(), "")
        self.assertFalse(os.path.exists(self.state))

    def test_bad_input_is_silent(self):
        self.write_state(feature_directory="specs/001-x", phase="define", lane="full")
        before = self.raw()
        for payload in ("{not json", "[]", json.dumps({"hook_event_name": "PreToolUse", "tool_input": "x"})):
            self.assertEqual(self.run_hook(payload).strip(), "")
        with open(self.state, "w") as f:
            f.write("{bad")
        self.assertEqual(self.prompt("/stratum:st-plan").strip(), "")
        self.assertEqual(self.raw(), "{bad")
        self.assertNotEqual(before, "{bad")

    def test_hook_registered(self):
        with open(os.path.join(ROOT, "hooks", "commands.json")) as f:
            hooks = json.load(f)["hooks"]
        pre = [e for e in hooks["PreToolUse"] if e.get("matcher") == "Skill|Agent"]
        self.assertEqual(len(pre), 1)
        self.assertIn(CMD, [h["command"] for h in pre[0]["hooks"]])
        post = [e for e in hooks.get("PostToolUse", []) if e.get("matcher") == "Bash|Write|Edit|MultiEdit|Agent"]
        self.assertEqual(len(post), 1)
        self.assertIn(CMD, [h["command"] for h in post[0]["hooks"]])
        self.assertIn(CMD, [h["command"] for e in hooks.get("Stop", []) for h in e["hooks"]])
        self.assertIn(CMD, [h["command"] for e in hooks["UserPromptSubmit"] for h in e["hooks"]])

    def stamp(self, text, sid="s1", age=0):
        sha = None if text is None else hashlib.sha256(text.encode("utf-8")).hexdigest()
        self.put(self.stamp_path(sid), session=sid, sha256=sha, time=time.time() - age)

    def submit(self, text, pid="p2", transcript=None, **fields):
        return self.send("UserPromptSubmit", prompt=text, prompt_id=pid, transcript_path=transcript, **fields)

    def typed(self, text, sid="s1", pid="p2", transcript=None):
        self.stamp(text, sid)
        return self.run_hook({"hook_event_name": "UserPromptSubmit", "prompt": text, "session_id": sid,
                              "prompt_id": pid, **({"transcript_path": transcript} if transcript else {})})

    def grant(self):
        try:
            with open(self.grant_file) as f:
                return json.load(f)
        except OSError:
            return None

    def put_grant(self, **fields):
        self.put(self.grant_file, **{"session": "s1", "prompt_id": "p2", "feature": "specs/001-x", "lane": "full",
                                     "commit": "on", "gates": "on", "ended_by": None,
                                     "time": "2026-12-16T00:00:00Z", **fields})

    def clean(self):
        stamps = [os.path.join(self.proj, ".stratum", n) for n in os.listdir(os.path.join(self.proj, ".stratum"))
                  if n.startswith("st-typed") or n in ("typed", "x.json")]
        for path in (self.grant_file, *stamps):
            if os.path.isdir(path):
                shutil.rmtree(path)
            elif os.path.exists(path):
                os.remove(path)

    def notes(self, out):
        return self.context(out, "UserPromptSubmit") if out.strip() else ""

    def fields(self, rec=None):
        rec = rec if rec is not None else self.grant()
        return {k: v for k, v in rec.items() if k != "time"}

    def gate_transcript(self, reply, prompt=None, extra=()):
        lines = [prompt_line("go", "p1"), reply_line(reply), *extra]
        if prompt is not None:
            lines.append({"type": "user", "origin": {"kind": "human"},
                          "message": {"role": "user", "content": prompt}})
        return self.transcript(*lines)

    def test_grant_task_line(self):
        """G1 a typed task line with trailing phrases writes the grant"""
        both = {"commit": "on", "gates": "on"}
        rows = (("/stratum:st #160 auto gates commit auto", both, None, "auto gates, commit auto"),
                ("/stratum:st-full x auto gates", {"commit": None, "gates": "on"}, "full", "auto gates"),
                ("/stratum:st-fast x commit auto", {"commit": "on", "gates": None}, "fast", "commit auto"),
                ("/stratum:st-define x auto gates", {"commit": None, "gates": "on"}, "full", "auto gates"),
                ("/stratum:st #160 auto gates Commit   AUTO", both, None, "auto gates, commit auto"))
        for line, granted, lane, names in rows:
            with self.subTest("G1 " + line):
                self.clean()
                self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
                out = self.notes(self.typed(line))
                rec = self.grant()
                self.assertIsNotNone(rec)
                self.assertEqual((rec["session"], rec["prompt_id"], rec["feature"], rec["lane"], rec["ended_by"]),
                                 ("s1", "p2", None, lane, None))
                self.assertEqual({"commit": rec["commit"], "gates": rec["gates"]}, granted)
                self.assertRegex(rec["time"], r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$")
                self.assertIn(f"Stratum: grant written: {names}.", out)
                self.assertFalse(os.path.exists(self.stamp_file))

    def test_grant_not_sources(self):
        """G2 SC-002: no grant from any source but a typed prompt of this session"""
        line = "/stratum:st #160 auto gates commit auto"
        sha = hashlib.sha256(line.encode("utf-8")).hexdigest()
        rows = {
            "(a) no stamp": lambda: self.submit(line),
            "(b) sha256 null": lambda: (self.stamp(None), self.submit(line))[1],
            "(c) other session": lambda: (self.put(self.stamp_file, session="s9", sha256=sha, time=time.time()),
                                          self.submit(line))[1],
            "(d) wakeup": lambda: (self.stamp(None), self.submit("/stratum:st #160 auto gates"))[1],
            "(e) skill args": lambda: (self.stamp("/stratum:st-define x auto gates commit auto"), self.send(
                "PreToolUse", tool_name="Skill",
                tool_input={"skill": "stratum:st-define", "args": "x auto gates commit auto"}))[1],
            "(f) stamp 31 s old": lambda: (self.stamp(line, age=31), self.submit(line))[1],
            "(g) one character off": lambda: (self.stamp(line[:-1] + "a"), self.submit(line))[1],
            "(h) text not hash": lambda: (self.put(self.stamp_file, session="s1", sha256=line, time=time.time()),
                                          self.submit(line))[1],
            "(i) subagent": lambda: (self.stamp(line), self.submit(line, agent_id="a1"))[1],
        }
        self.assertNotEqual(sha, line)
        for name, run in rows.items():
            with self.subTest("G2 " + name):
                self.clean()
                self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
                out = run()
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)

    def test_grant_not_positions(self):
        """G3 US3 scenario 3: phrases count only in their exact positions"""
        for text in ("please read about auto gates in the issue", "/stratum:st #160 auto gates and more",
                     "/stratum:st #160\nauto gates", "/stratum:st auto gates", "/stratum:st-plan x auto gates",
                     "/stratum:st-quick x commit auto", "yes"):
            with self.subTest("G3 " + text):
                self.clean()
                self.write_state(lane="full", phase="inspect", feature_directory="specs/001-x")
                out = self.typed(text)
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)

    def test_grant_build_gate(self):
        """G4 US1 scenario 5, FR-003: the build gate answer grants commit"""
        for written in (False, True):
            def run(text, reply=OFFER, extra=(), **state):
                self.clean()
                self.write_state(**state)
                return self.typed(text, pid="p3", transcript=self.gate_transcript(
                    reply, text if written else None, extra))
            with self.subTest("G4 after a task notification", written=written):
                run("yes, commit auto", extra=NOTIFY, phase="inspect", lane="full", feature_directory="specs/001-x")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"]), ("on", None))
            with self.subTest("G4 inspect gate", written=written):
                out = self.notes(run("Yes,  commit AUTO", phase="inspect", lane="full",
                                     feature_directory="specs/001-x"))
                self.assertEqual(self.fields(), {"session": "s1", "prompt_id": "p3", "feature": "specs/001-x",
                                                 "lane": "full", "commit": "on", "gates": None, "ended_by": None})
                self.assertIn("Stratum: grant written: commit auto.", out)
            with self.subTest("G4 fast gate", written=written):
                run("yes commit auto", lane="fast", phase="fast")
                self.assertEqual(self.fields(), {"session": "s1", "prompt_id": "p3", "feature": None,
                                                 "lane": "fast", "commit": "on", "gates": None, "ended_by": None})
            rows = (("plan phase", "yes, commit auto", OFFER, "plan"),
                    ("no quoted offer", "yes, commit auto", "OK to build? Answer yes, or yes, commit auto.",
                     "inspect"),
                    ("plain yes", "yes", OFFER, "inspect"),
                    ("no gate open", "yes, commit auto", OFFER, "build"))
            for name, text, reply, phase in rows:
                with self.subTest("G4 " + name, written=written):
                    out = run(text, reply, phase=phase, lane="full", feature_directory="specs/001-x")
                    self.assertIsNone(self.grant())
                    self.assertNotIn("grant written", out)

    def test_grant_grill_answer(self):
        """G5 the answer to the grill's last question grants each offered phrase"""
        one = 'Last question: answer "auto gates" or "no".'
        three = 'Last question: answer "auto gates", "commit auto", "auto gates commit auto" or "no".'
        for written in (False, True):
            def run(text, reply, phase="define"):
                self.clean()
                self.write_state(phase=phase, lane="full", feature_directory="specs/001-x", define_before=[])
                return self.typed(text, pid="p3", transcript=self.gate_transcript(reply, text if written else None))
            with self.subTest("G5 plan phase", written=written):
                run("auto gates", one, phase="plan")
                self.assertIsNone(self.grant())
            with self.subTest("G5 auto gates", written=written):
                out = self.notes(run("auto gates", one))
                self.assertEqual(self.fields(), {"session": "s1", "prompt_id": "p3", "feature": None,
                                                 "lane": "full", "commit": None, "gates": "on", "ended_by": None})
                self.assertIn("Stratum: grant written: auto gates.", out)
            with self.subTest("G5 commit auto not offered", written=written):
                run("commit auto", one)
                self.assertIsNone(self.grant())
            with self.subTest("G5 both", written=written):
                out = self.notes(run("auto gates commit auto", three))
                self.assertEqual((self.grant()["commit"], self.grant()["gates"]), ("on", "on"))
                self.assertIn("Stratum: grant written: auto gates, commit auto.", out)

    def test_grant_not_worker(self):
        """G6 FR-014: a pane worker checkout writes no grant"""
        self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
        open(os.path.join(self.proj, ".stratum", "worker"), "w").close()
        self.typed("/stratum:st #160 auto gates commit auto")
        self.assertIsNone(self.grant())

    def test_grant_ends(self):
        """G7 data-model E2 end table"""
        base = dict(feature_directory="specs/001-x", phase="build", lane="full")
        fast = dict(lane="fast", phase="fast")

        def ends(name, run, want_commit, want_gates, by, state=base, **record):
            with self.subTest("G7 " + name):
                self.clean()
                self.write_state(**state)
                self.put_grant(**record)
                run()
                rec = self.grant()
                self.assertEqual((rec["commit"], rec["gates"], rec["ended_by"]), (want_commit, want_gates, by))
                return rec

        def same(name, run, state=base, merged=False, **record):
            with self.subTest("G7 control " + name):
                self.clean()
                self.write_state(**state)
                self.put_grant(**record)
                before = self.fields() if not merged else {**self.fields(), "prompt_id": "p3"}
                stamp = self.grant()["time"]
                run()
                self.assertEqual(self.fields(), before)
                if not merged:
                    self.assertEqual(self.grant()["time"], stamp)

        def new_spec():
            self.spec_folder("002-y")
            self.post_tool("Write")
        define = dict(phase="define", lane="full", feature_directory="specs/001-x", define_before=[])

        ends("build done", lambda: self.stop_event(self.transcript(prompt_line("go"), reply_line("Build done."))),
             "ended", "on", "build")
        ends("close", lambda: self.pre_skill("stratum:st-close"), "ended", "on", "build")
        ends("phase done", lambda: self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done"))),
             "ended", "ended", "done")
        ends("feature", new_spec, "ended", "ended", "feature", state=define)
        rec = ends("feature bind", new_spec, "on", "on", None, state=define, feature=None)
        self.assertEqual(rec["feature"], "specs/002-y")
        fast_skill = lambda: self.send("PreToolUse", tool_name="Skill", tool_input={"skill": "stratum:st-fast"},
                                       prompt_id="p3")
        ends("lane", fast_skill, "ended", "ended", "lane")
        rec = ends("lane bind", fast_skill, "on", "on", None, lane=None)
        self.assertEqual(rec["lane"], "fast")
        ends("new run", lambda: self.submit("/stratum:st next task", pid="p3"), "ended", "ended", "new run")
        ends("session end", lambda: self.send("SessionEnd"), "ended", "ended", "session")
        for source in ("resume", "clear"):
            ends("session start " + source, lambda: self.send("SessionStart", source=source),
                 "ended", "ended", "session")

        gate = lambda text: lambda: self.typed(text, pid="p3", transcript=self.gate_transcript(FAST_GATE))
        mark = lambda text: lambda: self.typed(text, pid="p3",
                                               transcript=self.gate_transcript("Pick one: A or B.\n" + MARK))
        fast_record = dict(gates=None, lane="fast", feature=None)
        ends("refused fast gate", gate("no"), "ended", None, "refused", state=fast, **fast_record)
        ends("refused mark", mark("B"), "ended", "ended", "refused")
        ends("refused option code", mark("064"), "ended", "ended", "refused")
        for name, extra in (("task notification", NOTIFY), ("local command", LOCAL)):
            ends("refused after a " + name, lambda: self.typed("no", pid="p3", transcript=self.gate_transcript(
                "Pick one: A or B.\n" + MARK, extra=extra)), "ended", "ended", "refused")
        with self.subTest("G7 new run with a lone surrogate"):
            line = "/stratum:st x \ud83d auto gates"
            for stamped in (False, True):
                self.clean()
                self.write_state(**base)
                self.put_grant()
                if stamped:
                    self.put(self.stamp_file, session="s1", sha256="0" * 64, time=time.time())
                self.submit(line, pid="p3")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                                 ("ended", "ended", "new run"))
        for text in ("yes", "Yes.", "Yes,  commit AUTO!"):
            same("fast gate " + text, gate(text), state=fast, merged="commit" in text, **fast_record)
        same("grill code", lambda: self.typed("064", pid="p3", transcript=self.gate_transcript(
            "Q3. Which store? A: 064  B: 065")), state=dict(phase="define", lane="full"), gates=None)
        same("offer with no gate open", gate("no"), **fast_record)
        with self.subTest("G7 control quick plan"):
            self.clean()
            self.write_state(lane="quick", phase="quick", feature_directory="specs/001-x")
            self.put_grant(lane="quick", gates=None)
            before = self.fields()
            self.submit("/stratum:st-plan x", pid="p3")
            self.assertEqual(self.fields(), before)
        same("no without gate", lambda: self.typed("no", pid="p3", transcript=self.gate_transcript("Done. Next?")),
             state=fast, **fast_record)
        same("no from subagent", lambda: (self.stamp("no"), self.submit(
            "no", pid="p3", transcript=self.gate_transcript(FAST_GATE), agent_id="a1")), state=fast, **fast_record)
        same("untyped no", lambda: self.submit("no", pid="p3", transcript=self.gate_transcript(FAST_GATE)),
             state=fast, **fast_record)
        same("wakeup no", lambda: (self.stamp(None), self.submit(
            "no", pid="p3", transcript=self.gate_transcript(FAST_GATE))), state=fast, **fast_record)
        same("compact", lambda: self.send("SessionStart", source="compact"))
        same("other session end", lambda: self.send("SessionEnd", session_id="s9"))
        same("build skill", lambda: self.pre_skill("stratum:st-build"))

    def test_grant_sticky(self):
        """G8 D39: an end is never undone"""
        self.write_state(feature_directory="specs/001-x", phase="close", lane="full")
        self.put_grant()
        self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done")))
        self.assertEqual((self.grant()["commit"], self.grant()["gates"]), ("ended", "ended"))
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
        self.stop_event()
        self.pre_skill("stratum:st-build")
        self.typed("hello")
        self.assertEqual((self.grant()["commit"], self.grant()["gates"]), ("ended", "ended"))
        self.typed("/stratum:st next auto gates commit auto", pid="p4")
        rec = self.grant()
        self.assertEqual((rec["commit"], rec["gates"], rec["ended_by"], rec["prompt_id"]), ("on", "on", None, "p4"))

    def test_grant_merge(self):
        """G9 a later build gate answer merges into a live record"""
        def answer():
            self.write_state(phase="inspect", lane="full", feature_directory="specs/001-x")
            self.typed("yes, commit auto", pid="p3", transcript=self.gate_transcript(OFFER))
        with self.subTest("G9 merge"):
            self.write_state(lane="full", phase="done")
            self.typed("/stratum:st #160 auto gates")
            answer()
            self.assertEqual(self.fields(), {"session": "s1", "prompt_id": "p3", "feature": "specs/001-x",
                                             "lane": "full", "commit": "on", "gates": "on", "ended_by": None})
        for name, record in (("commit ended", dict(commit="ended", gates="on", ended_by="build")),
                             ("gates ended", dict(commit=None, gates="ended", ended_by="refused"))):
            with self.subTest("G9 new record, " + name):
                self.clean()
                self.put_grant(**record)
                answer()
                self.assertEqual(self.fields(), {"session": "s1", "prompt_id": "p3", "feature": "specs/001-x",
                                                 "lane": "full", "commit": "on", "gates": None, "ended_by": None})

    def test_grant_commit_mode_note(self):
        """G10 FR-006: the commit mode note"""
        note = "Stratum: commit mode is auto."
        guard = os.path.join(self.proj, ".stratum", "git-guard.json")
        self.write_state(lane="full", phase="build", feature_directory="specs/001-x")
        with self.subTest("G10 file"):
            self.put(guard, commit="auto")
            self.assertTrue(self.notes(self.submit("hello")).endswith(note))
        with self.subTest("G10 option"):
            os.remove(guard)
            self.env = {"CLAUDE_PLUGIN_OPTION_COMMIT": "auto"}
            self.assertTrue(self.notes(self.submit("hello")).endswith(note))
        with self.subTest("G10 ask"):
            self.env = {}
            self.put(guard, commit="ask")
            self.assertNotIn(note, self.submit("hello"))
            os.remove(guard)
            self.assertNotIn(note, self.submit("hello"))

    def test_ph1_commit_mode_note_reads_the_project(self):
        main, linked = self.make_worktree()
        note = "Stratum: commit mode is auto."
        guard = os.path.join(main, ".stratum", "git-guard.json")
        self.put(guard, commit="ask")
        self.env = {"CLAUDE_PROJECT_DIR": main, "CLAUDE_PLUGIN_OPTION_COMMIT": "auto"}
        with self.subTest("PH1 project asks, linked worktree has no guard file"):
            self.assertNotIn(note, self.send("UserPromptSubmit", linked, prompt="hello"))
        with self.subTest("PH1 control: no guard file in the project, option auto"):
            os.remove(guard)
            self.assertIn(note, self.send("UserPromptSubmit", main, prompt="hello"))

    def test_grant_bad_files(self):
        """G11 broken record and stamp files"""
        line = "/stratum:st #160 auto gates commit auto"
        self.write_state(lane="full", phase="done")
        with self.subTest("G11 bad record"):
            with open(self.grant_file, "w") as f:
                f.write("{bad")
            self.typed(line)
            self.assertEqual((self.grant()["commit"], self.grant()["gates"]), ("on", "on"))
        with self.subTest("G11 bad stamp"):
            self.clean()
            os.makedirs(os.path.dirname(self.stamp_file))
            with open(self.stamp_file, "w") as f:
                f.write("[]")
            self.submit(line)
            self.assertIsNone(self.grant())
            self.assertFalse(os.path.exists(self.stamp_file))

    def test_grant_hooks_registered(self):
        """G12 contract C7"""
        with open(os.path.join(ROOT, "hooks", "commands.json")) as f:
            hooks = json.load(f)["hooks"]
        self.assertIn(CMD, [h["command"] for e in hooks["SessionEnd"] for h in e["hooks"]])
        start = [e for e in hooks["SessionStart"] if e.get("matcher") == "resume|clear"
                 and CMD in [h["command"] for h in e["hooks"]]]
        self.assertEqual(len(start), 1)

    def test_grant_stamp_consumed(self):
        """G13 each stamp is used once"""
        rows = (("hello", "full", 0), ("please read about auto gates in the issue", "full", 0),
                ("yes, commit auto", "build", 0), ("/stratum:st #160 auto gates", "full", 31))
        for text, phase, age in rows:
            with self.subTest("G13 " + text):
                self.clean()
                self.write_state(lane="full", phase=phase, feature_directory="specs/001-x")
                self.stamp(text, age=age)
                self.submit(text, transcript=self.gate_transcript(OFFER))
                self.assertFalse(os.path.exists(self.stamp_file))
                self.assertIsNone(self.grant())

    def test_grant_lane_binds_everywhere(self):
        """G14 D54: the record lane binds wherever the state lane changes"""
        fast = dict(lane="fast", phase="fast")
        ended = lambda: (self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"])
        with self.subTest("G14 (a) typed st-design is a new run"):
            self.write_state(**fast)
            self.put_grant(lane="fast", feature=None)
            self.submit("/stratum:st-design x", pid="p3")
            self.assertEqual(ended(), ("ended", "ended", "new run"))
        with self.subTest("G14 (a2) routed design start ends a fast record"):
            self.clean()
            self.write_state(**fast)
            self.put_grant(lane="fast", feature=None)
            self.pre_skill("stratum:st-design", self.transcript(prompt_line("go"),
                                                                reply_line("Lane: design, risk none (x)")))
            self.assertEqual(self.read_state()["lane"], "design")
            self.assertEqual(ended(), ("ended", "ended", "lane"))
        with self.subTest("G14 (b) routed quick binds the lane"):
            self.clean()
            self.write_state(lane=None, phase=None)
            self.put_grant(lane=None, feature=None)
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: Quick, risk low (x)")))
            self.assertEqual(self.read_state()["lane"], "quick")
            self.assertEqual((self.grant()["lane"], self.grant()["commit"], self.grant()["gates"]),
                             ("quick", "on", "on"))
        with self.subTest("G14 (c) control: screen task design inside a build"):
            self.clean()
            self.write_state(lane="full", phase="build")
            self.put_grant(lane="full", gates=None)
            before, state = self.fields(), self.raw()
            self.pre_skill("stratum:st-design")
            self.assertEqual(self.fields(), before)
            self.assertEqual(self.raw(), state)
        with self.subTest("G14 (d) control: quick lane keeps its phase"):
            self.clean()
            self.write_state(lane="quick", phase="quick")
            self.put_grant(lane="quick", feature=None)
            before = self.fields()
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: quick, risk none (x)")))
            self.assertEqual(self.read_state()["phase"], "quick")
            self.assertEqual(self.fields(), before)
        with self.subTest("G14 (e) routed quick after an earlier quick run binds the lane"):
            self.clean()
            self.write_state(lane="quick", phase="done")
            self.put_grant(lane=None, feature=None)
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: Quick, risk low (x)")))
            self.assertEqual(self.grant()["lane"], "quick")
        with self.subTest("G14 (f) quick replay after a later fast start"):
            self.clean()
            self.write_state(lane="fast", phase="fast")
            self.put_grant(lane="fast", feature=None)
            before = self.fields()
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: Quick, risk low (x)"),
                                           skill_line("stratum:st-fast")))
            self.assertEqual((self.read_state()["lane"], self.read_state()["phase"]), ("fast", "fast"))
            self.assertEqual(self.fields(), before)
        with self.subTest("G14 (g) control: a quick start after the quick line still routes quick"):
            self.clean()
            self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
            self.put_grant(lane=None, feature=None)
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: Quick, risk low (x)"),
                                           skill_line("stratum:st-quick")))
            self.assertEqual((self.read_state()["lane"], self.read_state()["phase"]), ("quick", None))
            self.assertEqual(self.grant()["lane"], "quick")

    def test_grant_gate_needs_full_offer(self):
        """G15 D55: a phrase quoted in prose opens no gate"""
        rows = (("inspect", 'We discuss the label "yes, commit auto" here.', "yes, commit auto"),
                ("define", 'The flag is called "auto gates".', "auto gates"))
        for phase, reply, text in rows:
            with self.subTest("G15 " + phase):
                self.clean()
                self.write_state(phase=phase, lane="full", feature_directory="specs/001-x", define_before=[])
                out = self.typed(text, pid="p3", transcript=self.gate_transcript(reply))
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)

    def test_grant_other_session_ends(self):
        """G16 D64: another session's prompt or start leaves this checkout's record"""
        def run(name, send):
            with self.subTest("G16 " + name):
                self.clean()
                self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
                self.put_grant()
                before = self.fields()
                send()
                self.assertEqual(self.fields(), before)
        run("prompt s9", lambda: self.prompt("hello", sid="s9"))
        run("session start s9", lambda: self.send("SessionStart", source="startup", session_id="s9"))
        run("control prompt s9 subagent", lambda: self.run_hook({
            "hook_event_name": "UserPromptSubmit", "prompt": "hello", "session_id": "s9", "agent_id": "a1"}))
        run("control session end s9", lambda: self.send("SessionEnd", session_id="s9"))
        run("control prompt s1", lambda: self.prompt("hello"))
        for name, age in (("fresh s9 stamp stays", 0), ("stale s9 stamp stays", 31)):
            with self.subTest("G16 " + name):
                self.clean()
                self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
                self.stamp("hello", sid="s9", age=age)
                self.prompt("hello")
                self.assertTrue(os.path.exists(self.stamp_path("s9")))

    def test_grant_define_redo_binds_feature(self):
        """G17 D58: a grill grant in a Define redo binds its feature"""
        self.write_state(phase="define", lane="full", feature_directory="specs/001-x")
        self.typed("commit auto", pid="p3", transcript=self.gate_transcript(
            'Last question: answer "auto gates", "commit auto", "auto gates commit auto" or "no".'))
        self.assertEqual((self.grant()["feature"], self.grant()["commit"]), ("specs/001-x", "on"))

    def test_grant_auto_gates_note(self):
        """G18 D63: the owning session's main-thread prompt says auto gates are on"""
        note = "Stratum: auto gates on."
        rows = (("s1 on", dict(), dict(), True),
                ("s9", dict(), dict(session_id="s9"), False),
                ("gates ended", dict(gates="ended"), dict(), False),
                ("subagent", dict(), dict(agent_id="a1"), False))
        for name, record, fields, want in rows:
            with self.subTest("G18 " + name):
                self.clean()
                self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
                self.put_grant(**record)
                out = self.notes(self.submit("hello", **fields))
                self.assertEqual(note in out, want)
        with self.subTest("G18 task line grants auto gates"):
            self.clean()
            self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
            self.put(os.path.join(self.proj, ".stratum", "git-guard.json"), commit="auto")
            out = self.notes(self.typed("/stratum:st-full #160 auto gates"))
            self.assertLess(out.index("Stratum: grant written: auto gates."), out.index(note))
            self.assertTrue(out.endswith(note + " Stratum: commit mode is auto."), out)
        for text, want in (("no", False), ("yes", True)):
            with self.subTest("G18 fast gate answer " + text):
                self.clean()
                self.write_state(lane="fast", phase="fast")
                self.put_grant(lane="fast", feature=None)
                out = self.notes(self.typed(text, pid="p3", transcript=self.gate_transcript(FAST_GATE)))
                self.assertEqual(note in out, want)

    def test_grant_grill_line(self):
        """G19 D64: each grill phrase must sit on the last question line"""
        self.write_state(phase="define", lane="full", feature_directory="specs/001-x", define_before=[])
        out = self.typed("auto gates", pid="p3", transcript=self.gate_transcript(
            'We talk about "auto gates" here.\nLast question: answer "commit auto" or "no".'))
        self.assertIsNone(self.grant())
        self.assertNotIn("grant written", out)

    def test_grant_note_run_checks(self):
        """G20 D68: the auto gates note needs a record that passes the guard's run checks"""
        note = "Stratum: auto gates on."
        plan = dict(lane="full", phase="plan", feature_directory="specs/001-x")
        rows = (("quick lane", dict(lane="quick"), dict(plan, lane="quick"), False),
                ("other feature", dict(), dict(plan, feature_directory="specs/002-y"), False),
                ("close", dict(), dict(plan, phase="close"), False),
                ("done", dict(), dict(plan, phase="done"), False),
                ("design", dict(lane="design", feature=None), dict(lane="design", phase="design"), False),
                ("record lane null", dict(lane=None), plan, False),
                ("control", dict(), plan, True),
                ("control record feature null", dict(feature=None), plan, True))
        for name, record, state, want in rows:
            with self.subTest("G20 " + name):
                self.clean()
                self.write_state(**state)
                self.put_grant(**record)
                self.assertEqual(note in self.notes(self.submit("hello")), want)
        for skill in ("stratum:st-plan", "stratum:st-inspect"):
            with self.subTest("G20 " + skill + " after a quick route"):
                self.clean()
                self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
                self.put_grant(lane=None, feature=None)
                lines = (prompt_line("go"), reply_line("Lane: Quick, risk low (x)"))
                self.pre_agent(self.transcript(*lines))
                self.pre_skill(skill, self.transcript(*lines, skill_line(skill)))
                rec, state = self.grant(), self.read_state()
                self.assertEqual((state["lane"], rec["lane"], rec["gates"]), ("quick", "quick", "on"))
                self.assertNotIn(note, self.notes(self.submit("hello")))

    def test_grant_lane_start_note(self):
        """G23 D71: a lane start of the gates owner says whether auto gates hold"""
        on, off = "Stratum: auto gates on.", "Stratum: auto gates off."
        pre = lambda out: self.context(out, "PreToolUse") if out.strip() else ""
        line = "/stratum:st #160 auto gates"
        with self.subTest("G23 router task line, then fast, then a quick route"):
            self.clean()
            self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
            out = self.notes(self.typed(line, pid="p1"))
            self.assertIn("Stratum: grant written: auto gates.", out)
            self.assertNotIn(on, out)
            self.assertIsNone(self.grant()["lane"])
            out = pre(self.pre_skill("stratum:st-fast", self.transcript(prompt_line(line),
                                                                         skill_line("stratum:st-fast"))))
            self.assertIn(on, out)
            self.assertNotIn(off, out)
            out = pre(self.pre_agent(self.transcript(prompt_line("next"), reply_line("Lane: Quick, risk low (x)"))))
            self.assertIn(off, out)
            self.assertNotIn(on, out)
        for skill in ("stratum:st-plan", "stratum:st-inspect"):
            with self.subTest("G23 " + skill + " after a quick route"):
                self.clean()
                self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
                self.put_grant(lane=None, feature=None)
                lines = (prompt_line("go"), reply_line("Lane: Quick, risk low (x)"))
                self.assertIn(off, pre(self.pre_agent(self.transcript(*lines))))
                self.assertIn(off, pre(self.pre_skill(skill, self.transcript(*lines, skill_line(skill)))))
        quick = lambda: self.transcript(prompt_line("go"), reply_line("Lane: Quick, risk low (x)"))
        rows = (("subagent", dict(), lambda: self.send("PreToolUse", tool_name="Skill", agent_id="a1",
                                                       tool_input={"skill": "stratum:st-fast"})),
                ("no lane start", dict(), lambda: self.pre_skill("stratum:st-review")),
                ("after the agent", dict(lane=None), lambda: self.post_tool("Agent", quick())))
        for name, record, run in rows:
            with self.subTest("G23 no note: " + name):
                self.clean()
                self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
                if record is not None:
                    self.put_grant(**record)
                self.assertNotIn("auto gates", run())
        for name, record in (("no record", None), ("gates not on", dict(gates=None)),
                             ("other session", dict(session="s9"))):
            with self.subTest("G23 off: " + name):
                self.clean()
                self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
                if record is not None:
                    self.put_grant(**record)
                out = pre(self.pre_skill("stratum:st-fast"))
                self.assertIn(off, out)
                self.assertNotIn(on, out)
        with self.subTest("G23 gates ended: off"):
            self.clean()
            self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
            self.put_grant(gates="ended")
            out = pre(self.pre_skill("stratum:st-fast"))
            self.assertIn(off, out)
            self.assertNotIn(on, out)

    def test_grant_note_record_replaced(self):
        """G32 D78 (1): every main-thread lane start says on or off, whoever owns the record"""
        pre = lambda out: self.context(out, "PreToolUse")
        self.write_state(lane="full", phase="define", feature_directory="specs/001-x")
        self.put_grant(commit=None)
        self.assertIn("Stratum: auto gates on.", pre(self.pre_skill("stratum:st-plan")))
        self.typed("/stratum:st #161 auto gates", sid="s9", pid="p9")
        self.assertEqual((self.grant()["session"], self.grant()["gates"]), ("s9", "on"))
        out = pre(self.pre_skill("stratum:st-inspect"))
        self.assertIn("Stratum: auto gates off.", out)
        self.assertNotIn("Stratum: auto gates on.", out)

    def test_lock_failure(self):
        """G33 D78 (2): a .stratum folder that cannot be locked writes no grant and ends this session's grants"""
        folder = os.path.join(self.proj, ".stratum")

        def locked_out(run):
            os.chmod(folder, 0o300)
            try:
                return run()
            finally:
                os.chmod(folder, 0o755)

        def opens():
            try:
                os.close(os.open(folder, os.O_RDONLY))
            except OSError:
                return False
            return True
        if locked_out(opens):
            self.skipTest("a privileged runner opens a 0300 folder, so the lock failure cannot be simulated")
        line = "/stratum:st #160 auto gates"
        with self.subTest("G33 no grant from a task line"):
            self.clean()
            self.write_state(lane="full", phase="done", feature_directory="specs/001-x")
            self.stamp(line)
            out = locked_out(lambda: self.prompt(line))
            self.assertIsNone(self.grant())
            self.assertNotIn("grant written", out)
        for name, sid, want in (("own record ends", "s1", ("ended", "ended", "lock")),
                                ("control: another session's record stays", "s9", ("on", "on", None))):
            with self.subTest("G33 " + name):
                self.clean()
                self.write_state(lane="full", phase="build", feature_directory="specs/001-x")
                self.put_grant(session=sid)
                locked_out(lambda: self.prompt("hello"))
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]), want)
        with self.subTest("G33 phase and label still run"):
            self.clean()
            self.write_state(lane="full", phase="define", feature_directory="specs/001-x")
            out = locked_out(lambda: self.prompt("/stratum:st-plan"))
            self.assertEqual(self.read_state()["phase"], "plan")
            self.assertIn("Start your reply with [Full lane | Plan].", out)

    def gates_check(self, sid="s1", cwd=None):
        env = {k: v for k, v in self.hook_env().items() if k != "CLAUDE_CODE_SESSION_ID"}
        if sid is not None:
            env["CLAUDE_CODE_SESSION_ID"] = sid
        files = lambda: sorted((os.path.relpath(os.path.join(r, n), self.proj), open(os.path.join(r, n), "rb").read())
                               for r, _, names in os.walk(os.path.join(self.proj, ".stratum")) for n in names)
        before = files()
        r = subprocess.run([sys.executable, HOOK, "--gates"], cwd=cwd or self.proj, input="", capture_output=True,
                           text=True, timeout=5, env=env)
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        self.assertEqual(files(), before)
        return r.stdout

    def test_gates_check(self):
        """G34 D79 (1): --gates prints the note's check for CLAUDE_CODE_SESSION_ID and writes nothing"""
        on, off = "auto gates on\n", "auto gates off\n"
        plan = dict(lane="full", phase="plan", feature_directory="specs/001-x")

        def row(name, want, state=plan, record=None, sid="s1", sub=None, cwd=None):
            with self.subTest("G34 " + name):
                self.clean()
                if state is None:
                    os.path.exists(self.state) and os.remove(self.state)
                else:
                    self.write_state(**state)
                if record is not None:
                    self.put_grant(**record)
                self.stamp("hello")
                if sub:
                    sub()
                self.assertEqual(self.gates_check(sid, cwd), want)
        row("own live record", on, record={})
        os.makedirs(os.path.join(self.proj, "a", "b"))
        row("subfolder cwd finds .stratum", on, record={}, cwd=os.path.join(self.proj, "a", "b"))
        row("record ended by another session's change", off, record={},
            sub=lambda: self.skill("stratum:st-inspect", sid="s9"))
        row("another session's record", off, record=dict(session="s9"))
        row("state session another", off, state=dict(plan, session="s9"), record={})
        row("no record", off)
        row("no state", off, state=None, record={})
        row("missing session id", off, record={}, sid=None)
        row("invalid session id", off, record=dict(session="../x"), sid="../x")
        row("empty session id", off, record=dict(session=""), sid="")
        with self.subTest("G34 takes no lock"):
            self.clean()
            self.write_state(**plan)
            self.put_grant()
            fd = os.open(os.path.join(self.proj, ".stratum"), os.O_RDONLY)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX)
                self.assertEqual(self.gates_check(), on)
            finally:
                os.close(fd)

    def test_grant_build_skill_under_fast(self):
        """G27 D77 (1): an st-build Skill start under Fast moves the lane to full and ends the Fast grants"""
        for feature in ("specs/001-x", None):
            with self.subTest("G27 st-build", feature=feature):
                self.clean()
                self.write_state(lane="fast", phase="fast", feature_directory=feature)
                self.put_grant(lane="fast", feature=None)
                out = self.context(self.pre_skill("stratum:st-build"), "PreToolUse")
                self.assertEqual(self.read_state()["lane"], "full")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                                 ("ended", "ended", "lane"))
                self.assertIn("Stratum: auto gates off.", out)
        with self.subTest("G27 control: the Fast build agent keeps the lane"):
            self.clean()
            self.write_state(lane="fast", phase="fast")
            self.put_grant(lane="fast", feature=None)
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: fast, risk low (x)")))
            self.assertEqual(self.read_state()["lane"], "fast")
            self.assertEqual(self.grant()["gates"], "on")

    def test_grant_note_after_end(self):
        """G28 D77 (2): an ended own grant makes the next lane start say off"""
        pre = lambda out: self.context(out, "PreToolUse")
        self.write_state(lane="full", phase="define", feature_directory="specs/001-x")
        self.put_grant(commit=None)
        self.assertIn("Stratum: auto gates on.", pre(self.pre_skill("stratum:st-plan")))
        self.skill("stratum:st-inspect", sid="s9")
        self.assertEqual((self.grant()["gates"], self.grant()["ended_by"]), ("ended", "session"))
        out = pre(self.pre_skill("stratum:st-inspect"))
        self.assertIn("Stratum: auto gates off.", out)
        self.assertNotIn("Stratum: auto gates on.", out)

    def test_hook_lock(self):
        """G29 D77 (3): a hook run waits for the lock on .stratum and reads after it"""
        with self.subTest("G29 waits, then keeps the other write"):
            self.write_state(lane="full", phase="build", feature_directory="specs/001-x")
            self.put_grant()
            fd = os.open(os.path.join(self.proj, ".stratum"), os.O_RDONLY)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX)
                p = subprocess.Popen([sys.executable, HOOK], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.PIPE, text=True, env=self.hook_env())
                with self.assertRaises(subprocess.TimeoutExpired):
                    p.communicate(json.dumps({"cwd": self.proj, "hook_event_name": "SessionEnd", "session_id": "s1"}),
                                  timeout=1)
                self.put_grant(prompt_id="p9")
            finally:
                os.close(fd)
            try:
                _, err = p.communicate(timeout=10)
            except subprocess.TimeoutExpired:
                p.kill()
                p.wait()
                raise
            self.assertEqual(p.returncode, 0, err)
            self.assertEqual((self.grant()["prompt_id"], self.grant()["commit"], self.grant()["gates"]),
                             ("p9", "ended", "ended"))
        with self.subTest("G29 no fcntl module"):
            if "fcntl" in sys.builtin_module_names:
                self.skipTest("fcntl is built into this Python, so a stub cannot hide it")
            stub = os.path.join(self.proj, "stub")
            os.makedirs(stub)
            with open(os.path.join(stub, "fcntl.py"), "w") as f:
                f.write("raise ImportError('no fcntl')\n")
            self.clean()
            self.write_state(lane="full", phase="plan", feature_directory="specs/001-x")
            self.put_grant()
            line = "/stratum:st-full x auto gates"
            self.stamp(line)
            self.env = {"PYTHONPATH": stub}
            try:
                out = self.notes(self.prompt(line))
            finally:
                self.env = {}
            self.assertIn("Start your reply with [Full lane | Plan].", out)
            self.assertNotIn("grant written", out)
            self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                             ("ended", "ended", "lock"))
        with self.subTest("G29 no .stratum folder"):
            with tempfile.TemporaryDirectory() as plain:
                self.assertEqual(self.run_hook({"hook_event_name": "UserPromptSubmit", "prompt": "/stratum:st-plan",
                                                "session_id": "s1"}, cwd=plain), "")
                self.assertEqual(os.listdir(plain), [])

    def test_grant_note_state_owner(self):
        """G30 D77 (4): the note needs the state's session to be null or the record's"""
        self.write_state(lane="full", phase="plan", feature_directory="specs/001-x", session="s9")
        self.put_grant()
        self.assertNotIn("Stratum: auto gates on.", self.notes(self.prompt("hello")))
        self.assertIn("Stratum: auto gates on.", self.context(self.pre_skill("stratum:st-inspect"), "PreToolUse"))
        self.assertEqual(self.read_state()["session"], "s1")
        with self.subTest("G30 task line, then the lane start owns the state"):
            self.clean()
            self.write_state(lane="full", phase="done", feature_directory="specs/001-x", session="s9")
            self.typed("/stratum:st #160 auto gates")
            out = self.context(self.pre_skill("stratum:st-fast"), "PreToolUse")
            self.assertIn("Stratum: auto gates on.", out)

    def test_lane_start_owns_state(self):
        """G31 D77 (5): a main-thread lane start writes session even in the same phase"""
        fast = dict(lane="fast", phase="fast")
        for name, start in (("skill", lambda: self.pre_skill("stratum:st-fast")),
                            ("prompt", lambda: self.submit("/stratum:st-fast x", pid="p3"))):
            with self.subTest("G31 " + name):
                self.clean()
                self.write_state(session="s9", **fast)
                start()
                self.assertEqual(self.read_state()["session"], "s1")
                out = self.typed("yes, commit auto", pid="p4", transcript=self.gate_transcript(FAST_GATE))
                self.assertIn("Stratum: grant written: commit auto.", out)
                self.assertEqual(self.grant()["commit"], "on")
        with self.subTest("G31 subagent start writes no session"):
            self.clean()
            self.write_state(session="s9", **fast)
            self.send("PreToolUse", tool_name="Skill", tool_input={"skill": "stratum:st-fast"}, agent_id="a1")
            self.assertEqual(self.read_state()["session"], "s9")
        with self.subTest("G31 another session's start ends the record"):
            self.clean()
            self.write_state(session="s1", **fast)
            self.put_grant(lane="fast", feature=None)
            self.skill("stratum:st-fast", sid="s9")
            self.assertEqual(self.read_state()["session"], "s9")
            self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                             ("ended", "ended", "session"))

    def test_grant_state_session(self):
        """G24 D73: a state change from another session ends the record and blocks its gate grants"""
        ended = lambda: (self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"])
        with self.subTest("G24 B's st-inspect start ends A's record"):
            self.clean()
            self.write_state(lane="full", phase="plan", feature_directory="specs/001-x", session="s1")
            self.put_grant(commit=None)
            self.skill("stratum:st-inspect", sid="s9")
            self.assertEqual((self.read_state()["phase"], self.read_state()["session"]), ("inspect", "s9"))
            self.assertEqual(ended(), (None, "ended", "session"))
            out = self.typed("yes, commit auto", pid="p3", transcript=self.gate_transcript(OFFER))
            self.assertEqual(ended(), (None, "ended", "session"))
            self.assertNotIn("grant written", out)
        for name, fields in (("B's Define end ends A's task-line record", {}),
                             ("a subagent Define end ends A's task-line record", {"agent_id": "a1"})):
            with self.subTest("G24 " + name):
                self.clean()
                shutil.rmtree(os.path.join(self.proj, "specs"), ignore_errors=True)
                self.write_state(lane="full", phase="done")
                self.typed("/stratum:st #160 auto gates")
                self.assertEqual((self.grant()["feature"], self.grant()["gates"]), (None, "on"))
                self.write_state(lane="full", phase="define", define_before=[])
                self.spec_folder("002-y")
                self.send("PostToolUse", tool_name="Write", tool_input={"file_path": "x"}, session_id="s9", **fields)
                self.assertEqual(self.read_state()["feature_directory"], "specs/002-y")
                self.assertEqual(self.read_state()["session"], "s9")
                self.assertEqual(ended(), (None, "ended", "session"))
        with self.subTest("G24 B's prompt that changes no state"):
            self.clean()
            self.write_state(lane="full", phase="build", feature_directory="specs/001-x", session="s1")
            self.put_grant()
            before, state = self.fields(), self.raw()
            self.prompt("hello", sid="s9")
            self.assertEqual(self.fields(), before)
            self.assertEqual(self.raw(), state)
        with self.subTest("G24 session written only on a change"):
            self.clean()
            self.write_state(lane="full", phase="build", feature_directory="specs/001-x")
            self.prompt("hello")
            self.assertNotIn("session", self.read_state())
            self.send("PreToolUse", tool_name="Skill", tool_input={"skill": "stratum:st-close"}, agent_id="a1",
                      session_id="s9")
            self.assertEqual((self.read_state()["phase"], self.read_state()["session"]), ("close", "s9"))
            self.skill("stratum:st-plan")
            self.assertEqual((self.read_state()["phase"], self.read_state()["session"]), ("plan", "s1"))
        with self.subTest("G24 task line while the state names another session"):
            self.clean()
            self.write_state(lane="full", phase="done", feature_directory="specs/001-x", session="s9")
            out = self.typed("/stratum:st #160 auto gates")
            self.assertEqual((self.grant()["session"], self.grant()["gates"]), ("s1", "on"))
            self.assertIn("Stratum: grant written: auto gates.", out)
        rows = (("build gate", "yes, commit auto", OFFER, dict(phase="inspect", lane="full")),
                ("fast plan gate", "yes, commit auto", FAST_GATE, dict(phase="fast", lane="fast")),
                ("grill last question", "auto gates", 'Last question: answer "auto gates" or "no".',
                 dict(phase="define", lane="full", define_before=[])))
        for name, text, reply, state in rows:
            with self.subTest("G24 " + name + " answer while the state names another session"):
                self.clean()
                self.write_state(feature_directory="specs/001-x", session="s9", **state)
                out = self.typed(text, pid="p3", transcript=self.gate_transcript(reply))
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)

    def test_grant_fast_to_full(self):
        """G25 D74: st-plan or st-inspect during Fast moves the lane to full and ends the Fast grants"""
        for skill in ("stratum:st-plan", "stratum:st-inspect"):
            with self.subTest("G25 " + skill):
                self.clean()
                self.write_state(lane="fast", phase="fast", feature_directory="specs/001-x")
                self.put_grant(lane="fast", feature=None)
                out = self.context(self.pre_skill(skill), "PreToolUse")
                self.assertEqual(self.read_state()["lane"], "full")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                                 ("ended", "ended", "lane"))
                self.assertIn("Stratum: auto gates off.", out)
        with self.subTest("G25 control st-close keeps the fast lane"):
            self.clean()
            self.write_state(lane="fast", phase="fast", feature_directory="specs/001-x")
            self.put_grant(lane="fast", feature=None)
            self.pre_skill("stratum:st-close")
            self.assertEqual(self.read_state()["lane"], "fast")
            self.assertEqual(self.grant()["gates"], "on")

    def test_grant_unreadable_state_ends(self):
        """G26 D75: done markers and a missing state end the grants without a readable state"""
        rows = (("build done", "Build done.", ("ended", "on", "build")),
                ("phase done", "Phase: done", ("ended", "ended", "done")),
                ("control no marker", "Working.", ("on", "on", None)))
        for name, text, want in rows:
            with self.subTest("G26 broken state, " + name):
                self.clean()
                with open(self.state, "w") as f:
                    f.write("{bad")
                self.put_grant()
                self.stop_event(self.transcript(prompt_line("go"), reply_line(text)))
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]), want)

    def test_grant_stamp_per_session(self):
        """G21 D69: a session reads and removes only its own stamp"""
        line = "/stratum:st #160 auto gates commit auto"
        sha = hashlib.sha256(line.encode("utf-8")).hexdigest()
        done = dict(lane="full", phase="done", feature_directory="specs/001-x")
        for name, sid in (("s9 stamp", "s9"), ("old stamp name", None)):
            with self.subTest("G21 " + name + " with the right hash"):
                self.clean()
                self.write_state(**done)
                self.put(self.stamp_path(sid), session="s1", sha256=sha, time=time.time())
                out = self.submit(line)
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)
                self.assertTrue(os.path.exists(self.stamp_path(sid)))
        with self.subTest("G21 own stamp removed after the prompt"):
            self.clean()
            self.write_state(**done)
            self.stamp("hello")
            self.stamp("hello", sid="s9", age=31)
            self.submit("hello")
            self.assertFalse(os.path.exists(self.stamp_file))
            self.assertTrue(os.path.exists(self.stamp_path("s9")))
        for sid in ("../x", "a" * 129):
            with self.subTest("G21 bad session id " + sid[:4]):
                self.clean()
                self.write_state(**done)
                for path in (self.stamp_path(sid), self.stamp_path(None)):
                    self.put(path, session=sid, sha256=sha, time=time.time())
                files = sorted(os.listdir(os.path.join(self.proj, ".stratum")))
                out = self.prompt(line, sid=sid)
                self.assertIsNone(self.grant())
                self.assertNotIn("grant written", out)
                self.assertTrue(os.path.exists(self.stamp_path(sid)) and os.path.exists(self.stamp_path(None)))
                self.assertEqual(sorted(os.listdir(os.path.join(self.proj, ".stratum"))), files)
        with self.subTest("G21 missing typed folder"):
            self.clean()
            self.write_state(**done)
            self.submit("hello")
            self.send("SessionEnd")
            self.assertFalse(os.path.exists(os.path.dirname(self.stamp_file)))
        with self.subTest("G21 session end removes its own stamp only"):
            self.clean()
            self.stamp("hello")
            self.stamp("hello", sid="s9")
            self.send("SessionEnd")
            self.assertFalse(os.path.exists(self.stamp_file))
            self.assertTrue(os.path.exists(self.stamp_path("s9")))

    def test_grant_bad_state(self):
        """G22 D70, D75: an unreadable or missing state file ends the prompting session's grants"""
        def broken(text="{bad"):
            self.clean()
            with open(self.state, "w") as f:
                f.write(text)
            self.put_grant()
        for name, text in (("broken", "{bad"), ("not an object", "[]"), ("missing state", None)):
            with self.subTest("G22 " + name):
                broken(text or "")
                if text is None:
                    os.remove(self.state)
                self.stamp("hello")
                self.prompt("hello")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                                 ("ended", "ended", "state"))
                self.assertFalse(os.path.exists(self.stamp_file))
        for name, run in (("s9 prompt", lambda: (broken(), self.prompt("hello", sid="s9"))),
                          ("s9 prompt, missing state",
                           lambda: (broken(), os.remove(self.state), self.prompt("hello", sid="s9")))):
            with self.subTest("G22 control " + name):
                run()
                self.assertEqual(self.grant()["time"], "2026-12-16T00:00:00Z")
                self.assertEqual((self.grant()["commit"], self.grant()["gates"], self.grant()["ended_by"]),
                                 ("on", "on", None))

    def test_risk_from_reply(self):
        line = reply_line("[Orchestrator]\n\nLane: full, risk high (data model: x). Say so.")
        for name, fire in (
            ("PreToolUse Skill", lambda t: self.pre_skill("stratum:st-status", t)),
            ("PreToolUse Agent", lambda t: self.pre_agent(t)),
            ("PostToolUse Agent", lambda t: self.post_tool("Agent", t)),
            ("Stop", lambda t: self.stop_event(t)),
        ):
            with self.subTest(name):
                self.reset()
                self.assertEqual(fire(self.transcript(prompt_line("go"), line)), "")
                self.assertEqual(self.read_state().get("risk"), "high")
                self.assertEqual(os.listdir(os.path.dirname(self.state)), ["state.json"])
        with self.subTest("two Lane lines, last wins"):
            self.reset()
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (a)"),
                                            reply_line("Lane: full, risk low (b)")))
            self.assertEqual(self.read_state().get("risk"), "low")
        with self.subTest("lane word and level in any case"):
            self.reset()
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: Fast, risk Low (quick)")))
            self.assertEqual(self.read_state().get("risk"), "low")
        for level in ("high", "normal", "low", "none"):
            with self.subTest(level):
                self.reset("high" if level == "normal" else "normal")
                self.stop_event(self.transcript(prompt_line("go"), reply_line(f"Lane: full, risk {level} (x)")))
                self.assertEqual(self.read_state().get("risk"), level)

    def test_risk_from_tool_input(self):
        line = "Lane: full, risk high"
        brief = line + "\nFix the label.\nChange a file only with the Write or Edit tool."
        pre = lambda tool, fields, *lines: self.send("PreToolUse", tool_name=tool, tool_input=fields,
                                                     transcript_path=self.transcript(prompt_line("go"), *lines))
        for name, tool, fields in (
            ("skill args", "Skill", {"skill": "stratum:st-plan", "args": line}),
            ("st-build prompt", "Agent", {"subagent_type": "stratum:st-build", "prompt": brief}),
            ("st-quick prompt", "Agent", {"subagent_type": "stratum:st-quick", "prompt": brief}),
            ("blank lines before the line", "Agent", {"subagent_type": "stratum:st-build", "prompt": "\n\n  " + brief}),
            ("bold line", "Agent", {"subagent_type": "stratum:st-build", "prompt": f"**{line}**\nFix the label."}),
            ("spaces after the line", "Agent", {"subagent_type": "stratum:st-build", "prompt": line + "  \nFix the label."}),
        ):
            with self.subTest("line only in the tool input, PreToolUse: " + name):
                self.reset()
                pre(tool, fields)
                self.assertEqual(self.read_state()["risk"], "high")
            with self.subTest("line only in the tool input, Stop: " + name):
                self.reset()
                self.stop_event(self.transcript(prompt_line("go"), tool_line(tool, **fields), reply_line("ok")), last="ok")
                self.assertEqual(self.read_state()["risk"], "high")
            with self.subTest("older text line, newer input line, PreToolUse: " + name):
                self.reset()
                pre(tool, fields, reply_line("Lane: full, risk low (x)"))
                self.assertEqual(self.read_state()["risk"], "high")
            for last in ("ok", "Lane: full, risk low (x)"):
                with self.subTest("older text line, newer input line, Stop: " + name, last=last):
                    self.reset()
                    self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk low (x)"),
                                                    tool_line(tool, **fields), *([reply_line("ok")] * (last == "ok"))),
                                    last=last)
                    self.assertEqual(self.read_state()["risk"], "high")
        for name, tool, fields in (
            ("another agent type", "Agent", {"subagent_type": "stratum:st-review", "prompt": brief}),
            ("no agent type", "Agent", {"prompt": brief}),
            ("a skill that starts no lane", "Skill", {"skill": "stratum:st-review", "args": line}),
            ("inside a sentence", "Agent", {"subagent_type": "stratum:st-build", "prompt": "I said " + line}),
            ("quoted below the first line", "Agent", {"subagent_type": "stratum:st-build",
                                                      "prompt": "T004: the reply must be:\n- `Lane: quick, risk none`"}),
            ("prompt is not text", "Agent", {"subagent_type": "stratum:st-build", "prompt": [line]}),
            ("more words after the line", "Agent", {"subagent_type": "stratum:st-build",
                                                    "prompt": "Lane: quick, risk none is the example that needs updating."}),
        ):
            with self.subTest("ignored: " + name):
                before = self.reset()
                pre(tool, fields)
                self.stop_event(self.transcript(prompt_line("go"), tool_line(tool, **fields), reply_line("ok")), last="ok")
                self.assertEqual(self.raw(), before)
        with self.subTest("a line below the first line of the args does not count"):
            self.reset()
            pre("Skill", {"skill": "stratum:st-build", "args": "T004\n" + line})
            self.assertEqual(self.read_state()["risk"], "normal")
        with self.subTest("a quoted line below the real first line does not count"):
            before = self.reset("high")
            fields = {"subagent_type": "stratum:st-build", "prompt": brief + "\nThe reply must be:\nLane: quick, risk none"}
            pre("Agent", fields)
            self.stop_event(self.transcript(prompt_line("go"), tool_line("Agent", **fields), reply_line("ok")), last="ok")
            self.assertEqual(self.raw(), before)
        with self.subTest("only the Lane line of the prompt counts"):
            before = self.reset("high")
            fields = {"subagent_type": "stratum:st-build", "prompt": brief + "\nPhase: done\nBuild done."}
            pre("Agent", fields)
            self.stop_event(self.transcript(prompt_line("go"), tool_line("Agent", **fields), reply_line("ok")), last="ok")
            self.assertEqual(self.raw(), before)
        with self.subTest("the Lane line of a lane skill sits before its start"):
            self.write_state(phase="build", lane="full")
            self.pre_agent(self.transcript(prompt_line("go"), skill_line("stratum:st-full", "Lane: quick, risk none")))
            state = self.read_state()
            self.assertEqual((state["phase"], state["lane"]), ("build", "full"))
        with self.subTest("PostToolUse does not append the input after a newer reply line"):
            self.reset()
            fields = {"subagent_type": "stratum:st-build", "prompt": "Lane: full, risk low"}
            self.send("PostToolUse", tool_name="Agent", tool_input=fields, transcript_path=self.transcript(
                prompt_line("go"), tool_line("Agent", **fields),
                reply_line("Lane: full, risk high (x)")))
            self.assertEqual(self.read_state()["risk"], "high")
        with self.subTest("a quick line in the st-build prompt routes quick"):
            self.write_state(phase="done", lane="full")
            pre("Agent", {"subagent_type": "stratum:st-build", "prompt": "Lane: quick, risk none\nFix x"})
            state = self.read_state()
            self.assertEqual((state["phase"], state["lane"], state["risk"]), (None, "quick", "none"))
        with self.subTest("a design line in the st-design args starts the design lane"):
            self.reset()
            pre("Skill", {"skill": "stratum:st-design", "args": "Lane: design, risk none\na page"})
            state = self.read_state()
            self.assertEqual((state["phase"], state["lane"], state["risk"]), ("design", "design", "none"))

    def test_define_redo_with_lane_line(self):
        self.spec_folder("001-x")
        for args, want in (("Lane: full, risk high", None), ("Lane: full, risk high\nadd a search box", ["001-x"]),
                           ("  Lane: full, risk high", None),
                           ("Lane: full, risk high\nLane: quick, risk none", ["001-x"])):
            with self.subTest(args):
                self.write_state(phase="done", lane="full", feature_directory="specs/001-x")
                self.skill("stratum:st-define", args=args)
                state = self.read_state()
                self.assertEqual((state["phase"], state["risk"], state.get("define_before")), ("define", "high", want))

    def test_risk_reads_past_one_block(self):
        big = result_line("x" * (70 * 1024))
        with self.subTest("reply line before more than 64 KiB of tool results"):
            self.reset()
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)"), big))
            self.assertEqual(self.read_state().get("risk"), "high")
        with self.subTest("prompt before more than 64 KiB of tool results stops the read"):
            before = self.reset("high")
            self.stop_event(self.transcript(prompt_line("first"), reply_line("Lane: full, risk low (x)"),
                                            prompt_line("second"), big))
            self.assertEqual(self.raw(), before)

    def test_risk_ignores_out_of_turn(self):
        with self.subTest("control: line in this turn sets risk"):
            self.reset()
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)")))
            self.assertEqual(self.read_state().get("risk"), "high")
        with self.subTest("line in an earlier turn, risk high prompt, reply ok"):
            before = self.reset("high")
            self.stop_event(self.transcript(prompt_line("first"), reply_line("Lane: full, risk low (x)"),
                                            prompt_line("risk high"), reply_line("ok")))
            self.assertEqual(self.raw(), before)
        rows = {
            "tool result": [prompt_line("go"), result_line("Lane: full, risk high (x)"), reply_line("ok")],
            "meta line": [prompt_line("go"), meta_line("Lane: full, risk high (x)"), reply_line("ok")],
            "sidechain reply": [prompt_line("go"), sidechain_line("Lane: full, risk high (x)"), reply_line("ok")],
            "api-request-blob": [prompt_line("go"), blob_line("Lane: full, risk high (x)"), reply_line("ok")],
            "inside a sentence": [prompt_line("go"), reply_line("I said Lane: full, risk high (x)")],
            "risk extreme": [prompt_line("go"), reply_line("Lane: full, risk extreme (x)")],
        }
        for name, lines in rows.items():
            with self.subTest(name):
                before = self.reset()
                self.stop_event(self.transcript(*lines))
                self.assertEqual(self.raw(), before)
        t = self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)"))
        for name, fire in (
            ("PreToolUse Agent", lambda: self.pre_agent(t, agent_id="a1")),
            ("PostToolUse Agent", lambda: self.post_tool("Agent", t, agent_id="a1")),
            ("Stop", lambda: self.stop_event(t, agent_id="a1")),
        ):
            with self.subTest(name + " with agent_id"):
                before = self.reset()
                fire()
                self.assertEqual(self.raw(), before)
        with self.subTest("no transcript_path"):
            before = self.reset()
            self.stop_event()
            self.assertEqual(self.raw(), before)
        with self.subTest("missing file"):
            before = self.reset()
            self.stop_event(os.path.join(self.proj, "missing.jsonl"))
            self.assertEqual(self.raw(), before)
        with self.subTest("bad JSON line that carries the marker"):
            before = self.reset()
            path = os.path.join(self.proj, "bad.jsonl")
            with open(path, "w") as f:
                f.write(json.dumps(reply_line("Lane: full, risk high (x)"))[:-1] + "\n")
            self.stop_event(path)
            self.assertEqual(self.raw(), before)

    def test_risk_at_stop_from_last_message(self):
        t = self.transcript(prompt_line("go"), reply_line("ok"))
        with self.subTest("last message has the line"):
            self.reset()
            self.stop_event(t, last="Lane: full, risk high (x)")
            self.assertEqual(self.read_state().get("risk"), "high")
        with self.subTest("last message without the line"):
            before = self.reset()
            self.stop_event(t, last="ok")
            self.assertEqual(self.raw(), before)

    def test_risk_stays_in_own_checkout(self):
        main, linked = self.make_worktree()
        main_state, linked_state = state_path(main), state_path(linked)
        with self.subTest("worktree file gets risk, main file unchanged"):
            main_before = self.read_text(main_state)
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)")), cwd=linked)
            self.assertEqual(json.loads(self.read_text(linked_state)).get("risk"), "high")
            self.assertEqual(self.read_text(main_state), main_before)
        with self.subTest("worktree file not JSON: no file changes"):
            with open(linked_state, "w") as f:
                f.write("{bad")
            main_before = self.read_text(main_state)
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk low (x)")), cwd=linked)
            self.assertEqual(self.read_text(linked_state), "{bad")
            self.assertEqual(self.read_text(main_state), main_before)

    def test_risk_reads_past_meta_line(self):
        t = self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)"), meta_line("skill text"),
                            reply_line("ok"))
        for name, fire in (("PreToolUse Agent", lambda: self.pre_agent(t)), ("Stop", lambda: self.stop_event(t))):
            with self.subTest(name):
                self.reset()
                fire()
                self.assertEqual(self.read_state().get("risk"), "high")

    def test_fast_lane_risk_before_step2(self):
        self.reset()
        t = self.transcript(prompt_line("/stratum:st-fast do it"))
        self.pre_skill("stratum:st-fast", t)
        self.assertEqual(self.read_state().get("risk"), "normal")
        with open(t, "a") as f:
            for line in (reply_line("Lane: fast, risk high (x)"), result_line("r")):
                f.write(json.dumps(line) + "\n")
        self.pre_agent(t)
        self.assertEqual(self.read_state().get("risk"), "high")
        self.post_tool("Bash", t)
        self.assertEqual(self.read_state().get("risk"), "high")

    def test_no_risk_when_worktree_has_no_state(self):
        main, linked = self.make_worktree()
        main_before = self.read_text(state_path(main))
        os.remove(state_path(linked))
        self.stop_event(self.transcript(prompt_line("go"), reply_line("Lane: full, risk high (x)")), cwd=linked)
        self.assertEqual(self.read_text(state_path(main)), main_before)
        self.assertEqual(os.listdir(os.path.join(linked, ".stratum")), [])

    def test_plain_repo_without_state_reads_nothing(self):
        plain = os.path.join(self.proj, "plain")
        os.makedirs(os.path.join(plain, ".git"))
        fifo = os.path.join(self.proj, "fifo")
        os.mkfifo(fifo)
        self.assertEqual(self.stop_event(fifo, cwd=plain, last="Lane: full, risk high (x)"), "")
        self.assertEqual(os.listdir(plain), [".git"])
        self.assertEqual(os.listdir(os.path.join(self.proj, ".stratum")), [])

    def test_turn_stops_at_other_prompt_id(self):
        old_turn = [prompt_line("go", "p0"), reply_line("Lane: full, risk low (x)"), result_line("r", "p0")]
        for name, event, tool in (("Stop", "Stop", None), ("PreToolUse Agent", "PreToolUse", "Agent")):
            with self.subTest(name + ": new prompt line not written yet"):
                before = self.reset()
                self.send(event, tool_name=tool, transcript_path=self.transcript(*old_turn))
                self.assertEqual(self.raw(), before)
            with self.subTest(name + ": reply after a tool result of this prompt"):
                self.reset()
                self.send(event, tool_name=tool, transcript_path=self.transcript(
                    *old_turn, result_line("r", "p1"), reply_line("Lane: full, risk high (x)")))
                self.assertEqual(self.read_state().get("risk"), "high")
            with self.subTest(name + ": old turn ends with a reply, new prompt line not written yet"):
                self.write_state(feature_directory="specs/001-x", phase="build", lane="full", risk="high",
                                 skill="st-build", skill_session="s1")
                before = self.raw()
                self.send(event, tool_name=tool, transcript_path=self.transcript(
                    prompt_line("old task", "p0"), reply_line("Lane: fast, risk low (x)\nPhase: done\nBuild done.")))
                self.assertEqual(self.raw(), before)

    def test_lane_marker_forms(self):
        for line in ("[Orchestrator] Lane: full, risk high (data model: x)",
                     "- Lane: full, risk high (data model: x)",
                     "[Orchestrator] - Lane: full, risk high (x)",
                     "**Lane: full, risk high (x)**",
                     "`Lane: full, risk high (x)`"):
            with self.subTest(line):
                self.reset()
                self.stop_event(self.transcript(prompt_line("go"), reply_line(line)))
                self.assertEqual(self.read_state().get("risk"), "high")
        for line in ("I said Lane: full, risk low (x)",
                     "[Orchestrator] Lane: full, risk extreme",
                     "-- Lane: full, risk low (x)"):
            with self.subTest(line):
                before = self.reset()
                self.stop_event(self.transcript(prompt_line("go"), reply_line(line)))
                self.assertEqual(self.raw(), before)

    def test_risk_stops_at_other_prompt_past_block(self):
        before = self.reset("high")
        self.stop_event(self.transcript(
            prompt_line("first", "p0"), reply_line("Lane: full, risk low (x)"), reply_line("y" * (70 * 1024)),
            result_line("r", "p0"), result_line("z" * (70 * 1024)),
        ))
        self.assertEqual(self.raw(), before)

    def test_risk_prompt(self):
        for text, level in (("risk low", "low"), (" Risk Normal ", "normal")):
            with self.subTest(text):
                self.reset("high")
                self.prompt(text)
                self.assertEqual(self.read_state().get("risk"), level)
        for text in ("risk low please", "set risk low", "risk extreme", "/stratum:st risk low"):
            with self.subTest(text):
                before = self.reset("high")
                self.prompt(text)
                self.assertEqual(self.raw(), before)
        with self.subTest("linked worktree writes its own file only"):
            main, linked = self.make_worktree()
            main_before = self.read_text(state_path(main))
            self.prompt("risk low", cwd=linked)
            self.assertEqual(json.loads(self.read_text(state_path(linked))).get("risk"), "low")
            self.assertEqual(self.read_text(state_path(main)), main_before)
        with self.subTest("label unchanged"):
            self.reset("high")
            self.assertEqual(self.context(self.prompt("risk low"), "UserPromptSubmit"),
                             "Start your reply with [Full lane | Build].")
            self.assertEqual(self.read_state().get("risk"), "low")

    def spec_folders_reset(self, folders, **state):
        shutil.rmtree(os.path.join(self.proj, "specs"), ignore_errors=True)
        for name in folders:
            self.spec_folder(name)
        self.write_state(**state)

    def test_define_before(self):
        with self.subTest("no specs folder"):
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.prompt("/stratum:st-define x")
            self.assertEqual(self.read_state()["define_before"], [])
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.skill("stratum:st-define", args="x")
            self.assertEqual(self.read_state()["define_before"], [])
        for name in ("015-y", "apps-own-lockfiles", "013-x"):
            self.spec_folder(name)
        self.spec_folder("2420-parasat-area-step", spec=False)
        open(os.path.join(self.proj, "specs", "README.md"), "w").close()
        listed = ["013-x", "015-y", "apps-own-lockfiles"]
        with self.subTest("prompt sets the list"):
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.prompt("/stratum:st-define x")
            self.assertEqual(self.read_state()["define_before"], listed)
        with self.subTest("skill sets the list"):
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.skill("stratum:st-define", args="x")
            self.assertEqual(self.read_state()["define_before"], listed)
        for args in ("", "  ", None):
            with self.subTest("redo removes the list", args=args):
                self.write_state(feature_directory="specs/013-x", phase="done", lane="full", define_before=listed)
                self.skill("stratum:st-define", args=args)
                self.assertNotIn("define_before", self.read_state())
        with self.subTest("redo prompt removes the list"):
            self.write_state(feature_directory="specs/013-x", phase="done", lane="full", define_before=listed)
            self.prompt("/stratum:st-define")
            self.assertNotIn("define_before", self.read_state())
        with self.subTest("other skills keep the list"):
            self.write_state(feature_directory="specs/001-x", phase="define", lane="full", define_before=listed)
            self.prompt("/stratum:st-plan")
            self.assertEqual(self.read_state()["define_before"], listed)
            self.write_state(feature_directory="specs/001-x", phase="define", lane="full", define_before=listed)
            self.skill("stratum:st-plan")
            self.assertEqual(self.read_state()["define_before"], listed)

    def test_feature_directory_on_define(self):
        old = ["013-x", "015-y"]
        with self.subTest("redo keeps the feature, no list"):
            self.spec_folders_reset(old, phase="define", feature_directory="specs/013-x")
            self.spec_folder("apps-own-lockfiles")
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
        for name in ("apps-own-lockfiles", "2420-parasat-area-step", "012126_max-qty-per-package"):
            for tool in ("Write", "Bash", "Agent"):
                with self.subTest("new define records " + name, tool=tool):
                    self.spec_folders_reset(old, phase="define", define_before=old, feature_directory="specs/013-x")
                    self.spec_folder(name)
                    self.assertEqual(self.post_tool(tool), "")
                    state = self.read_state()
                    self.assertEqual(state["feature_directory"], "specs/" + name)
                    self.assertNotIn("define_before", state)
        with self.subTest("a later new folder does not move the recorded feature"):
            self.spec_folders_reset(old, phase="define", define_before=old)
            self.spec_folder("apps-own-lockfiles")
            self.post_tool("Write")
            self.spec_folder("zzz")
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
            self.assertEqual(self.read_state()["feature_directory"], "specs/apps-own-lockfiles")
        with self.subTest("edit to an older spec changes nothing"):
            self.spec_folders_reset(old, phase="define", define_before=old, feature_directory="specs/013-x")
            before = self.raw()
            self.assertEqual(self.post_tool("Edit"), "")
            self.assertEqual(self.raw(), before)
        with self.subTest("two new folders, the name that sorts last wins"):
            self.spec_folders_reset(old + ["016-a", "016-z"], phase="define", define_before=old)
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.read_state().get("feature_directory"), "specs/016-z")
        with self.subTest("plan phase does not record"):
            self.spec_folders_reset(old + ["016-z"], phase="plan", define_before=old)
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
        with self.subTest("folder without spec.md"):
            self.spec_folders_reset(old, phase="define", define_before=old)
            self.spec_folder("017-w", spec=False)
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
        with self.subTest("new define reuses the folder of a stopped define"):
            self.spec_folders_reset(old, phase="define", lane="full", feature_directory="specs/013-x")
            self.spec_folder("016-a", spec=False)
            self.skill("stratum:st-define", args="a")
            self.spec_folder("016-a")
            self.assertEqual(self.post_tool("Write"), "")
            state = self.read_state()
            self.assertEqual(state["feature_directory"], "specs/016-a")
            self.assertNotIn("define_before", state)
        with self.subTest("program folder"):
            self.spec_folders_reset(old, phase="define", define_before=old)
            program = os.path.join(self.proj, "specs", "programs", "demo")
            os.makedirs(program)
            open(os.path.join(program, "decisions.md"), "w").close()
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
            self.spec_folders_reset(old, phase="define", define_before=old)
            os.makedirs(program)
            open(os.path.join(program, "decisions.md"), "w").close()
            self.spec_folder("017-w")
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.read_state()["feature_directory"], "specs/017-w")
        with self.subTest("bad names"):
            self.spec_folders_reset(old + ["new$(x)", "a b"], phase="define", define_before=old)
            before = self.raw()
            self.assertEqual(self.post_tool("Write"), "")
            self.assertEqual(self.raw(), before)
        with self.subTest("status skill and stop while define"):
            self.spec_folders_reset(old + ["016-z"], phase="define", define_before=old)
            before = self.raw()
            self.assertEqual(self.pre_skill("stratum:st-status"), "")
            self.assertEqual(self.stop_event(), "")
            self.assertEqual(self.raw(), before)

    def test_phase_done_marker(self):
        for phase in ("close", "fast", "build"):
            with self.subTest(phase):
                self.write_state(feature_directory="specs/001-x", phase=phase, lane="full")
                self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done")))
                self.assertEqual(self.read_state()["phase"], "done")
        with self.subTest("last message alone"):
            self.write_state(feature_directory="specs/001-x", phase="close", lane="full")
            self.stop_event(self.transcript(prompt_line("go"), reply_line("ok")), last="Phase: done")
            self.assertEqual(self.read_state()["phase"], "done")
        rows = {
            "more text on the line": [prompt_line("go"), reply_line("- Phase: done | Lane: full")],
            "text after done": [prompt_line("go"), reply_line("Phase: done and pushed")],
            "tool result": [prompt_line("go"), result_line("Phase: done"), reply_line("ok")],
            "meta line": [prompt_line("go"), meta_line("Phase: done"), reply_line("ok")],
            "earlier turn": [prompt_line("first", "p0"), reply_line("Phase: done"), prompt_line("second"),
                             reply_line("ok")],
        }
        for name, lines in rows.items():
            with self.subTest(name):
                self.write_state(feature_directory="specs/001-x", phase="close", lane="full")
                before = self.raw()
                self.stop_event(self.transcript(*lines))
                self.assertEqual(self.raw(), before)

    def test_done_marker_before_lane_start(self):
        before = [prompt_line("go"), reply_line("Phase: done"), skill_line("stratum:st-quick"), reply_line("working")]
        for name, run in (("agent", self.pre_agent), ("stop", self.stop_event)):
            with self.subTest("marker before st-quick, " + name):
                self.write_state(phase="quick", lane="quick")
                run(self.transcript(*before))
                self.assertEqual(self.read_state()["phase"], "quick")
        with self.subTest("last message already before st-quick"):
            self.write_state(phase="quick", lane="quick")
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done"),
                                            skill_line("stratum:st-quick")), last="Phase: done")
            self.assertEqual(self.read_state()["phase"], "quick")
        with self.subTest("last message after st-quick, transcript lags"):
            self.write_state(phase="quick", lane="quick")
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done"),
                                            skill_line("stratum:st-quick"), reply_line("working")), last="Phase: done")
            self.assertEqual(self.read_state()["phase"], "done")
        with self.subTest("last message ends an older sentence, transcript lags"):
            self.write_state(phase="quick", lane="quick")
            self.stop_event(self.transcript(prompt_line("go"), reply_line("After the commit I will report Phase: done")),
                            last="Phase: done")
            self.assertEqual(self.read_state()["phase"], "done")
        with self.subTest("marker after st-quick"):
            self.write_state(phase="quick", lane="quick")
            self.stop_event(self.transcript(prompt_line("go"), skill_line("stratum:st-quick"), reply_line("Phase: done")))
            self.assertEqual(self.read_state()["phase"], "done")
        with self.subTest("marker before st-handoff"):
            self.write_state(phase="quick", lane="quick")
            self.stop_event(self.transcript(prompt_line("go"), reply_line("Phase: done"),
                                            skill_line("stratum:st-handoff")))
            self.assertEqual(self.read_state()["phase"], "done")
        with self.subTest("risk line before st-quick"):
            self.write_state(phase="quick", lane="quick", risk="normal")
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: quick, risk none (x)"),
                                           skill_line("stratum:st-quick"), reply_line("working")))
            self.assertEqual(self.read_state()["risk"], "none")

    def test_build_done_clears_label(self):
        for name in ("st-build", "st-worker"):
            with self.subTest(name):
                self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill=name,
                                 skill_session="s1")
                self.stop_event(self.transcript(prompt_line("go"), reply_line("Build done.")))
                self.assertEqual(self.read_state()["skill"], "")
                self.assertEqual(self.prompt("what next?").strip(), "")
        rows = {
            "same line as the next step": [prompt_line("go"), reply_line("Build done. Next: /stratum:st-close")],
            "tool result": [prompt_line("go"), result_line("Build done."), reply_line("ok")],
            "earlier turn": [prompt_line("first", "p0"), reply_line("Build done."), prompt_line("second"),
                             reply_line("ok")],
        }
        for name, lines in rows.items():
            with self.subTest(name):
                self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill="st-build",
                                 skill_session="s1")
                before = self.raw()
                self.stop_event(self.transcript(*lines))
                self.assertEqual(self.raw(), before)

    def test_done_marker_forms(self):
        for line, key, value in (
            ("[Orchestrator] Phase: done", "phase", "done"),
            ("- Phase: done", "phase", "done"),
            ("[Orchestrator] - Phase: done", "phase", "done"),
            ("`Phase: done`", "phase", "done"),
            ("**Phase: done**", "phase", "done"),
            ("Phase: done.", "phase", "done"),
            ("[st-build] Build done.", "skill", ""),
            ("- Build done", "skill", ""),
            ("`Build done.`", "skill", ""),
            ("**Build done.**", "skill", ""),
        ):
            with self.subTest(line):
                self.write_state(feature_directory="specs/001-x", phase="close", lane="full", skill="st-build",
                                 skill_session="s1")
                out = self.stop_event(self.transcript(prompt_line("go"), reply_line(line)))
                self.assertEqual(out, "")
                self.assertEqual(self.read_state()[key], value)
        for line in ("- Phase: done | Lane: full", "[Orchestrator] Phase: done and pushed",
                     "- Build done. Next: /stratum:st-close", "Note: Phase: done", "-- Phase: done"):
            with self.subTest(line):
                self.write_state(feature_directory="specs/001-x", phase="close", lane="full", skill="st-build",
                                 skill_session="s1")
                before = self.raw()
                out = self.stop_event(self.transcript(prompt_line("go"), reply_line(line)))
                self.assertEqual(out, "")
                self.assertEqual(self.raw(), before)

    def test_design_standalone_label(self):
        with self.subTest("prompt"):
            self.write_state(feature_directory="specs/001-x", phase="plan", lane="full")
            self.assertEqual(self.context(self.prompt("/stratum:st-design a page"), "UserPromptSubmit"),
                             "Start your reply with [Design lane].")
            state = self.read_state()
            self.assertEqual(state["phase"], "design")
            self.assertEqual(state["lane"], "design")
            self.assertEqual(state["feature_directory"], "specs/001-x")
        with self.subTest("skill, then next prompt"):
            self.write_state(feature_directory="specs/001-x", phase="plan", lane="full")
            self.skill("stratum:st-design")
            self.assertEqual(self.context(self.prompt("next"), "UserPromptSubmit"),
                             "Start your reply with [Design lane].")
        with self.subTest("saved fast lane"):
            self.write_state(feature_directory="specs/001-x", phase="fast", lane="fast")
            self.assertEqual(self.context(self.prompt("/stratum:st-design a page"), "UserPromptSubmit"),
                             "Start your reply with [Design lane].")

    def test_design_prompt_after_build_done(self):
        self.write_state(feature_directory="specs/001-x", phase="build", lane="full", skill="")
        self.assertEqual(self.context(self.prompt("/stratum:st-design a page"), "UserPromptSubmit"),
                         "Start your reply with [Design lane].")
        state = self.read_state()
        self.assertEqual(state["phase"], "design")
        self.assertEqual(state["lane"], "design")

    def test_design_inside_build_keeps_parent(self):
        self.write_state(phase="build", lane="full")
        before = self.raw()
        self.skill("stratum:st-design")
        self.assertEqual(self.raw(), before)
        self.assertEqual(self.context(self.prompt("go on"), "UserPromptSubmit"),
                         "Start your reply with [Full lane | Build].")
        self.write_state(phase="done", lane="none", skill="st-build", skill_session="s1")
        before = self.raw()
        self.skill("stratum:st-design")
        self.assertEqual(self.raw(), before)
        self.assertEqual(self.context(self.prompt("go on"), "UserPromptSubmit"),
                         "Start your reply with [st-build].")

    def test_design_standalone_after_build(self):
        with self.subTest("router Lane: design line"):
            self.write_state(feature_directory="specs/001-x", phase="build", lane="full")
            self.pre_skill("stratum:st-design", self.transcript(
                prompt_line("go"), reply_line("Lane: design, risk none (screens: a new page)")))
            state = self.read_state()
            self.assertEqual(state["phase"], "design")
            self.assertEqual(state["lane"], "design")
            self.assertEqual(self.context(self.prompt("next"), "UserPromptSubmit"),
                             "Start your reply with [Design lane].")
        with self.subTest("typed prompt with held st-build"):
            self.write_state(feature_directory="specs/001-x", phase="done", lane="none", skill="st-build",
                             skill_session="s1")
            self.assertEqual(self.context(self.prompt("/stratum:st-design a page"), "UserPromptSubmit"),
                             "Start your reply with [Design lane].")
            state = self.read_state()
            self.assertEqual(state["phase"], "design")
            self.assertEqual(state["lane"], "design")

    def test_quick_route_ends_design(self):
        quick = [prompt_line("go"), reply_line("Lane: quick, risk none (x)")]
        with self.subTest("design"):
            self.write_state(phase="design", lane="design")
            self.pre_agent(self.transcript(*quick))
            state = self.read_state()
            self.assertIsNone(state["phase"])
            self.assertEqual(state["lane"], "quick")
            self.assertEqual(state["risk"], "none")
            self.assertEqual(self.prompt("next").strip(), "")
        with self.subTest("Lane: design line"):
            self.write_state(phase="design", lane="design")
            self.pre_agent(self.transcript(prompt_line("go"), reply_line("Lane: design, risk none (x)")))
            self.assertEqual(self.read_state()["phase"], "design")
        with self.subTest("plan"):
            self.write_state(feature_directory="specs/001-x", phase="plan", lane="full")
            self.pre_agent(self.transcript(*quick))
            self.assertIsNone(self.read_state()["phase"])
            self.assertEqual(self.read_state()["lane"], "quick")

    def test_design_ends_at_next_lane(self):
        with self.subTest("fast"):
            self.write_state(phase="design", lane="design")
            self.assertEqual(self.context(self.prompt("/stratum:st-fast x"), "UserPromptSubmit"),
                             "Start your reply with [Fast lane].")
        with self.subTest("full"):
            self.write_state(phase="design", lane="design")
            self.assertEqual(self.prompt("/stratum:st-full x").strip(), "")
            self.assertIsNone(self.read_state()["phase"])
            self.assertEqual(self.read_state()["lane"], "full")
        with self.subTest("plan"):
            self.write_state(feature_directory="specs/001-x", phase="design", lane="design")
            self.skill("stratum:st-plan")
            self.assertEqual(self.read_state()["lane"], "full")
            self.assertEqual(self.context(self.prompt("next"), "UserPromptSubmit"),
                             "Start your reply with [Full lane | Plan].")
        with self.subTest("st-build with a feature"):
            self.write_state(feature_directory="specs/001-x", phase="design", lane="design")
            out = self.context(self.prompt("/stratum:st-build x"), "UserPromptSubmit")
            self.assertTrue(out.startswith("Start your reply with [Full lane | Build]."), out)
            self.assertIn("phase build started out of order (was design", out)
            state = self.read_state()
            self.assertEqual(state["phase"], "build")
            self.assertEqual(state["lane"], "full")
        for name, feature in (("st-build", None), ("st-worker", "specs/001-x")):
            with self.subTest(name):
                self.write_state(feature_directory=feature, phase="design", lane="design")
                self.assertEqual(self.context(self.prompt("/stratum:" + name + " x"), "UserPromptSubmit"),
                                 f"Start your reply with [{name}].")
                state = self.read_state()
                self.assertIsNone(state["phase"])
                self.assertEqual(state["lane"], "none")
                self.assertEqual(state["skill"], name)
                self.assertEqual(state["skill_session"], "s1")


if __name__ == "__main__":
    unittest.main()
