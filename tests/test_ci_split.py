import glob
import itertools
import os
import re
import subprocess
import tempfile
import unittest

import yaml

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
WORKFLOW = os.environ.get("ST_CI_WORKFLOW") or os.path.join(ROOT, ".github", "workflows", "ci.yml")
LONG = "tests/test_st_worker.sh"
PRINT = {".sh": "echo 'ran {}'\n", ".py": "print('ran {}')\n", ".mjs": "console.log('ran {}')\n"}
FAIL = {".sh": "exit 1\n", ".py": "raise SystemExit(1)\n", ".mjs": "process.exit(1)\n"}
FILES = sorted(os.path.relpath(f, ROOT) for ext in PRINT for f in glob.glob(os.path.join(ROOT, "tests", "*" + ext)))

with open(WORKFLOW, encoding="utf-8") as f:
    JOB = yaml.safe_load(f)["jobs"]["test"]
STEPS = {s["name"]: s for s in JOB["steps"] if "name" in s}
MATRIX = JOB.get("strategy", {}).get("matrix", {})
JOBS = [dict(zip(MATRIX, values)) for values in itertools.product(*MATRIX.values())]


def render(text, job):
    context = {"matrix." + key: value for key, value in job.items()}
    context["strategy.job-total"] = len(JOBS)
    return re.sub(r"\$\{\{\s*(.*?)\s*\}\}", lambda m: str(context[m[1]]), str(text))


def run_jobs(files, failing=None):
    step = STEPS["Run tests"]
    results = []
    with tempfile.TemporaryDirectory() as tmp:
        os.mkdir(os.path.join(tmp, "tests"))
        for name in files:
            ext = os.path.splitext(name)[1]
            with open(os.path.join(tmp, name), "w") as f:
                f.write(PRINT[ext].format(name) + (FAIL[ext] if name == failing else ""))
        for job in JOBS:
            env = {key: render(value, job) for key, value in step.get("env", {}).items()}
            r = subprocess.run(["bash", "-e", "-c", render(step["run"], job)], cwd=tmp, env={**os.environ, **env},
                               stdin=subprocess.DEVNULL, capture_output=True, text=True)
            results.append((r.returncode, re.findall(r"^ran (.+)$", r.stdout, re.M), r.stdout + r.stderr))
    return results


class CiSplitTest(unittest.TestCase):
    def assert_each_ran_once(self, results, files):
        self.assertEqual(sorted(name for _, ran, _ in results for name in ran), sorted(files))

    def test_four_jobs_that_do_not_stop_each_other(self):
        self.assertEqual(len(JOBS), 4)
        self.assertIs(JOB.get("strategy", {}).get("fail-fast"), False)

    def test_each_file_runs_in_one_job(self):
        for new in ([], ["tests/test_a_new.sh"], ["tests/test_a_new.py"], ["tests/test_a_new.mjs"]):
            with self.subTest(new=new):
                results = run_jobs(FILES + new)
                self.assert_each_ran_once(results, FILES + new)
                self.assertEqual([code for code, _, _ in results], [0] * len(JOBS))

    def test_failing_file_fails_only_its_job_and_is_named(self):
        for bad in [LONG] + [next(f for f in FILES if f.endswith(ext) and f != LONG) for ext in PRINT]:
            with self.subTest(bad=bad):
                results = run_jobs(FILES, failing=bad)
                self.assert_each_ran_once(results, FILES)
                for code, ran, output in results:
                    self.assertEqual(code != 0, bad in ran, output)
                    self.assertEqual("FAILED: " + bad in output, bad in ran, output)

    def test_missing_long_file_is_red(self):
        files = [f for f in FILES if f != LONG]
        results = run_jobs(files)
        self.assert_each_ran_once(results, files)
        self.assertTrue(any(code for code, _, _ in results))

    def test_job_with_no_files_is_red(self):
        for code, ran, output in run_jobs([LONG, "tests/test_a.sh"]):
            self.assertEqual(code == 0, bool(ran), output)

    def test_validation_and_lint_run_in_one_job(self):
        for name in ("Validate plugin", "Lint shell"):
            with self.subTest(step=name):
                self.assertRegex(STEPS[name]["if"], r"^\$\{\{ !cancelled\(\) && matrix\.\w+ == \w+ \}\}$")
                key, value = re.search(r"matrix\.(\w+) == (\w+)", STEPS[name]["if"]).groups()
                self.assertEqual([str(job[key]) for job in JOBS].count(value), 1)


if __name__ == "__main__":
    unittest.main()
