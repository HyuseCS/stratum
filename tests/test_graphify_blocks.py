import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
REFERENCES = os.path.join(ROOT, "skills", "st-graphify", "references")

STUB = {
    "__init__.py": "",
    "cache.py": "def drop_unreported_chunk_sources(out_dir, root):\n    return [], 0\n",
    "detect.py": (
        "IMAGE_EXTENSIONS = {'.gif', '.jpeg', '.jpg', '.png', '.svg', '.webp'}\n"
        "PAPER_EXTENSIONS = {'.pdf'}\n"
        "save_manifest = None\n"
        "def detect_incremental(root, **kwargs):\n"
        "    open('scanned.txt', 'w', encoding='utf-8').write(str(root))\n"
        "    return {}\n"
    ),
    "paths.py": "def out_path():\n    return None\n",
    "watch.py": "def _read_build_excludes(out):\n    return None\n_read_build_gitignore = _read_build_excludes\n",
}


def blocks(name, start):
    with open(os.path.join(REFERENCES, name), encoding="utf-8") as f:
        text = f.read()
    return re.findall(r"^```bash\n(.*?)^```$", text[text.index(start):], re.S | re.M)


class BlockTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = os.path.realpath(self.tmp.name)
        self.project = os.path.join(self.dir, "project")
        self.stored = os.path.join(self.project, "graphify-out", ".graphify_root")
        for name, text in STUB.items():
            self.write(os.path.join(self.dir, "stub", "graphify", name), text)
        self.write(os.path.join(self.project, "graphify-out", ".graphify_python"), sys.executable)

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, path, text):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)

    def read(self, path):
        if not os.path.exists(path):
            return None
        with open(path, encoding="utf-8") as f:
            return f.read()

    def run_block(self, block):
        env = {
            "PATH": os.environ.get("PATH", ""),
            "HOME": self.dir,
            "PYTHONPATH": os.path.join(self.dir, "stub"),
        }
        return subprocess.run(["bash", "-c", block], cwd=self.project, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, env=env, timeout=30)


class CoverageTest(BlockTest):
    def partial(self, coverage):
        self.write(self.stored, self.project)
        for name in coverage:
            self.write(os.path.join(self.project, name), "" if name.startswith("empty") else "x\n" * 10)
        self.write(os.path.join(self.project, "graphify-out", ".graphify_chunk_01.json"),
                   json.dumps({"nodes": [], "edges": [], "coverage": coverage}))
        r = self.run_block(blocks("build.md", "**Step B3.5")[0])
        self.assertEqual(r.returncode, 0, r.stderr)
        return self.read(os.path.join(self.project, "graphify-out", ".graphify_partial.txt")).split()

    def test_F27_read_pdf_and_image_are_not_partial(self):
        self.assertEqual(self.partial({"paper.pdf": 3, "SCAN.PDF": 3, "shot.png": 1, "PHOTO.JPG": 1}), [])

    def test_F27_unread_pdf_and_image_are_partial(self):
        self.assertEqual(self.partial({"paper.pdf": 0, "shot.png": 0}), ["paper.pdf", "shot.png"])

    def test_F27_empty_image_is_not_partial(self):
        self.assertEqual(self.partial({"empty.png": 0}), [])

    def test_F27_text_is_counted_in_lines(self):
        self.assertEqual(self.partial({"half.md": 5, "full.md": 10}), ["half.md"])

    def test_F27_prompt_asks_0_for_a_pdf_or_image_not_read_to_its_end(self):
        text = " ".join(self.read(os.path.join(REFERENCES, "extraction-spec.md")).split())
        self.assertIn("For a PDF or an image, report 1 if you read all of it. "
                      "If you did not reach its end, report 0 and emit nothing for it", text)
        self.assertNotIn("number of pages", text)


