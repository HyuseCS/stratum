#!/usr/bin/env bash
set -u
root="${ST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
v=1.60.0
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cov="coverage-skills coverage-agents coverage-hooks coverage-statusline coverage-scripts coverage-procedures coverage-data"
vw="views-full views-fast views-quick views-design views-common"
[ $# -gt 0 ] || set -- coverage missing summaries links kinds vendored screen-links views page readme nomcp atlas validate rebuild risklabel

risklabel() {
  if grep -qF -- "risk level of the main checkout" "$root/docs/harness/model/scripts.c4" "$root/docs/harness/README.md"; then
    echo "FAIL risklabel: the st-advisor.sh label still says the main checkout"
    fail=1
  elif ! grep -qF -- "scripts.st-advisor-sh -[reads]-> stratum.state-json 'risk level of its own checkout'" "$root/docs/harness/model/scripts.c4" \
    || ! grep -qF -- 'St_advisor_sh -. "`risk level of its own checkout`" .-> Stratum.State_json' "$root/docs/harness/README.md" \
    || ! grep -qF -- 'St_advisor_sh -. "`risk level of its own checkout`" .-> StratumState_json' "$root/docs/harness/README.md"; then
    echo "FAIL risklabel: the st-advisor.sh to state.json relation has no own-checkout label"
    fail=1
  else
    echo "ok   risklabel: the st-advisor.sh label names its own checkout"
  fi
}

gate() {
  command -v npx >/dev/null && command -v node >/dev/null || { echo "SKIP $1: npx not found"; return 1; }
  nv=$(node --version)
  python3 -c 'import sys; sys.exit(0 if tuple(int(x) for x in sys.argv[1].lstrip("v").split(".")) >= (22, 22, 3) else 1)' "$nv" || { echo "SKIP $1: node $nv is below 22.22.3"; return 1; }
}

validate() {
  gate validate || return 0
  compgen -G "$root/docs/harness/*/*.c4" >/dev/null || { echo "FAIL validate: docs/harness has no .c4 files"; fail=1; return 0; }
  if out=$(npx -y "likec4@$v" validate "$root/docs/harness" 2>&1); then
    echo "ok   validate: docs/harness validates with likec4@$v"
  else
    echo "FAIL validate: likec4 validate failed"
    printf '%s\n' "$out" | head -n 20
    fail=1
  fi
}

rebuild() {
  gate rebuild || return 0
  h=$(mktemp -d "$tmp/XXXXXX")
  if ! cp -r "$root/docs/harness" "$h/" 2>/dev/null; then
    echo "FAIL rebuild: page is not rebuilt, docs/harness cannot be copied"
    fail=1
    return 0
  fi
  rm -f "$h/harness/README.md"
  if ! out=$(npx -y "likec4@$v" export markdown "$h/harness" 2>&1); then
    echo "FAIL rebuild: export markdown failed"
    printf '%s\n' "$out" | head -n 20
    fail=1
    return 0
  fi
  d=$(diff "$root/docs/harness/README.md" "$h/harness/README.md" 2>&1)
  if [ -n "$d" ]; then
    echo "FAIL rebuild: page is not rebuilt"
    printf '%s\n' "$d" | head -n 10
    fail=1
  else
    echo "ok   rebuild: docs/harness/README.md is what export markdown makes"
  fi
}

atlas() {
  command -v node >/dev/null || { echo "SKIP atlas: node not found"; return 0; }
  if ! node --input-type=module -e '
    import { pathToFileURL } from "node:url";
    import { readFileSync } from "node:fs";
    import vm from "node:vm";
    const { NODES, DECISIONS } = await import(pathToFileURL(process.argv[1]).href);
    const lines = readFileSync(process.argv[2], "utf8").split("\n");
    const pick = (p) => lines.find((l) => l.startsWith(p)) ?? "";
    const render = vm.runInNewContext(`${pick("const NODES = ")}\n${pick("const qOpen=")}\nNODES.map((n) => ({ code: n.code, n: (n.cond || []).length, html: qHtml(n.cond || []) }))`);
    const conds = NODES.flatMap((n) => n.cond || []);
    const resolved = conds.filter((c) => c.r || c.to).length;
    process.stdout.write(JSON.stringify({ nodes: NODES.map((n) => ({ code: n.code, how: n.how })), adrs: DECISIONS.map((d) => d.adr), render, open: conds.length - resolved, resolved }));
  ' "$root/docs/harness/atlas/data.mjs" "$root/docs/harness/atlas/atlas.html" > "$tmp/atlas.json" 2> "$tmp/atlas.err"; then
    echo "FAIL atlas: node could not read docs/harness/atlas/data.mjs and atlas.html"
    head -n 5 "$tmp/atlas.err"
    fail=1
    return 0
  fi
  py atlas "$tmp/atlas.json"
}

py() {
  python3 - "$root" "$v" "$1" "${2:-}" <<'PY' || fail=1
import glob, json, os, re, sys
from itertools import zip_longest

root, v, name = sys.argv[1], sys.argv[2], sys.argv[3]
DOCS = "docs/harness"
bad = []
STR = r"'(?:[^'\\]|\\.)*'"
STR_RE = re.compile(STR)
EXT = re.compile(r"^\s*extend ([a-z0-9-]+) \{\s*$")
FIELD = re.compile(r"^\s*(summary|path|data) '((?:[^'\\]|\\.)*)'\s*$")
TAG = re.compile(r"^\s*#(\w+)\s*$")
LINK = re.compile(r"^\s*[a-z0-9][a-z0-9.-]* -\[(starts|reads|writes|runs|passes)\]-> [a-z0-9][a-z0-9.-]* '(?:[^'\\]|\\.)+'\s*$")
DYN = re.compile(r"^\s*dynamic view ([a-z0-9-]+) \{")
VIEW = re.compile(r"^\s*(?:dynamic )?view ([a-z0-9-]+) \{")
NAV = re.compile(r"navigateTo ([a-z0-9-]+)")
INCLUDE = re.compile(r"^\s*include skills\.st-([a-z0-9-]+) with \{\s*navigateTo ([a-z0-9-]+)\s*\}")
ARROW = re.compile(r"^\s*\S+\s+-(?:\[\w+\]-)?>\s+\S+\s+'((?:[^'\\]|\\.)*)'(?:\s*\{\s*navigateTo\s+[a-z0-9-]+\s*\})?\s*$")
NUMBERED = re.compile(r"^\((\d+)\) (.*)$")
STRATUM = re.compile(rb"\.stratum/[A-Za-z0-9_-]+(?:\.[a-z]+)?")
PLACEHOLDER = re.compile(rb"\.stratum/(?:[A-Za-z0-9_-]|<[^>\s]+>)+(?:\.[a-z]+)?")
ALLOWED = re.compile(r"^(likec4\.config\.json|README\.md|model/[^/]+\.c4|views/[^/]+\.c4|\.likec4/[^/]+\.likec4\.snap|atlas/(data\.mjs|atlas\.html|SYSTEM\.md))$")
SPEC = {
    "element": {"group", "actor", "event", "skill", "agent", "hook", "statusline", "script", "procedure", "pluginfile", "datafile"},
    "relationship": {"starts", "reads", "writes", "runs", "passes"},
    "tag": {"vendored"},
}
DECL = re.compile(r"^\s*(?:([a-z0-9-]+) = ([a-z]+)|(" + "|".join(sorted(SPEC["element"])) + r") ([a-z0-9-]+))(?: " + STR + r")?\s*(\{)?\s*$")
DOTLINK = re.compile(r"^\s*\S+ \.[a-z]+ \S+")
ACTORS = ["user", "codex", "advisor", "github"]
MARK = "<!-- Generated by likec4 export markdown. Do not edit manually. -->"
# ponytail: view table copied from data-model.md "View", edit both when a view changes
VIEWS = [
    ("full", "Full lane", "1-full", 4, None),
    ("full-define", "Full lane: Define", "1-full", 1, "full"),
    ("full-plan", "Full lane: Plan", "1-full", 1, "full"),
    ("full-inspect", "Full lane: Inspect", "1-full", 1, "full"),
    ("full-build", "Full lane: Build", "1-full", 0, "full"),
    ("full-close", "Full lane: Close", "1-full", 1, "full"),
    ("fast", "Fast lane", "2-fast", 1, None),
    ("quick", "Quick lane", "3-quick", 0, None),
    ("design", "Design lane", "4-design", 2, None),
    ("design-new-look", "Design lane: New look", "4-design", 1, "design"),
    ("design-autonomous", "Design lane: Autonomous", "4-design", 0, "design"),
    ("design-custom", "Design lane: Custom", "4-design", 1, "design"),
    ("agents", "Agents", "5-agents", 0, None),
    ("harness", "Harness", "6-harness", 0, None),
    ("dataflow", "Data flow", "7-dataflow", 0, None),
]
HEADS = [r[1] for r in VIEWS]
FEATURE = ["spec.md", "plan.md", "research.md", "data-model.md", "contracts", "quickstart.md", "tasks.md", "checklists", "changes", "decisions.md", "advisor.md", "gaps.md"]
# ponytail: vendored list copied from data-model.md, edit both when a vendored skill changes
VENDORED = ["st-ponytail", "st-ponytail-review", "st-ponytail-audit", "st-ponytail-debt", "st-ponytail-gain", "st-ponytail-help", "st-grill", "st-ui-ux", "st-impeccable", "st-graphify", "st-hallmark", "st-emil-design-eng", "st-mobile-native", "st-break-ui", "st-pick-ui-library", "st-animate-expo"]
HARNESS = [
    ("skills", lambda p: os.path.isdir(at(p)), False),
    ("agents", lambda p: p.endswith(".md"), False),
    ("hooks", lambda p: not p.endswith(".pyc"), True),
    ("statusline", lambda p: True, True),
    ("scripts", lambda p: p.endswith(".sh"), False),
    ("procedures", lambda p: p.endswith(".md"), False),
]


def at(*p):
    return os.path.join(root, *p)


def rel(p):
    return os.path.relpath(p, root).replace(os.sep, "/")


def fail(msg):
    bad.append(msg)
    print(f"FAIL {name}: {msg}")


def done(msg):
    if not bad:
        print(f"ok   {name}: {msg}")


def parse():
    els, bare, links = [], [], []
    for f in sorted(glob.glob(at(DOCS, "model", "*.c4"))):
        fr, depth, stack, ctx = rel(f), 0, [], []
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            line = line.rstrip("\n")
            if "->" in line or DOTLINK.match(line):
                links.append((fr, n, line))
            d, e, fd, tg = DECL.match(line), EXT.match(line), FIELD.match(line), TAG.match(line)
            if d:
                el = {"id": (ctx[-1][0] + "." if ctx else "") + (d[1] or d[4]), "kind": d[2] or d[3], "file": fr, "line": n, "start": depth, "fields": [], "tags": set()}
                (stack if d[5] else bare).append(el)
            elif e:
                ctx.append((e[1], depth))
            elif stack and fd:
                stack[-1]["fields"].append((fd[1], fd[2]))
            elif stack and tg:
                stack[-1]["tags"].add(tg[1])
            code = STR_RE.sub("", line)
            depth += code.count("{") - code.count("}")
            while stack and stack[-1]["start"] >= depth:
                els.append(stack.pop())
            while ctx and ctx[-1][1] >= depth:
                ctx.pop()
    for el in els:
        el["summary"] = [x for k, x in el["fields"] if k == "summary"]
        el["path"] = next((x for k, x in el["fields"] if k == "path"), None)
        el["data"] = next((x for k, x in el["fields"] if k == "data"), None)
    return els, bare, links


def stratum_names(pat=STRATUM):
    names = set()
    for d in ["scripts", "hooks", "statusline", "skills", "agents", "procedures"]:
        for dp, _, fn in os.walk(at(d)):
            for f in fn:
                b = open(os.path.join(dp, f), "rb").read()
                if b"\0" not in b:
                    names.update(m.decode() for m in pat.findall(b))
    return names


def listing(d, keep=lambda p: True, recurse=False):
    base = at(d)
    if not os.path.isdir(base):
        fail(f"{d}/ does not exist")
        return []
    if recurse:
        found = [rel(os.path.join(dp, f)) for dp, _, fn in os.walk(base) for f in fn if "__pycache__" not in dp]
    else:
        found = [f"{d}/{f}" for f in os.listdir(base)]
    return sorted(p for p in found if keep(p))


def cover(items, key):
    have = {e[key] for e in parse()[0]}
    for i in items:
        if i not in have:
            fail(f"{i} has no element")
    done(f"all {len(items)} have an element")


def c_data():
    cover(sorted(stratum_names()) + ["specs/NNN-feature/" + f for f in FEATURE], "data")


def c_missing():
    els = parse()[0]
    names = stratum_names() | {re.sub(r"<[^>]*>", "<>", n) for n in stratum_names(PLACEHOLDER)}
    for e in els:
        if e["path"] and not os.path.exists(at(e["path"])):
            fail(f"{e['path']} does not exist")
        if e["data"] and e["data"].startswith(".stratum/") and e["data"] not in names and re.sub(r"[A-Z]+", "<>", e["data"]) not in names:
            fail(f"{e['data']} is not named in the harness code")
    done("every path exists and every .stratum name is in the code")


def c_summaries():
    els, bare, _ = parse()
    for b in bare:
        fail(f"{b['id']} has no block")
    for e in els:
        s = e["summary"]
        if len(s) != 1:
            fail(f"{e['id']} has {len(s)} summary lines, expected 1")
        elif not 1 <= len(s[0]) <= 200:
            fail(f"{e['id']} summary is {len(s[0])} characters, expected 1 to 200")
        elif len(re.split(r"(?<=[.!?])\s+", s[0].strip())) > 2:
            fail(f"{e['id']} summary has more than 2 sentences")
    done(f"{len(els)} elements have one summary each")


def c_links():
    ls = parse()[2]
    for fr, n, line in ls:
        if not LINK.match(line):
            fail(f"{fr}:{n} is not a source -[kind]-> target 'label' line")
    done(f"{len(ls)} relationship lines have a kind and a label")


def c_kinds():
    spec = at(DOCS, "model", "0-spec.c4")
    if not os.path.isfile(spec):
        return fail(f"{DOCS}/model/0-spec.c4 does not exist")
    block = re.search(r"^specification \{$(.*?)^\}$", open(spec, encoding="utf-8").read(), re.M | re.S)
    if not block:
        return fail(f"{DOCS}/model/0-spec.c4 has no specification block")
    found = {k: set() for k in SPEC}
    for k, x in re.findall(r"^\s*(element|relationship|tag) (\S+)\s*$", block[1], re.M):
        found[k].add(x)
    for k, want in SPEC.items():
        for x in sorted(found[k] - want):
            fail(f"{x} is not an allowed {k}")
        for x in sorted(want - found[k]):
            fail(f"{x} is missing as {k}")
    for f in glob.glob(at(DOCS, "model", "*.c4")):
        if f != spec and re.search(r"^specification \{", open(f, encoding="utf-8").read(), re.M):
            fail(f"{rel(f)} has a specification block")
    done("11 element kinds, 5 relationship kinds and the tag vendored")


def c_vendored():
    els = parse()[0]
    want = {"skills/" + s for s in VENDORED}
    have = {e["path"] for e in els}
    for p in sorted(want - have):
        fail(f"{p} has no element")
    for e in els:
        if e["path"] in want and "vendored" not in e["tags"]:
            fail(f"{e['id']} lacks #vendored")
        if e["path"] not in want and "vendored" in e["tags"]:
            fail(f"{e['id']} has #vendored but is not a vendored skill")
    done(f"{sum(e['path'] in want for e in els)} of {len(VENDORED)} vendored skills have #vendored")


def c_screen_links():
    agents = {x.strip() for x in open(at(DOCS, "model", "agents.c4"), encoding="utf-8")}
    data = open(at(DOCS, "model", "data.c4"), encoding="utf-8").read()
    for s in [
        "agents.st-build -[starts]-> skills.st-ui-ux 'Flutter screen task to build'",
        "agents.st-build -[starts]-> skills.st-emil-design-eng 'screen task to build'",
        "agents.st-build -[starts]-> skills.st-mobile-native 'web screen task to build'",
        "agents.st-build -[starts]-> skills.st-break-ui 'screen task to build'",
        "agents.st-build -[reads]-> skills.st-pick-ui-library 'library list when the task picks a library'",
        "agents.st-build -[starts]-> skills.st-animate-expo 'screen task in an Expo project'",
        "agents.st-build -[reads]-> project.package-json 'expo in the nearest package file'",
    ]:
        if s not in agents:
            fail(f"{s} is not a line of {DOCS}/model/agents.c4")
    old = "agents.st-build -[starts]-> skills.st-ui-ux 'screen task to build'"
    if old in agents:
        fail(f"{old} is still in {DOCS}/model/agents.c4")
    for s in [
        "The persisted design system: MASTER.md and page overrides. /st-ui-ux writes and reads it for Flutter screen tasks.",
        "The project package file. /st-design reads the framework and dev script port, and st-build reads it for expo.",
    ]:
        if f"summary '{s}'" not in data:
            fail(f"{s} is not a summary in {DOCS}/model/data.c4")
    done("seven agent lines, the old agent line and both data summaries as the M2 and M3 rows say")


def view_blocks(f):
    out = []
    for n, line in enumerate(open(f, encoding="utf-8"), 1):
        d = DYN.match(line)
        if d:
            out.append((d[1], []))
        if out:
            out[-1][1].append((n, line.rstrip("\n")))
    return out


def declared_views():
    ids = set()
    for f in glob.glob(at(DOCS, "views", "*.c4")):
        for line in open(f, encoding="utf-8"):
            m = VIEW.match(line)
            if m:
                ids.add(m[1])
    return ids


def c_lane(stem):
    f = at(DOCS, "views", f"{stem}.c4")
    if not os.path.isfile(f):
        return fail(f"{DOCS}/views/{stem}.c4 does not exist")
    rows = [r for r in VIEWS if r[2] == stem]
    bl = view_blocks(f)
    for g, w in zip_longest([v for v, _ in bl], [r[0] for r in rows]):
        if g != w:
            fail(f"{rel(f)} declares view {g or 'none'}, expected {w or 'none'}")
            break
    targets, navs, labels = {}, {}, {}
    for vid, lines in bl:
        targets[vid] = {t for _, line in lines for t in NAV.findall(line)}
        navs[vid] = [t for _, line in lines if "->" in line for t in NAV.findall(line)]
        labels[vid] = []
        floor = next((r[3] for r in VIEWS if r[0] == vid), 0)
        steps, gates = 0, 0
        for n, line in lines:
            i = INCLUDE.match(line)
            if i and i[2] != f"{vid}-{i[1]}":
                fail(f"{vid} include skills.st-{i[1]} opens {i[2]}, expected {vid}-{i[1]}")
            if "->" not in line:
                continue
            a = ARROW.match(line)
            k = NUMBERED.match(a[1]) if a else None
            if k is None:
                fail(f"{vid} line {n} has no (n) label")
                continue
            steps += 1
            if int(k[1]) != steps:
                fail(f"{vid} step {steps} is labelled ({k[1]}), expected ({steps})")
            gates += k[2].startswith("gate: ")
            labels[vid].append(k[2])
        if gates < floor:
            fail(f"{vid} has {gates} gate steps, needs {floor}")
    for vid in navs:
        kids = [r[0] for r in rows if r[4] == vid]
        if not kids:
            continue
        for g, w in zip_longest(navs[vid], kids):
            if g != w:
                fail(f"{vid} step navigateTo is {g or 'none'}, expected {w or 'none'}")
                break
        seen = {x for c in kids for x in labels.get(c, [])}
        for x in labels[vid]:
            if x.startswith("gate: ") and x not in seen:
                fail(f"{vid} gate step '{x}' is in no child view")
    for t in sorted(set().union(*targets.values()) - declared_views()):
        fail(f"navigateTo {t} is not a view")
    for r in rows:
        if r[4] and r[0] not in targets.get(r[4], set()):
            fail(f"{r[0]} is not opened from {r[4]}")
    done(f"{len(rows)} views in order, steps numbered, gate counts, navigateTo targets and order, gate labels met")


def c_common():
    for f in sorted(glob.glob(at(DOCS, "model", "*.c4")) + glob.glob(at(DOCS, "views", "*.c4"))):
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            if "`" in line:
                fail(f"{rel(f)}:{n} has a backtick")
    declared = {e["id"] for e in parse()[0] if e["kind"] == "actor" and e["file"] == f"{DOCS}/model/0-spec.c4"}
    for a in ACTORS:
        if a not in declared:
            fail(f"actor {a} is not declared in {DOCS}/model/0-spec.c4")
    done("no backticks in .c4 files, actors declared")


def c_page():
    p = at(DOCS, "README.md")
    if not os.path.isfile(p):
        return fail(f"{DOCS}/README.md does not exist")
    lines = open(p, encoding="utf-8").read().splitlines()
    if not lines or lines[0] != MARK:
        fail("first line is not the likec4 export marker")
    heads = [x[4:].rstrip() for x in lines if x.startswith("### ")]
    miss = [h for h in HEADS if h not in heads]
    extra = [h for h in heads if h not in HEADS]
    for h in miss:
        fail(f"missing heading {h}")
    for h in extra:
        fail(f"extra heading {h}")
    if not miss and not extra and heads != HEADS:
        fail("headings are out of order")
    blocks = sum(x.strip() == "```mermaid" for x in lines)
    if blocks != len(HEADS):
        fail(f"{blocks} Mermaid blocks, expected {len(HEADS)}")
    done(f"{len(HEADS)} headings in order and {blocks} Mermaid blocks")


def c_readme():
    p = at("README.md")
    if not os.path.isfile(p):
        return fail("README.md does not exist")
    t = open(p, encoding="utf-8").read()
    atlas_link, page_link = f"]({DOCS}/atlas/atlas.html)", f"]({DOCS}/README.md)"
    build = 't=$(mktemp -d) && cp ~/.claude/skills/system-atlas/assets/build.mjs ~/.claude/skills/system-atlas/assets/template.html docs/harness/atlas/data.mjs "$t" && node "$t/build.mjs" && cp "$t/atlas.html" "$t/SYSTEM.md" docs/harness/atlas/ && rm -rf "$t"'
    need = [
        page_link,
        f"npx -y likec4@{v} validate {DOCS}",
        f"npx -y likec4@{v} export markdown {DOCS}",
        "bash tests/test_harness_model.sh",
        f"claude mcp add --scope user likec4 -- npx -y @likec4/mcp@{v}",
        "22.22.3",
        atlas_link,
        f"xdg-open {DOCS}/atlas/atlas.html",
        "~/.claude/skills/system-atlas",
        build,
    ]
    for s in need:
        if s not in t:
            fail(f'missing "{s}"')
    a, l = t.find(atlas_link), t.find(page_link)
    if a >= 0 and l >= 0 and a > l:
        fail(f'"{atlas_link}" comes after "{page_link}"')
    if "claude.ai" in t:
        fail('names "claude.ai"')
    dm = at(DOCS, "atlas", "data.mjs")
    m = re.search(r"^\s*buildCmd: (" + STR + r"),?\s*$", open(dm, encoding="utf-8").read(), re.M) if os.path.isfile(dm) else None
    if not m:
        fail(f"{DOCS}/atlas/data.mjs has no META.buildCmd")
    elif re.sub(r"\\(.)", r"\1", m[1][1:-1]) != build:
        fail(f"META.buildCmd in {DOCS}/atlas/data.mjs is not the README build line")
    done(f"{len(need)} links and commands found, atlas first, META.buildCmd is the build line")


def c_nomcp():
    if os.path.exists(at(".mcp.json")):
        fail(".mcp.json must not exist")
    pj = at(".claude-plugin", "plugin.json")
    if os.path.isfile(pj) and "likec4" in open(pj, encoding="utf-8").read():
        fail(".claude-plugin/plugin.json names likec4")
    for f in ("data.mjs", "atlas.html", "SYSTEM.md"):
        if not os.path.isfile(at(DOCS, "atlas", f)):
            fail(f"{DOCS}/atlas/{f} does not exist")
    for dp, _, fn in os.walk(at(DOCS)):
        for f in fn:
            r = os.path.relpath(os.path.join(dp, f), at(DOCS)).replace(os.sep, "/")
            if not ALLOWED.match(r):
                fail(f"{DOCS}/{r} is not a model-format file")
    done("no .mcp.json, plugin.json does not name likec4, docs/harness holds only model-format files and atlas/data.mjs, atlas/atlas.html, atlas/SYSTEM.md")


def harness_id(p):
    d, _, n = p.partition("/")
    if d == "skills":
        return f"skills.{n}"
    if d == "agents":
        return f"agents.{n[:-3]}"
    return f"{d}." + re.sub(r"[^a-z0-9]+", "-", os.path.basename(p).lower()).strip("-")


def c_atlas():
    data = json.load(open(sys.argv[4], encoding="utf-8"))
    nodes = data["nodes"]
    ids = {e["id"] for e in parse()[0]}
    views = declared_views()
    for s in nodes:
        how = s["how"]
        marks = list(re.finditer(r"LikeC4 (ids?|views):", how))
        if not marks:
            fail(f"{s['code']} has no LikeC4 id or LikeC4 views list")
        for i, m in enumerate(marks):
            end = marks[i + 1].start() if i + 1 < len(marks) else len(how)
            xs = re.findall(r"<code>(.*?)</code>", how[m.end():end])
            if not xs:
                fail(f"{s['code']} has an empty LikeC4 {m[1]} list")
            for x in xs:
                if m[1] == "views":
                    if x not in views:
                        fail(f"{s['code']} names view {x}, not a view of the model")
                elif x not in ids:
                    fail(f"{s['code']} names {x}, not an element of the model")
    lists = {d: listing(d, keep, r) for d, keep, r in HARNESS}
    files = [p for ps in lists.values() for p in ps]
    for p in files:
        h = harness_id(p)
        n = sum(f"<code>{h}</code>" in s["how"] for s in nodes)
        if n != 1:
            fail(f"{h} is in {n} structures, expected 1")
    dp = at("specs", "013-harness-diagram", "decisions.md")
    if not os.path.isfile(dp):
        return fail(f"{rel(dp)} does not exist")
    decs = re.findall(r"^- (D\d+) \(", open(dp, encoding="utf-8").read(), re.M)
    rows = [m[1] for a in data["adrs"] if (m := re.fullmatch(r"decisions\.md (D\d+)", a or ""))]
    named = {x for a in data["adrs"] for x in re.findall(r"\bD\d+\b", a or "")}
    for d in decs:
        if d not in rows:
            fail(f"{d} of decisions.md has no DECISIONS row with adr 'decisions.md {d}'")
    for d in sorted(named - set(decs), key=lambda x: int(x[1:])):
        fail(f"a DECISIONS row names {d}, not a decision in decisions.md")
    qs = 0
    for r in data["render"]:
        qs += r["n"]
        u, li = r["html"].count("undefined"), r["html"].count("<li")
        if u or li < r["n"]:
            fail(f"{r['code']} renders its {r['n']} questions in atlas.html as {li} items, {u} undefined")
    real = {d: len(ps) for d, ps in lists.items()}
    real.update({
        "files": len(files),
        "hooks/": sum(p.count("/") == 1 and p not in ("hooks/commands.json", "hooks/hooks.json") for p in lists["hooks"]),
        "ponytail": sum(p.startswith("hooks/ponytail/") for p in lists["hooks"]),
        "structures": len(nodes),
        "open": data["open"],
        "resolved": data["resolved"],
    })
    B = ["data.mjs", "SYSTEM.md"]
    COUNTS = [
        (r"Plugin files mapped\W+v[\s'\":]+(\d+)", "files", ["data.mjs", "atlas.html"]),
        (r"the (\d+) skill, agent", "files", B),
        (r"into (\d+) structures", "structures", B),
        (r"Its (\d+) open questions", "open", B),
        (r"(\d+) open · ", "open", ["SYSTEM.md"]),
        (r" · (\d+) resolved", "resolved", ["SYSTEM.md"]),
        (r"The (\d+) skills,", "skills", B),
        (r"(\d+) skill folders", "skills", B),
        (r"skills, (\d+) agents,", "agents", B),
        (r"(\d+) agent files", "agents", B),
        (r"(\d+) hook files,", "hooks", B),
        (r"hooks.json and (\d+) hook files", "hooks/", B),
        (r"(\d+) ponytail hook files", "ponytail", B),
        (r"(\d+) statusline files", "statusline", B),
        (r"statusline files, (\d+) scripts,", "scripts", B),
        (r"(\d+) shell scripts", "scripts", B),
        (r"scripts, (\d+) procedures and", "procedures", B),
        (r"procedures/\s+(\d+) step files", "procedures", B),
    ]
    text = {}
    for f in ("data.mjs", "atlas.html", "SYSTEM.md"):
        if os.path.isfile(at(DOCS, "atlas", f)):
            text[f] = open(at(DOCS, "atlas", f), encoding="utf-8").read()
        else:
            fail(f"{DOCS}/atlas/{f} does not exist")
    typed = 0
    for rx, key, fs in COUNTS:
        for f in fs:
            if f not in text:
                continue
            path = f"{DOCS}/atlas/{f}"
            found = re.findall(rx.replace(r"(\d+)", r"([\w.,+-]+)"), text[f])
            if not found:
                fail(f"{path}: no '{rx}' ({key} count)")
            typed += len(found)
            for n in found:
                if n != str(real[key]):
                    fail(f"{path}: '{rx}' found {n}, real {key} count is {real[key]}")
    done(f"{len(nodes)} structures name only model elements and views, {len(files)} harness files are each in one structure, {len(decs)} decisions each have a DECISIONS row, {qs} questions render in atlas.html, {typed} typed counts match the repo")


CHECKS = {
    **{f"coverage-{d}": (lambda d=d, keep=keep, r=r: cover(listing(d, keep, r), "path")) for d, keep, r in HARNESS},
    "coverage-data": c_data,
    "missing": c_missing,
    "summaries": c_summaries,
    "links": c_links,
    "kinds": c_kinds,
    "vendored": c_vendored,
    "screen-links": c_screen_links,
    "views-full": lambda: c_lane("1-full"),
    "views-fast": lambda: c_lane("2-fast"),
    "views-quick": lambda: c_lane("3-quick"),
    "views-design": lambda: c_lane("4-design"),
    "views-common": c_common,
    "page": c_page,
    "readme": c_readme,
    "nomcp": c_nomcp,
    "atlas": c_atlas,
}
if name not in CHECKS:
    print(f"FAIL unknown check {name}")
    sys.exit(1)
if name in ("missing", "summaries", "links", "vendored", "views-common") and not glob.glob(at(DOCS, "model", "*.c4")):
    fail(f"{DOCS}/model has no .c4 files")
CHECKS[name]()
sys.exit(1 if bad else 0)
PY
}

for c in "$@"; do
  case "$c" in
    coverage) for s in $cov; do py "$s"; done ;;
    views) for s in $vw; do py "$s"; done ;;
    validate) validate ;;
    rebuild) rebuild ;;
    atlas) atlas ;;
    risklabel) risklabel ;;
    *) py "$c" ;;
  esac
done
exit $fail
