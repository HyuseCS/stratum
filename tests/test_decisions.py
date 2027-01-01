import json
import os
import re
import resource
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timedelta, timezone

PLUGIN = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(PLUGIN, "scripts", "st-decisions.py")

FIELDS = {"id", "time", "repo", "question", "options", "recommended", "answer", "agreed", "by", "asked", "reason"}
OWN = "records-%s.jsonl" % os.uname().nodename
OTHER = "records-other-machine.jsonl"
OUT = re.compile(r"([0-9a-f]{12}) (ask|do not ask: .+)")
UNSURE = "it is not sure that the user answered"
SETTING_FAULT = ('fault: the setting file %s cannot be read. No "why" question comes until it is repaired: '
                 '/stratum:st-model why default')
RECORD_FAULT = 'fault: a record file in %s cannot be read. No "why" question comes until it is repaired'
STOPPED = "stopped: %s. A higher number starts the asking again."


def limit(count, name, number):
    return "%d %s, the limit is %d" % (count, name, number)


def at(days_ago=1, second=0):
    noon = datetime.now(timezone.utc).replace(hour=12, minute=0, second=0, microsecond=0)
    return (noon - timedelta(days=days_ago) + timedelta(seconds=second)).isoformat()


class Decisions(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.serial = 0
        self.fresh()

    def fresh(self):
        self.serial += 1
        box = os.path.join(self.tmp, "box%d" % self.serial)
        self.home = os.path.join(box, "home")
        self.config = os.path.join(box, "config")
        self.data = os.path.join(self.home, ".claude", "stratum")
        self.cwd = os.path.join(box, "plain-folder")
        for path in (self.home, self.config, self.cwd):
            os.makedirs(path)
        self.env = {
            "PATH": os.environ.get("PATH", os.defpath),
            "HOME": self.home,
            "CLAUDE_CONFIG_DIR": self.config,
            "ST_DECISIONS_DIR": os.path.join(box, "elsewhere"),
            "TZ": "UTC0",
            "LC_ALL": "C.UTF-8",
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CEILING_DIRECTORIES": self.tmp,
            "PYTHONDONTWRITEBYTECODE": "1",
        }
        self.assertTrue(os.path.realpath(self.env["HOME"]).startswith(self.tmp + os.sep), self.env["HOME"])

    def run_script(self, *args, code=0, **kw):
        kw.setdefault("cwd", self.cwd)
        done = subprocess.run([sys.executable, SCRIPT, *args], env=self.env, capture_output=True,
                              encoding="utf-8", timeout=60, **kw)
        self.assertEqual(done.returncode, code, "%r\n%s%s" % (args, done.stdout, done.stderr))
        return done

    def args(self, agreed="no", by="user", why=True, reason=None, **texts):
        fields = {"question": "Which cache?", "options": "A: disk; B: memory", "recommended": "A: disk",
                  "answer": "B: memory"}
        fields.update(texts)
        words = ["add"]
        for name, value in fields.items():
            words += ["--" + name, value]
        words += ["--agreed", agreed, "--by", by]
        if reason is not None:
            words += ["--reason", reason]
        if why:
            words.append("--why")
        return words

    def add(self, faults=(), **kw):
        lines = self.run_script(*self.args(**kw)).stdout.splitlines()
        self.assertTrue(lines, "no output")
        match = OUT.fullmatch(lines[0])
        self.assertTrue(match, lines[0])
        self.assertEqual(lines[1:], list(faults))
        return match.group(1), match.group(2)

    def rec(self, **kw):
        self.serial += 1
        record = {"id": "%012x" % self.serial, "time": at(), "repo": "sample-repo", "question": "Which queue?",
                  "options": "A: one; B: two", "recommended": "A: one", "answer": "B: two", "agreed": False,
                  "by": "user", "asked": False, "reason": ""}
        record.update(kw)
        return record

    def skips(self, count, **kw):
        return [self.rec(asked=True, time=at(second=self.serial), **kw) for _ in range(count)]

    def plant(self, records, name=OTHER):
        os.makedirs(self.data, exist_ok=True)
        with open(os.path.join(self.data, name), "ab") as handle:
            for record in records:
                line = record if isinstance(record, bytes) else json.dumps(record).encode()
                handle.write(b"\n" + line)

    def read(self, name):
        with open(os.path.join(self.data, name), "rb") as handle:
            return handle.read()

    def lines(self, name=OWN):
        return [json.loads(line) for line in self.read(name).split(b"\n") if line.strip()]

    def record(self, rid):
        found = [line for line in self.lines() if line["id"] == rid and "question" in line]
        self.assertEqual(len(found), 1, rid)
        return found[0]

    def snapshot(self):
        return {name: self.read(name) for name in sorted(os.listdir(self.data))}

    def shown(self, asking="on", days=(0, 30), reasons=(0, 60), skips=(0, 10), stopped=()):
        lines = ["asking: " + asking, "working days: %d of %d" % days, "reasons: %d of %d" % reasons,
                 "skips in a row: %d of %d" % skips]
        lines += [STOPPED % text for text in stopped]
        return "".join(line + "\n" for line in lines + ["folder: " + self.data])

    def show(self, *words):
        return self.run_script("setting", *words).stdout

    def test_DS1_add_writes_each_field(self):
        self.env["TZ"] = "<+14>-14"
        zone = timezone(timedelta(hours=14))
        before = datetime.now(zone).date().isoformat()
        rid, _ = self.add()
        after = datetime.now(zone).date().isoformat()
        written = self.lines()
        self.assertEqual(len(written), 1)
        record = written[0]
        self.assertEqual(set(record), FIELDS)
        stamp = record.pop("time")
        self.assertEqual(datetime.fromisoformat(stamp).utcoffset(), timedelta(hours=14))
        self.assertIn(stamp[:10], (before, after))
        self.assertEqual(record, {"id": rid, "repo": "plain-folder", "question": "Which cache?",
                                  "options": "A: disk; B: memory", "recommended": "A: disk", "answer": "B: memory",
                                  "agreed": False, "by": "user", "asked": True, "reason": ""})

        main = os.path.join(self.tmp, "shop-main")
        tree = os.path.join(self.tmp, "shop-tree")
        os.mkdir(main)
        for words in (["init", "-q"],
                      ["-c", "user.name=t", "-c", "user.email=t@example.com", "commit", "-q", "--allow-empty",
                       "-m", "start"],
                      ["worktree", "add", "-q", "--detach", tree]):
            subprocess.run(["git", *words], cwd=main, env=self.env, check=True, capture_output=True)
        out = self.run_script(*self.args(agreed="yes"), cwd=tree).stdout
        self.assertEqual(self.record(out.split()[0])["repo"], "shop-main")
        self.assertIs(self.record(out.split()[0])["agreed"], True)

    def test_DS2_override_asks(self):
        rid, verdict = self.add()
        self.assertEqual(verdict, "ask")
        self.assertIs(self.record(rid)["asked"], True)

    def test_DS3_each_cause_stops_the_question(self):
        off = lambda: self.run_script("setting", "off")
        broken = lambda: self.plant_setting("{")
        stopped = lambda: self.plant(self.skips(10))

        def all_three():
            for name in ("days", "reasons", "skips"):
                self.run_script("setting", name, "1")
            self.plant([self.rec(reason="too slow")] + self.skips(1))

        rows = [
            ("agreed", None, {"agreed": "yes"}, "the user agreed"),
            ("agreed before relay", None, {"agreed": "yes", "by": "relay"}, "the user agreed"),
            ("relay", None, {"by": "relay"}, UNSURE),
            ("unsure", None, {"by": "unsure"}, UNSURE),
            ("relay before reason", None, {"by": "relay", "reason": "too slow"}, UNSURE),
            ("reason", None, {"reason": "too slow"}, "the reason is there"),
            ("reason before no why", None, {"reason": "too slow", "why": False}, "the reason is there"),
            ("no why", None, {"why": False}, "this reply has no place for the line"),
            ("no why before off", off, {"why": False}, "this reply has no place for the line"),
            ("setting", broken, {}, "the setting file cannot be read"),
            ("off", off, {}, "the asking is off"),
            ("limit", stopped, {}, limit(10, "skips in a row", 10)),
            ("three limits", all_three, {},
             "; ".join([limit(1, "working days", 1), limit(1, "reasons", 1), limit(1, "skips in a row", 1)])),
        ]
        for label, prepare, kw, cause in rows:
            with self.subTest(label):
                self.fresh()
                if prepare:
                    prepare()
                faults = [SETTING_FAULT % os.path.join(self.data, "why.json")] if label == "setting" else []
                rid, verdict = self.add(faults=faults, **kw)
                self.assertEqual(verdict, "do not ask: " + cause)
                record = self.record(rid)
                self.assertIs(record["asked"], False)
                self.assertEqual(record["by"], kw.get("by", "user"))
                self.assertEqual(record["reason"], kw.get("reason", ""))

    def test_DS4_each_limit_at_its_edge(self):
        days = lambda n: [self.rec(time=at(i)) for i in range(1, n + 1)]
        reasons = lambda n: [self.rec(reason="too slow") for _ in range(n)]
        rows = [
            (days, 29, "ask"), (days, 30, "do not ask: " + limit(30, "working days", 30)),
            (reasons, 59, "ask"), (reasons, 60, "do not ask: " + limit(60, "reasons", 60)),
            (self.skips, 9, "ask"), (self.skips, 10, "do not ask: " + limit(10, "skips in a row", 10)),
        ]
        for make, count, expected in rows:
            with self.subTest(expected, count=count):
                self.fresh()
                self.plant(make(count))
                rid, verdict = self.add()
                self.assertEqual(verdict, expected)
                self.assertIs(self.record(rid)["asked"], expected == "ask")

    def test_DS5_what_counts_for_nothing(self):
        rows = [
            ("days", at(0), {}, "ask"),
            ("days", at(-2), {}, "ask"),
            ("days", at(), {"by": "relay"}, "ask"),
            ("days", at(), {"by": "unsure"}, "ask"),
            ("days", at(), {}, "do not ask: " + limit(1, "working days", 1)),
            ("reasons", at(), {"by": "relay", "reason": "too slow"}, "ask"),
            ("reasons", at(), {"by": "unsure", "reason": "too slow"}, "ask"),
            ("skips", at(), {"by": "relay", "asked": True}, "ask"),
            ("skips", at(), {"by": "unsure", "asked": True}, "ask"),
        ]
        for name, stamp, kw, expected in rows:
            with self.subTest(name=name, stamp=stamp, **kw):
                self.fresh()
                self.run_script("setting", name, "1")
                self.plant([self.rec(time=stamp, **kw)])
                self.assertEqual(self.add()[1], expected)
        with self.subTest("days count with the asking off"):
            self.fresh()
            self.run_script("setting", "off")
            self.plant([self.rec(time=at(i)) for i in (1, 2, 3)])
            self.assertEqual(self.show(), self.shown("off", days=(3, 30)))
        for name, hours in (("<+14>-14", 14), ("<-12>12", -12)):
            with self.subTest("the local day", zone=name):
                self.fresh()
                self.env["TZ"] = name
                now = datetime.now(timezone(timedelta(hours=hours)))
                self.plant([self.rec(time=(now - timedelta(days=i)).isoformat()) for i in (0, 1)])
                self.assertEqual(self.show(), self.shown(days=(1, 30)))

    def test_DS6_skips_in_real_order(self):
        with self.subTest("two offsets"):
            self.run_script("setting", "skips", "3")
            day = at()[:10]
            stamp = lambda clock: "%sT%s" % (day, clock)
            early_reason = self.rec(time=stamp("10:45:00+00:45"), asked=True, reason="too slow")
            first, second, third = [self.rec(time=stamp(clock + "+00:00"), asked=True)
                                    for clock in ("10:30:00", "11:00:00", "11:30:00")]
            self.plant([third, early_reason], "records-aaa.jsonl")
            self.plant([first, second], "records-zzz.jsonl")
            self.assertEqual(self.add()[1], "do not ask: " + limit(3, "skips in a row", 3))
        between = [
            ("agreed", {"agreed": True, "answer": "A: one"}),
            ("relay with a reason", {"by": "relay", "reason": "too slow"}),
            ("relay asked", {"by": "relay", "asked": True}),
            ("not asked", {}),
        ]
        for label, kw in between:
            for number, expected in ((2, "do not ask: " + limit(2, "skips in a row", 2)), (3, "ask")):
                with self.subTest(label, limit=number):
                    self.fresh()
                    self.run_script("setting", "skips", str(number))
                    self.plant(self.skips(1))
                    self.plant([self.rec(time=at(second=self.serial), **kw)])
                    self.plant(self.skips(1))
                    self.assertEqual(self.add()[1], expected)
        with self.subTest("a reason ends the row"):
            self.fresh()
            self.run_script("setting", "skips", "3")
            self.plant(self.skips(2))
            self.plant([self.rec(time=at(second=self.serial), asked=True, reason="too slow")])
            self.plant(self.skips(2))
            self.assertEqual(self.add()[1], "ask")
        with self.subTest("the longest row counts"):
            self.fresh()
            self.run_script("setting", "skips", "3")
            self.plant(self.skips(3))
            self.plant([self.rec(time=at(second=self.serial), reason="too slow")])
            self.plant(self.skips(1))
            self.assertEqual(self.add()[1], "do not ask: " + limit(3, "skips in a row", 3))

    def test_DS7_a_changed_number_moves_its_limit(self):
        rows = [
            ("days", "working days", 2, lambda: [self.rec(time=at(1)), self.rec(time=at(2))], 2),
            ("reasons", "reasons", 2, lambda: [self.rec(reason="too slow") for _ in range(2)], 2),
            ("skips", "skips in a row", 3, lambda: self.skips(3), 4),
        ]
        for word, name, reached, make, later in rows:
            with self.subTest(word):
                self.fresh()
                self.plant(make())
                self.run_script("setting", word, str(reached))
                self.assertEqual(self.add()[1], "do not ask: " + limit(reached, name, reached))
                self.run_script("setting", word, str(reached + 1))
                self.assertEqual(self.add()[1], "ask")
                self.run_script("setting", word, str(later))
                self.assertEqual(self.add()[1], "do not ask: " + limit(later, name, later))

    def test_DS8_reason_joins_the_record(self):
        rid, _ = self.add()
        for text in ("too slow", "needs a server"):
            self.assertEqual(self.run_script("reason", rid, "--text", text).stdout, rid + " has the reason\n")
        self.assertEqual([line for line in self.lines() if "question" not in line],
                         [{"id": rid, "reason": "too slow"}, {"id": rid, "reason": "needs a server"}])
        self.assertIn("\nreasons: 1 of 60\nskips in a row: 0 of 10\n", self.show())

        before = self.snapshot()
        done = self.run_script("reason", "ffffffffffff", "--text", "too slow", code=2)
        self.assertEqual(done.stderr, "refused: there is no record ffffffffffff\n")
        done = self.run_script("reason", rid, "--text", "  ", code=2)
        self.assertTrue(done.stderr.startswith("usage: "), done.stderr)
        self.assertEqual(self.snapshot(), before)

        far = self.rec(asked=True)
        self.plant([far])
        kept = self.read(OTHER)
        self.run_script("reason", far["id"], "--text", "from here")
        self.assertEqual(self.read(OTHER), kept)
        self.assertEqual(self.lines()[-1], {"id": far["id"], "reason": "from here"})
        self.assertIn("\nreasons: 2 of 60\n", self.show())

    def test_DS9_a_late_reason_breaks_the_row(self):
        records = self.skips(10)
        self.plant(records)
        self.assertEqual(self.add()[1], "do not ask: " + limit(10, "skips in a row", 10))
        self.run_script("reason", records[4]["id"], "--text", "too slow")
        self.assertEqual(self.add()[1], "ask")

    def test_DS10_files_of_two_machines(self):
        self.run_script("setting")
        first = self.skips(2) + [self.rec(time=at(2), reason="too slow")]
        second = [self.rec(time=at(3), reason="too big") for _ in range(2)]
        self.plant(first, "records-first.jsonl")
        self.plant(second, "records-second.jsonl")
        total = self.shown(days=(3, 30), reasons=(3, 60), skips=(2, 10))
        self.assertEqual(self.show(), total)
        self.plant(first, "records-first (copy).jsonl")
        self.assertEqual(self.show(), total)
        for names in (("records-a.jsonl", "records-b.jsonl"), ("records-b.jsonl", "records-a.jsonl")):
            with self.subTest(with_reason=names[0]):
                self.fresh()
                records = self.skips(3)
                self.plant([records[0], dict(records[1], reason="too slow"), records[2]], names[0])
                self.plant(records, names[1])
                self.assertEqual(self.show(), self.shown(days=(1, 30), reasons=(1, 60), skips=(1, 10)))

    def test_DS11_broken_lines_are_skipped(self):
        def broken():
            def bad(**kw):
                return self.rec(asked=True, **{"time": at(5), **kw})

            no_id = bad()
            del no_id["id"]
            whole = json.dumps(bad()).encode()
            return {
                "half a line": whole[:len(whole) // 2],
                "a number": b"7",
                "a list": b"[1, 2]",
                "no id": no_id,
                "an id that is a list": bad(id=["x"]),
                "a time that is a number": bad(time=1700000000),
                "a time that is no time": bad(time="yesterday"),
                "a time with no offset": bad(time=at(5)[:19]),
                "no UTF-8": json.dumps(bad(question="MARK")).encode().replace(b"MARK", b"\xff\xfe"),
            }

        for kind in list(broken()) + ["all"]:
            with self.subTest(kind):
                self.fresh()
                self.run_script("setting")
                lines = broken()
                self.plant([self.rec(asked=True, time=at(2))])
                self.plant(list(lines.values()) if kind == "all" else [lines[kind]])
                self.plant([self.rec(asked=True, time=at(1))])
                self.assertEqual(self.show(), self.shown(days=(2, 30), skips=(2, 10)))
                self.assertEqual(self.add()[1], "ask")
        for kind in ("no by", "a by that is a number"):
            with self.subTest(kind):
                self.fresh()
                good = self.rec(asked=True)
                bad = dict(good, by=7)
                if kind == "no by":
                    del bad["by"]
                self.plant([good], "records-first.jsonl")
                self.plant([bad], "records-second.jsonl")
                self.assertEqual(self.show(), self.shown(days=(1, 30), skips=(1, 10)))

    def test_DS12_a_cut_last_line(self):
        self.run_script("setting")
        half = json.dumps(self.rec(asked=True)).encode()[:40]
        self.plant(self.skips(1) + [half], OWN)
        rid, verdict = self.add()
        self.assertEqual(verdict, "ask")
        written = self.read(OWN).split(b"\n")
        self.assertEqual(json.loads(written[-1])["id"], rid)
        self.assertEqual(written[-2], half)
        self.assertIn("\nskips in a row: 2 of 10\n", self.show())

    def test_DS13_40_adds_at_the_same_time(self):
        self.assertFalse(os.path.exists(self.data))
        running = [subprocess.Popen([sys.executable, SCRIPT, *self.args(question="Question %d?" % i)],
                                    cwd=self.cwd, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    encoding="utf-8") for i in range(40)]
        results = [(process.communicate(timeout=60), process.returncode) for process in running]
        self.assertEqual([code for _, code in results], [0] * 40, [err for (_, err), _ in results if err][:1])
        written = self.lines()
        self.assertEqual(sorted(line["question"] for line in written), sorted("Question %d?" % i for i in range(40)))
        self.assertEqual(sorted(line["id"] for line in written), sorted(out.split()[0] for (out, _), _ in results))
        self.assertEqual(len({line["id"] for line in written}), 40)

    def test_DS14_text_comes_back_as_it_was(self):
        texts = ["it's", 'say "no"', "$HOME", "$(id)", "a `id` b", "first\nsecond", ".stratum/typed",
                 "caf\u00e9", "-x leads", "--why"]
        for text in texts:
            with self.subTest(text=text):
                rid, _ = self.add(question=text, options=text, recommended=text, answer=text, reason=text)
                record = self.record(rid)
                for field in ("question", "options", "recommended", "answer", "reason"):
                    self.assertEqual(record[field], text, field)
                self.run_script("reason", rid, "--text", text)
                self.assertEqual(self.lines()[-1], {"id": rid, "reason": text})

    def test_DS15_setting_with_no_file(self):
        self.assertEqual(self.show(), self.shown())
        self.assertFalse(os.path.exists(self.data))
        self.assertEqual(os.listdir(self.home), [])
        self.assertEqual(os.listdir(self.config), [])

    def test_DS16_each_word_changes_its_part(self):
        steps = [
            (["off"], {"asking": "off"}),
            (["days", "5"], {"asking": "off", "days": (0, 5)}),
            (["reasons", "6"], {"asking": "off", "days": (0, 5), "reasons": (0, 6)}),
            (["skips", "7"], {"asking": "off", "days": (0, 5), "reasons": (0, 6), "skips": (0, 7)}),
            (["on"], {"days": (0, 5), "reasons": (0, 6), "skips": (0, 7)}),
            (["off"], {"asking": "off", "days": (0, 5), "reasons": (0, 6), "skips": (0, 7)}),
            (["default"], {}),
        ]
        for words, parts in steps:
            self.assertEqual(self.show(*words), self.shown(**parts), words)
            self.assertEqual(self.show(), self.shown(**parts), words)

    def test_DS17_a_bad_number_changes_nothing(self):
        self.run_script("setting", "days", "5")
        before = self.read("why.json")
        for word in ("days", "reasons", "skips"):
            for value in ("0", "-1", "1.5", "x", "", "\u0665", "1000000000"):
                with self.subTest(word=word, value=value):
                    done = self.run_script("setting", word, value, code=2)
                    refused = "refused: %s is not a whole number of 1 or more. Nothing changed.\n" % value
                    if value:
                        self.assertEqual(done.stderr, refused)
                    else:
                        self.assertTrue(done.stderr == refused or done.stderr.startswith("usage: "), done.stderr)
                    self.assertEqual(self.read("why.json"), before)

    def test_DS18_each_reached_limit_is_named(self):
        for name in ("days", "reasons", "skips"):
            self.run_script("setting", name, "1")
        self.plant([self.rec(reason="too slow"), self.rec(reason="too big")] + self.skips(1))
        stopped = [limit(1, "working days", 1), limit(2, "reasons", 1), limit(1, "skips in a row", 1)]
        parts = {"days": (1, 1), "reasons": (2, 1), "skips": (1, 1), "stopped": stopped}
        self.assertEqual(self.show(), self.shown(**parts))
        self.assertEqual(self.show("off"), self.shown("off", **parts))
        self.assertEqual(self.show("on"), self.shown(**parts))

    def plant_setting(self, text):
        os.makedirs(self.data, exist_ok=True)
        with open(os.path.join(self.data, "why.json"), "w") as handle:
            handle.write(text)

    def test_DS19_a_setting_that_cannot_be_read(self):
        for text in ("{", "[]", '{"asking": "no"}', '{"days": 0}', '{"days": true}'):
            with self.subTest(text):
                self.fresh()
                self.plant_setting(text)
                fault = SETTING_FAULT % os.path.join(self.data, "why.json")
                for kw, cause in (({}, "the setting file cannot be read"), ({"agreed": "yes"}, "the user agreed")):
                    rid, verdict = self.add(faults=[fault], **kw)
                    self.assertEqual(verdict, "do not ask: " + cause)
                    self.assertIs(self.record(rid)["asked"], False)
                for words in ([], ["on"], ["off"], ["days", "5"], ["reasons", "5"], ["skips", "5"]):
                    done = self.run_script("setting", *words, code=1)
                    self.assertEqual(done.stderr, fault + "\n", words)
                    self.assertEqual(self.read("why.json"), text.encode(), words)
                self.assertTrue(self.show("default").startswith("asking: on\n"))
                self.assertEqual(self.add()[1], "ask")

    @unittest.skipIf(os.geteuid() == 0, "root reads a file with mode 000")
    def test_DS19_a_setting_that_cannot_be_opened(self):
        self.run_script("setting", "off")
        setting = os.path.join(self.data, "why.json")
        os.chmod(setting, 0)
        rid, verdict = self.add(faults=[SETTING_FAULT % setting])
        self.assertEqual(verdict, "do not ask: the setting file cannot be read")
        self.assertIs(self.record(rid)["asked"], False)
        self.assertTrue(self.show("default").startswith("asking: on\n"))
        self.assertEqual(self.add()[1], "ask")

    def assert_fault(self, words, **kw):
        done = self.run_script(*words, code=1, **kw)
        lines = done.stderr.splitlines()
        self.assertEqual(len(lines), 1, done.stderr)
        self.assertTrue(lines[0].startswith("fault: nothing was written in %s: " % self.data), done.stderr)
        self.assertEqual(done.stdout, "")

    def test_DS20_a_folder_that_cannot_be_written(self):
        open(os.path.join(self.home, ".claude"), "w").close()
        for words in (self.args(), ["reason", "0123456789ab", "--text", "too slow"], ["setting", "off"]):
            with self.subTest(words[0]):
                self.assert_fault(words)
        with self.subTest("file size limit 0"):
            self.fresh()
            self.assert_fault(self.args(),
                              preexec_fn=lambda: resource.setrlimit(resource.RLIMIT_FSIZE, (0, 0)))
            self.assertEqual(os.listdir(self.data), [])
            rid, _ = self.add()
            self.assertEqual([line["id"] for line in self.lines()], [rid])
        with self.subTest("the record is cut"):
            self.fresh()
            self.add()
            size = len(self.read(OWN)) + 50
            self.assert_fault(self.args(),
                              preexec_fn=lambda: resource.setrlimit(resource.RLIMIT_FSIZE, (size, size)))
            self.assertEqual(len(self.read(OWN)), size)
            self.assertEqual(self.show(), self.shown(skips=(1, 10)))
        with self.subTest("the record file is a link"):
            self.fresh()
            self.run_script("setting", "on")
            target = os.path.join(self.cwd, "another-file")
            with open(target, "w") as handle:
                handle.write("not a record\n")
            os.chmod(target, 0o644)
            os.symlink(target, os.path.join(self.data, OWN))
            self.assert_fault(self.args())
            with open(target) as handle:
                self.assertEqual(handle.read(), "not a record\n")
            self.assertEqual(stat.S_IMODE(os.stat(target).st_mode), 0o644)
        far = self.rec()
        for words in (self.args(), ["reason", far["id"], "--text", "too slow"], ["setting", "off"]):
            with self.subTest("the folder is a link", command=words[0]):
                self.fresh()
                target = os.path.join(self.cwd, "another-folder")
                os.mkdir(target)
                os.mkdir(os.path.dirname(self.data))
                os.symlink(target, self.data)
                self.plant([far])
                os.chmod(target, 0o755)
                before = self.snapshot()
                done = self.run_script(*words, code=1)
                self.assertEqual(done.stderr,
                                 "fault: nothing was written in %s: the folder is a link\n" % self.data)
                self.assertEqual(done.stdout, "")
                self.assertEqual(self.snapshot(), before)
                self.assertEqual(stat.S_IMODE(os.stat(target).st_mode), 0o755)
        with self.subTest("the .claude folder is a link"):
            self.fresh()
            target = os.path.join(self.cwd, "another-folder")
            os.mkdir(target)
            os.symlink(target, os.path.dirname(self.data))
            rid, _ = self.add()
            self.assertEqual([line["id"] for line in self.lines()], [rid])
            self.assertEqual(os.listdir(target), ["stratum"])

    def test_DS21_modes(self):
        def mode(name=""):
            return stat.S_IMODE(os.stat(os.path.join(self.data, name)).st_mode)

        wide = lambda: os.umask(0o022)
        self.run_script(*self.args(), preexec_fn=wide)
        self.assertEqual((mode(), mode(OWN)), (0o700, 0o600))
        self.run_script("setting", "off", preexec_fn=wide)
        self.assertEqual(mode("why.json"), 0o600)
        for words, name in ((self.args(), OWN), (["setting", "on"], "why.json")):
            with self.subTest(name):
                os.chmod(self.data, 0o755)
                os.chmod(os.path.join(self.data, name), 0o644)
                self.run_script(*words, preexec_fn=wide)
                self.assertEqual((mode(), mode(name)), (0o700, 0o600))

    def test_DS22_git_takes_nothing(self):
        def git(*words):
            return subprocess.run(["git", *words], cwd=self.home, env=self.env, check=True, capture_output=True,
                                  encoding="utf-8").stdout

        git("init", "-q")
        self.add()
        self.run_script("setting", "off")
        open(os.path.join(self.home, "seen.txt"), "w").close()
        self.assertEqual(git("status", "--porcelain", "--untracked-files=all"), "?? seen.txt\n")
        git("add", ".")
        self.assertEqual(git("diff", "--cached", "--name-only"), "seen.txt\n")

        for words in (self.args(), ["setting", "off"]):
            with self.subTest("another .gitignore", command=words[0]):
                self.fresh()
                os.makedirs(self.data)
                with open(os.path.join(self.data, ".gitignore"), "w") as handle:
                    handle.write("build/\n")
                self.assert_fault(words)
                self.assertEqual(self.snapshot(), {".gitignore": b"build/\n"})
            with self.subTest("a .gitignore that is a link", command=words[0]):
                self.fresh()
                os.makedirs(self.data)
                target = os.path.join(self.cwd, "ignore-all")
                with open(target, "w") as handle:
                    handle.write("*\n")
                os.symlink(target, os.path.join(self.data, ".gitignore"))
                self.assert_fault(words)
                self.assertEqual(os.listdir(self.data), [".gitignore"])
                self.assertEqual(os.readlink(os.path.join(self.data, ".gitignore")), target)

    def test_DS23_DS24_each_file_is_in_the_folder_under_home(self):
        def beside():
            found = {os.path.join(top, name) for top, folders, files in os.walk(os.path.dirname(self.home))
                     for name in folders + files}
            return {path for path in found if not path.startswith(self.data + os.sep)}

        before = beside()
        rid, _ = self.add()
        calls = [["reason", rid, "--text", "too slow"]]
        calls += [["setting", *words] for words in ([], ["on"], ["off"], ["days", "5"], ["reasons", "5"],
                                                    ["skips", "5"], ["default"])]
        for words in calls:
            self.run_script(*words)
            self.assertEqual(beside() - before, {os.path.join(self.home, ".claude"), self.data}, words)
        self.assertEqual(set(os.listdir(self.data)), {".gitignore", OWN, "why.json"})
        self.assertEqual(self.record(rid)["id"], rid)
        self.assertEqual(self.read(".gitignore").split(), [b"*"])
        self.assertTrue(self.show().endswith("\nfolder: %s\n" % self.data))

    def test_DS25_wrong_calls(self):
        self.run_script("setting")
        good = self.args(why=False)

        def swap(flag, value):
            words = list(good)
            words[words.index(flag) + 1] = value
            return words

        calls = [[], ["drop"], ["add"], good + ["--color", "red"], good + ["extra"], good + ["--reason"],
                 good + ["--question", "again?"], good + ["--why", "--why"], swap("--agreed", "maybe"),
                 swap("--by", "me")]
        for flag in ("--question", "--options", "--recommended", "--answer", "--agreed", "--by"):
            place = good.index(flag)
            calls += [good[:place] + good[place + 2:], swap(flag, ""), swap(flag, "   ")]
        rid = "0123456789ab"
        calls += [["reason"], ["reason", rid], ["reason", "--text", "x"], ["reason", rid, "--text"],
                  ["reason", rid, "--text", ""], ["reason", "", "--text", "x"],
                  ["reason", rid, "--text", "x", "extra"], ["reason", rid, "--text", "x", "--text", "y"],
                  ["setting", "maybe"], ["setting", "days"], ["setting", "days", "5", "6"], ["setting", "on", "x"],
                  ["setting", "default", "x"]]
        for words in calls:
            with self.subTest(words=words):
                done = self.run_script(*words, code=2)
                usage = done.stderr.splitlines()
                self.assertEqual(len(usage), 3, done.stderr)
                self.assertTrue(usage[0].startswith("usage: "), done.stderr)
                for line, command in zip(usage, ("add", "reason", "setting")):
                    self.assertIn("st-decisions.py " + command, line)
                self.assertEqual(done.stdout, "")
                self.assertFalse(os.path.exists(self.data))
        self.assertEqual(os.listdir(self.home), [])

    @unittest.skipIf(os.geteuid() == 0, "root reads a file with mode 000")
    def test_DS26_a_record_file_that_cannot_be_opened(self):
        for reached in (False, True):
            with self.subTest(a_limit_is_reached=reached):
                self.fresh()
                fault = RECORD_FAULT % self.data
                if reached:
                    self.run_script("setting", "days", "1")
                    self.plant([self.rec()], "records-readable.jsonl")
                far = self.rec()
                self.plant([far])
                os.chmod(os.path.join(self.data, OTHER), 0)
                rid, verdict = self.add(faults=[fault])
                self.assertEqual(verdict, "do not ask: the records cannot be read")
                self.assertIs(self.record(rid)["asked"], False)
                self.assertEqual(self.add(agreed="yes")[1], "do not ask: the user agreed")
                own = self.read(OWN)
                setting = os.path.join(self.data, "why.json")
                before = self.read("why.json") if os.path.exists(setting) else None
                self.assert_fault(["reason", rid, "--text", "too slow"])
                self.assert_fault(["setting", "off"])
                self.assertEqual(self.read(OWN), own)
                self.assertEqual(self.read("why.json") if os.path.exists(setting) else None, before)


if __name__ == "__main__":
    unittest.main()