class UpdateRootTest(BlockTest):
    def update(self, given=""):
        for block in blocks("update.md", "## For --update"):
            r = self.run_block(block.replace("\nINPUT_PATH\n", "\n" + given + "\n"))
            if r.returncode or "detect_incremental(" in block:
                return r
        self.fail("no detect_incremental block in update.md")

    def check_scan(self, want, given=""):
        r = self.update(given)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.read(os.path.join(self.project, "scanned.txt")), want)
        self.assertEqual(self.read(self.stored), want)

    def folder(self, *parts):
        path = os.path.join(self.dir, *parts)
        os.makedirs(path)
        return path

    def test_F4_missing_file_uses_the_project(self):
        self.check_scan(self.project)

    def test_F4_empty_file_uses_the_project(self):
        self.write(self.stored, "\n")
        self.check_scan(self.project)

    def test_F35_folder_outside_the_project_stops_the_update(self):
        old = self.folder("project-old")
        self.write(self.stored, old)
        r = self.update()
        self.assertNotEqual(r.returncode, 0)
        self.assertEqual(r.stderr, f"The last scan was of {old}, outside this folder. "
                                   f"Run the update again with a path: {old}, or . for this folder.\n")
        self.assertEqual(self.read(self.stored), old)
        self.assertIsNone(self.read(os.path.join(self.project, "scanned.txt")))

    def test_F35_folder_outside_the_project_is_kept_when_given(self):
        old = self.folder("project-old")
        self.write(self.stored, old)
        self.check_scan(old, "../project-old")

    def test_F35_given_dot_replaces_a_folder_outside_the_project(self):
        self.write(self.stored, self.folder("project-old"))
        self.check_scan(self.project, ".")

    def test_add_updates_with_no_path(self):
        text = self.read(os.path.join(REFERENCES, "add-watch.md"))
        self.assertIn("run the `--update` pipeline with no path to merge the new file", text)
        self.assertNotIn("pipeline on `./raw`", text)
        self.assertIn("If the update stops or does not find the new file, tell the user.", text)

    def test_F35_root_that_is_gone_is_replaced_with_no_output(self):
        block = blocks("update.md", "## For --update")[0].replace("\nINPUT_PATH\n", "\n\n")
        self.write(self.stored, os.path.join(self.dir, "project-old"))
        r = self.run_block(block)
        self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))
        self.assertEqual(self.read(self.stored), self.project)

    def test_F4_folder_that_is_gone_is_replaced(self):
        self.write(self.stored, os.path.join(self.project, "gone"))
        self.check_scan(self.project)

    def test_F4_stored_dot_uses_the_project(self):
        self.write(self.stored, ".")
        self.check_scan(self.project)

    def test_F48_stored_subfolder_of_a_stopped_build_is_not_used(self):
        self.write(self.stored, self.folder("project", "src"))
        self.check_scan(self.project)

    def test_F48_given_dot_replaces_a_stored_subfolder(self):
        self.write(self.stored, self.folder("project", "src"))
        self.check_scan(self.project, ".")

    def test_F49_given_subfolder_replaces_a_stored_project(self):
        self.write(self.stored, self.project)
        self.check_scan(self.folder("project", "docs"), "docs")

    def test_F36_given_dot_with_a_stored_project_is_scanned(self):
        self.write(self.stored, self.project)
        self.check_scan(self.project, ".")

    def test_F36_given_path_with_no_stored_root_is_used(self):
        self.check_scan(self.folder("project", "docs"), "docs")

    def test_F4_given_path_with_a_space(self):
        self.check_scan(self.folder("other", "my notes"), "../other/my notes")

    def test_F4_given_path_that_does_not_exist_changes_nothing(self):
        self.write(self.stored, ".")
        r = self.update("no-such-folder")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("no-such-folder", r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        self.assertEqual(self.read(self.stored), ".")
        self.assertIsNone(self.read(os.path.join(self.project, "scanned.txt")))

    def test_F4_given_path_is_not_executed(self):
        name = "a$(touch pwned1)`touch pwned2`\"'"
        self.check_scan(self.folder("project", name), name)
        self.assertEqual([f for f in os.listdir(self.project) if f.startswith("pwned")], [])


if __name__ == "__main__":
    unittest.main()
