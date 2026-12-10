import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ATLAS = Path("docs/harness/atlas")
ATLAS_FILES = ["data.mjs", "atlas.html", "SYSTEM.md"]
COPIED = ["docs/harness", "skills", "agents", "hooks", "statusline", "scripts", "procedures"]
DECISIONS = Path("specs/013-harness-diagram/decisions.md")
B = ["data.mjs", "SYSTEM.md"]
ROWS = [
    (["data.mjs"], "Plugin files mapped', v: '", "'", "files"),
    (["atlas.html"], '"Plugin files mapped","v":"', '"', "files"),
    (B, "the ", " skill, agent", "files"),
    (B, "into ", " structures", "structures"),
    (B, "Its ", " open questions", "open"),
    (["SYSTEM.md"], "**", " open · ", "open"),
    (["SYSTEM.md"], " · ", " resolved**", "resolved"),
    (B, "The ", " skills,", "skills"),
    (B, "skills, ", " agents,", "agents"),
    (B, "", " hook files,", "hooks"),
    (B, "", " statusline files", "statusline"),
    (B, "statusline files, ", " scripts,", "scripts"),
    (B, "scripts, ", " procedures and", "procedures"),
    (B, "", " skill folders", "skills"),
    (B, "", " agent files", "agents"),
    (B, "hooks.json and ", " hook files", "hooks/"),
    (B, "", " ponytail hook files", "ponytail"),
    (B, "", " shell scripts", "scripts"),
    (B, "", " step files", "procedures"),
]
CASES = [(f, b, a, k) for files, b, a, k in ROWS for f in files]
TOKENS = [
    ("data.mjs", "", " skill folders", "skills", lambda n: f"1,{n:03d}", "thousands 1,N skill folders"),
    ("data.mjs", "Plugin files mapped', v: '", "'", "files", lambda n: f"{n},000", "thousands Plugin files mapped N,000"),
    ("SYSTEM.md", "", " skill folders", "skills", lambda n: f"-{n}", "sign -N skill folders"),
    ("SYSTEM.md", "", " skill folders", "skills", lambda n: f"{n}e3", "exponent Ne3 skill folders"),
    ("atlas.html", '"Plugin files mapped","v":"', '"', "files", lambda n: f"-{n}", "sign Plugin files mapped -N"),
    ("atlas.html", '"Plugin files mapped","v":"', '"', "files", lambda n: f"{n}e3", "exponent Plugin files mapped Ne3"),
]


def copy_tree(dst):
    for d in COPIED:
        shutil.copytree(ROOT / d, dst / d, symlinks=True, ignore=shutil.ignore_patterns("__pycache__"))
    (dst / DECISIONS).parent.mkdir(parents=True)
    shutil.copyfile(ROOT / DECISIONS, dst / DECISIONS)


def restore(dst):
    for f in ATLAS_FILES:
        shutil.copyfile(ROOT / ATLAS / f, dst / ATLAS / f)


def run_atlas(dst):
    p = subprocess.run(
        ["bash", str(ROOT / "tests/test_harness_model.sh"), "atlas"],
        env=dict(os.environ, ST_ROOT=str(dst)),
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        encoding="utf-8",
    )
    return p.returncode, p.stdout.splitlines()


def bump(path, before, after, new=lambda n: str(n + 1)):
    text = path.read_text(encoding="utf-8")
    m = re.search(re.escape(before) + r"(\d+)" + re.escape(after), text)
    if not m:
        return None
    old = int(m[1])
    path.write_text(text[: m.start(1)] + new(old) + text[m.end(1):], encoding="utf-8")
    return old


def caught(code, lines, file, key, old):
    return code == 1 and any(
        line.startswith(f"FAIL atlas: docs/harness/atlas/{file}: ")
        and f"found {old + 1}," in line
        and re.search(rf"real {re.escape(key)} count is {old}(?!\d)", line)
        for line in lines
    )


def removed_caught(code, lines):
    return code == 1 and any(
        line.startswith("FAIL atlas: docs/harness/atlas/data.mjs: ") and "no '" in line and "(skills count)" in line
        for line in lines
    )


def token_caught(code, lines, file, key, token):
    return code == 1 and any(
        line.startswith(f"FAIL atlas: docs/harness/atlas/{file}: ") and f"found {token}, real {key} count is " in line
        for line in lines
    )


def missing_caught(code, lines):
    return code == 1 and not any("Traceback" in line for line in lines) and any(
        line.startswith("FAIL atlas: ") and "docs/harness/atlas/SYSTEM.md" in line for line in lines
    )


def main():
    tmp = Path(tempfile.mkdtemp())
    try:
        copy_tree(tmp)
        code, lines = run_atlas(tmp)
        if code != 0 or not any(line.startswith("ok   atlas") for line in lines):
            print("\n".join(lines))
            print("FAIL control: the unchanged copy does not pass the atlas check")
            return 1
        results = []
        for file, before, after, key in CASES:
            restore(tmp)
            label = f"{file} {before}N{after}"
            old = bump(tmp / ATLAS / file, before, after)
            if old is None:
                print(f"NOMATCH {label}")
                return 1
            code, lines = run_atlas(tmp)
            ok = caught(code, lines, file, key, old)
            results.append(ok)
            print(f"{'caught' if ok else 'MISSED'} {label}")
        restore(tmp)
        data = tmp / ATLAS / "data.mjs"
        text, n = re.subn(r"\d+ skill folders", "skill folders", data.read_text(encoding="utf-8"), count=1)
        if not n:
            print("NOMATCH data.mjs N skill folders")
            return 1
        data.write_text(text, encoding="utf-8")
        code, lines = run_atlas(tmp)
        ok = removed_caught(code, lines)
        results.append(ok)
        print(f"{'caught' if ok else 'MISSED'} data.mjs removed N skill folders")
        for file, before, after, key, new, label in TOKENS:
            restore(tmp)
            old = bump(tmp / ATLAS / file, before, after, new)
            if old is None:
                print(f"NOMATCH {file} {before}N{after}")
                return 1
            code, lines = run_atlas(tmp)
            ok = token_caught(code, lines, file, key, new(old))
            results.append(ok)
            print(f"{'caught' if ok else 'MISSED'} {file} {label}")
        restore(tmp)
        (tmp / ATLAS / "SYSTEM.md").unlink()
        code, lines = run_atlas(tmp)
        ok = missing_caught(code, lines)
        results.append(ok)
        print(f"{'caught' if ok else 'MISSED'} SYSTEM.md removed")
        print(f"{sum(results)} of {len(results)} caught")
        return 0 if all(results) else 1
    finally:
        shutil.rmtree(tmp)


if __name__ == "__main__":
    sys.exit(main())
