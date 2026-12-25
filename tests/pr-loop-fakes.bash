# shellcheck shell=bash disable=SC2034,SC2154

fakes_init() {
  local v
  for v in $(compgen -e); do
    case $v in GIT_*|CLAUDE_PLUGIN_OPTION_*|GH_*|GITHUB_*) unset "$v" ;; esac
  done
  export PRT=$1 REALGIT PRFAKES script
  REALGIT=$(command -v git)
  PRFAKES=${BASH_SOURCE[0]}
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export PRW=$PRT/w PRBIN=$PRT/bin
  export REC=$PRW/co/.stratum/advisor/pr/7.json
  TAB=$'\t'
  fail=0
  mkdir -p "$PRBIN" "$PRT/saved" "$PRT/empty"
  : > "$PRT/all-gh.log"
  : > "$PRT/all-git.log"
  cat > "$PRBIN/gh" <<'FAKE'
#!/usr/bin/env -S python3 -I -S
import json, os, re, sys

W, T = os.environ["PRW"], os.environ["PRT"]
SLUG = "octo/demo"
SHORT = {"-q": "--jq", "-R": "--repo", "-L": "--limit", "-c": "--commit", "-b": "--branch", "-e": "--event", "-s": "--status", "-w": "--workflow", "-H": "--header"}
VIEW = """additions assignees author autoMergeRequest baseRefName baseRefOid body changedFiles closed closedAt closingIssuesReferences
comments commits createdAt deletions files fullDatabaseId headRefName headRefOid headRepository headRepositoryOwner id isCrossRepository
isDraft labels latestReviews maintainerCanModify mergeCommit mergeStateStatus mergeable mergedAt mergedBy milestone number
potentialMergeCommit projectCards projectItems reactionGroups reviewDecision reviewRequests reviews state statusCheckRollup title
updatedAt url""".split()
CHECKS = "bucket completedAt description event link name startedAt state workflow".split()
RUNS = """attempt conclusion createdAt databaseId displayTitle event headBranch headSha name number startedAt status updatedAt url
workflowDatabaseId workflowName""".split()
REPO = {"nameWithOwner": SLUG, "name": "demo", "owner": {"id": "U_1", "login": "octo"}, "id": "R_1",
        "url": f"https://github.com/{SLUG}", "defaultBranchRef": {"name": "main"}, "isPrivate": False, "isFork": False}


def log(x):
    for p in (f"{W}/gh.log", f"{T}/all-gh.log"):
        with open(p, "a") as f:
            f.write(json.dumps(x) + "\n")


def end(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


def unknown(msg):
    log(f"fake gh: {msg}")
    end(msg)


def load(name, default=None):
    try:
        with open(f"{W}/gh/{name}") as f:
            return json.load(f)
    except FileNotFoundError:
        return default


def store(name, data):
    p = f"{W}/gh/{name}"
    with open(p + ".new", "w") as f:
        json.dump(data, f)
    os.replace(p + ".new", p)


def parse(rest, valued, bools=()):
    pos, o, i = [], {}, 0
    while i < len(rest):
        a = rest[i]
        i += 1
        if not a.startswith("-"):
            pos.append(a)
            continue
        if a.startswith("--"):
            k, eq, v = a.partition("=")
        else:
            k, v = SHORT.get(a[:2], a[:2]), a[2:]
            eq, v = v != "", v.removeprefix("=")
        if k in bools:
            o[k] = v != "false" if eq else True
        elif k in valued:
            if not eq:
                if i == len(rest):
                    unknown(f"flag needs an argument: {a}")
                v = rest[i]
                i += 1
            o[k] = f"{o[k]},{v}" if k == "--json" and k in o else v
        else:
            unknown(f"unknown flag: {a}")
    if o.get("--repo", SLUG).removeprefix("github.com/") != SLUG:
        end("GraphQL: Could not resolve to a Repository")
    return pos, o


def emit(data, jq):
    if jq is None:
        print(json.dumps(data))
        return
    import subprocess
    sys.stdout.flush()
    if subprocess.run(["jq", "-rc", jq], input=json.dumps(data), text=True).returncode:
        sys.exit(1)


def pick(rows, o, known, what):
    if "--json" not in o:
        unknown(f"{what} without --json is not modelled" if "--jq" not in o else "cannot use `--jq` without specifying `--json`")
    want = o["--json"].split(",")
    for f in want:
        if f not in known:
            end(f'Unknown JSON field: "{f}"\nAvailable fields:\n  ' + "\n  ".join(known))
        for r in rows if isinstance(rows, list) else [rows]:
            if f not in r:
                unknown(f"{what}: the field {f} is not modelled")
    cut = lambda r: {f: r[f] for f in sorted(want)}
    emit([cut(r) for r in rows] if isinstance(rows, list) else cut(rows), o.get("--jq"))


def hint(pr):
    if pr["state"] == "OPEN":
        print("hint: if you need to wait for this pull request to be reviewed, merged, or closed before continuing, use this instead of polling:\n"
              f"    gh event listen --resource {pr['url']}", file=sys.stderr)


def pull(pos):
    if len(pos) != 1:
        unknown("name the pull request one time, by its number")
    m = re.fullmatch(rf"#?(\d+)|https://github\.com/{SLUG}/pull/(\d+)", pos[0])
    n = m and (m[1] or m[2])
    pr = n and load(f"pr-{n}.json")
    if not pr:
        end(f"GraphQL: Could not resolve to a PullRequest with the number of {pos[0]}. (repository.pullRequest)")
    return n, pr


def pr_view(rest):
    pos, o = parse(rest, ("--json", "--jq", "--repo"))
    pr = pull(pos)[1]
    pick(pr, o, VIEW, "pr view")
    hint(pr)


def pr_checks(rest):
    pos, o = parse(rest, ("--json", "--jq", "--repo"))
    n, pr = pull(pos)
    rows = load(f"checks-{n}.json", [])
    later = load("after-checks.json")
    if later:
        store(f"pr-{n}.json", {**pr, **later})
    if not rows:
        end(f"no checks reported on the '{pr['headRefName']}' branch")
    if "--json" in o or "--jq" in o:
        pick(rows, o, CHECKS, "pr checks")
        return
    for r in rows:
        print(r["name"], r["bucket"], "1s", r["link"], r["description"], sep="\t")
    buckets = {r["bucket"] for r in rows}
    sys.exit(1 if buckets & {"fail", "cancel"} else 8 if "pending" in buckets else 0)


def pr_list(rest):
    pos, o = parse(rest, ("--json", "--jq", "--repo", "--head", "--base", "--state", "--limit"))
    if pos:
        end(f'unknown command "{pos[0]}" for "gh pr list"')
    rows = [load(x) for x in sorted(os.listdir(f"{W}/gh"), reverse=True) if re.fullmatch(r"pr-\d+\.json", x)]
    rows = [r for r in rows if o.get("--state", "open") in (r["state"].lower(), "all")]
    for flag, key in (("--head", "headRefName"), ("--base", "baseRefName")):
        rows = [r for r in rows if o.get(flag, r[key]) == r[key]]
    pick(rows[:int(o.get("--limit", 30))], o, VIEW, "pr list")


def pr_ready(rest):
    pos, o = parse(rest, ("--repo",))
    n, pr = pull(pos)
    if pr["state"] != "OPEN":
        end(f'X Pull request {SLUG}#{n} is closed. Only draft pull requests can be marked as "ready for review"')
    if not pr["isDraft"]:
        print(f'! Pull request {SLUG}#{n} is already "ready for review"', file=sys.stderr)
        return
    store(f"pr-{n}.json", {**pr, "isDraft": False})
    print(f'✓ Pull request {SLUG}#{n} is marked as "ready for review"', file=sys.stderr)


def run_list(rest):
    pos, o = parse(rest, ("--json", "--jq", "--repo", "--limit", "--commit", "--branch", "--event", "--status", "--workflow"))
    if pos:
        end(f'unknown command "{pos[0]}" for "gh run list"')
    rows = load("runs.json", [])
    for flag, keys in (("--commit", ["headSha"]), ("--branch", ["headBranch"]), ("--event", ["event"]),
                       ("--status", ["status", "conclusion"]), ("--workflow", ["workflowName"])):
        if flag in o:
            rows = [r for r in rows if o[flag] in [r[k] for k in keys]]
    pick(rows[:int(o.get("--limit", 20))], o, RUNS, "run list")


def run_rerun(rest):
    pos, o = parse(rest, ("--repo",), ("--failed",))
    if len(pos) != 1:
        unknown("run rerun needs one run id")
    run = next((r for r in load("runs.json", []) if str(r["databaseId"]) == pos[0]), None)
    if not run:
        end(f"failed to get run: HTTP 404: Not Found (https://api.github.com/repos/{SLUG}/actions/runs/{pos[0]})")
    if run["status"] != "completed":
        end(f"run {pos[0]} cannot be rerun; This workflow is already running")
    print(f"✓ Requested rerun of run {pos[0]}")


def repo_view(rest):
    pos, o = parse(rest, ("--json", "--jq", "--repo"))
    if pos not in ([], [SLUG]):
        end("GraphQL: Could not resolve to a Repository")
    pick(REPO, o, list(REPO), "repo view")


def api(rest):
    pos, o = parse(rest, ("--jq", "--header"), ("--paginate", "--slurp"))
    if len(pos) != 1:
        unknown("api takes one endpoint")
    if o.get("--slurp") and not o.get("--paginate"):
        end("`--paginate` required when passing `--slurp`")
    if o.get("--slurp") and "--jq" in o:
        end("the `--slurp` option is not supported with `--jq` or `--template`")
    path, _, query = pos[0].removeprefix("https://api.github.com").lstrip("/").partition("?")
    path = path.replace("{owner}", "octo").replace("{repo}", "demo")
    args = dict(q.partition("=")[::2] for q in query.split("&") if q)
    if path == "user":
        emit({"id": 1, "login": load("login.json", "octo"), "type": "User"}, o.get("--jq"))
        later = load("after-user.json")
        if later:
            store("pr-7.json", {**load("pr-7.json"), **later})
        return
    m = re.fullmatch(rf"repos/{SLUG}/(issues|pulls)/(\d+)/(comments|reviews)", path)
    pr = m and load(f"pr-{m[2]}.json")
    if not pr or m[1] == "issues" and m[3] == "reviews":
        print('{"message":"Not Found","documentation_url":"https://docs.github.com/rest","status":"404"}')
        end("gh: Not Found (HTTP 404)")
    rows = load(f"{m[1]}-{m[3]}-{m[2]}.json", [])
    size, page = min(int(args.get("per_page", 30)), 100), int(args.get("page", 1))
    pages = [rows[i:i + size] for i in range((page - 1) * size, max(len(rows), 1), size)] or [[]]
    if not o.get("--paginate"):
        pages = pages[:1]
    if o.get("--slurp"):
        emit(pages, None)
    elif "--jq" in o:
        for p in pages:
            emit(p, o["--jq"])
    else:
        emit([r for p in pages for r in p], None)
    if m[1] == "pulls":
        hint(pr)


A = sys.argv[1:]
log(A)
if os.path.exists(f"{W}/gh/fail"):
    end(open(f"{W}/gh/fail").read().strip())
calls = {("pr", "view"): pr_view, ("pr", "checks"): pr_checks, ("pr", "list"): pr_list, ("pr", "ready"): pr_ready,
         ("run", "list"): run_list, ("run", "rerun"): run_rerun, ("repo", "view"): repo_view}
if A[:1] == ["api"]:
    api(A[1:])
elif tuple(A[:2]) in calls:
    calls[tuple(A[:2])](A[2:])
else:
    unknown(f'unknown command "{" ".join(A[:2])}" for "gh"')
FAKE
  cat > "$PRBIN/git" <<'FAKE'
#!/usr/bin/env bash
printf -v line '%q ' "$@"
printf '%s\n' "$line" >> "$PRW/git.log"
printf '%s\n' "$line" >> "$PRT/all-git.log"
exec "$REALGIT" "$@"
FAKE
  cat > "$PRBIN/sleep" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$PRW/sleep.log"
n=$(wc -l < "$PRW/sleep.log")
if [ -e "$PRW/on-sleep/$n" ]; then CO=$PRW/co SID=sess-A; . "$PRFAKES"; . "$PRW/on-sleep/$n"; fi
[ "$n" -lt "${SLEEP_MAX:-400}" ] || { echo "fake sleep: $n looks, the script does not stop" >&2; kill -TERM "$PPID"; }
FAKE
  chmod +x "$PRBIN/gh" "$PRBIN/git" "$PRBIN/sleep"
  build_world
  save new
}

rgit() { "$REALGIT" "$@"; }
co() { rgit -C "$PRW/co" "$@"; }
head_sha() { co rev-parse HEAD; }

build_world() {
  local c=$PRW/co f
  mkdir -p "$PRW/gh" "$PRW/on-sleep"
  GIT_TEMPLATE_DIR=$PRT/empty rgit init -q --bare -b main "$PRW/origin.git"
  GIT_TEMPLATE_DIR=$PRT/empty rgit init -q -b main "$c"
  co config user.name t
  co config user.email t@t
  mkdir "$c/.stratum"
  printf '.stratum/advisor/\n' > "$c/.gitignore"
  printf '{}\n' > "$c/.stratum/state.json"
  for f in a b c; do printf 'def %s():\n    return 1\n' $f > "$c/$f.py"; done
  ln -s a.py "$c/link.py"
  co add -A
  co commit -q -m first
  co branch develop
  printf '# base\n' >> "$c/c.py"
  co commit -q -a -m second
  co remote add origin "$PRW/origin.git"
  co push -q origin main develop
  co remote set-head origin main
  co checkout -q -b feat/x
  printf '# feature\n' | tee -a "$c/a.py" >> "$c/b.py"
  co commit -q -a -m feature
  co push -q -u origin feat/x 2>/dev/null
  GIT_TEMPLATE_DIR=$PRT/empty rgit clone -q "$PRW/origin.git" "$PRW/other"
  rgit -C "$PRW/other" config user.name u
  rgit -C "$PRW/other" config user.email u@u
  gh_pr 7
  green
}

save() { rm -rf "$PRT/saved/$1"; cp -a "$PRW" "$PRT/saved/$1"; }
load() {
  rm -rf "$PRW"
  cp -a "$PRT/saved/$1" "$PRW"
  CO=$PRW/co SID=sess-A
}

gh_pr() {
  jq -n --argjson n "$1" --arg h "$(head_sha)" --arg b "$(co rev-parse main)" '{
    number:$n, id:"PR_\($n)", state:"OPEN", isDraft:false, title:"A change", body:"", url:"https://github.com/octo/demo/pull/\($n)",
    headRefName:"feat/x", headRefOid:$h, baseRefName:"main", baseRefOid:$b, mergeable:"MERGEABLE", mergeStateStatus:"CLEAN",
    autoMergeRequest:null, mergedAt:null, mergedBy:null, mergeCommit:null, closed:false, closedAt:null, isCrossRepository:false,
    author:{id:"U_1",is_bot:false,login:"octo",name:"Octo"}, headRepository:{id:"R_1",name:"demo",nameWithOwner:"octo/demo"},
    headRepositoryOwner:{id:"U_1",login:"octo"}, createdAt:"2026-12-24T00:00:00Z", updatedAt:"2026-12-24T00:00:00Z"}' > "$PRW/gh/pr-$1.json"
}
gh_edit() { jq "${@:2}" "$PRW/gh/$1" > "$PRW/gh/$1.tmp" && mv "$PRW/gh/$1.tmp" "$PRW/gh/$1"; }
pr_set() { gh_edit "pr-${2:-7}.json" "$1"; }
pr_draft() { pr_set ".isDraft=$1" "${2:-7}"; }
pr_head() { gh_edit "pr-${2:-7}.json" --arg s "$1" '.headRefOid=$s'; }
pr_conflict() { pr_set '.mergeable="CONFLICTING" | .mergeStateStatus="DIRTY"' "${1:-7}"; }
pr_merged() { pr_set '.state="MERGED" | .closed=true | .closedAt="2026-12-24T01:00:00Z" | .mergedAt=.closedAt | .mergeCommit={oid:"1111111111111111111111111111111111111111"} | .mergeable="UNKNOWN" | .mergeStateStatus="UNKNOWN"' "${1:-7}"; }
pr_closed() { pr_set '.state="CLOSED" | .closed=true | .closedAt="2026-12-24T01:00:00Z" | .mergeable="UNKNOWN" | .mergeStateStatus="UNKNOWN"' "${1:-7}"; }
pr_automerge() { pr_set '.autoMergeRequest={authorEmail:null,commitBody:null,commitHeadline:null,mergeMethod:"MERGE",enabledAt:"2026-12-24T00:00:00Z",enabledBy:{login:"octo"}}' "${1:-7}"; }

run_id() { echo $((16#${1:0:7} + 1000000000)); }
gh_checks() {
  printf '%s\n' "$@" | jq -Rn '[inputs | select(. != "") | split("|") | {
    name:.[0], bucket:.[1], workflow:(.[2] // ""), description:"", event:(if .[2] then "pull_request" else "" end),
    state:({pass:"SUCCESS",fail:"FAILURE",pending:"IN_PROGRESS",skipping:"SKIPPED",cancel:"CANCELLED"}[.[1]]),
    link:(if .[3] then "https://github.com/octo/demo/actions/runs/\(.[3])/job/\(.[3])1" else "https://app.example/check" end),
    startedAt:"2026-12-24T00:00:00Z", completedAt:(if .[1] == "pending" then "0001-01-01T00:00:00Z" else "2026-12-24T00:01:00Z" end)}]' > "$PRW/gh/checks-7.json"
}
gh_runs() {
  printf '%s\n' "$@" | jq -Rn '[inputs | select(. != "") | split("|") | {
    headSha:.[0], databaseId:(.[1]|tonumber), status:.[2], conclusion:.[3], attempt:((.[4] // "1")|tonumber), workflowName:(.[6] // "CI"), name:(.[6] // "CI"),
    event:"pull_request", headBranch:"feat/x", displayTitle:"A change", number:1, workflowDatabaseId:((.[5] // "5")|tonumber),
    url:"https://github.com/octo/demo/actions/runs/\(.[1])", createdAt:"2026-12-24T00:00:00Z", startedAt:"2026-12-24T00:00:00Z", updatedAt:"2026-12-24T00:01:00Z"}]' > "$PRW/gh/runs.json"
}
ci_state() {
  local s r a=()
  s=$(head_sha) r=$(run_id "$s")
  while [ $# -gt 2 ]; do a+=("$1|CI|$r"); shift; done
  gh_checks "${a[@]}"
  gh_runs "$s|$r|$1|$2|1"
}
no_checks() { gh_checks; gh_runs; }
app_check() { gh_checks "CodeRabbit|$1"; gh_runs; }
green() { pr_head "$(head_sha)"; pr_set '.mergeable="MERGEABLE" | .mergeStateStatus="CLEAN"'; ci_state 'lint|pass' 'unit-tests|pass' completed success; }
gh_comment() {
  local f=$1-7.json
  [ -e "$PRW/gh/$f" ] || echo '[]' > "$PRW/gh/$f"
  gh_edit "$f" --argjson id "$2" --arg u "$3" --arg t "$4" --arg b "$5" --arg p "${6:-}" --argjson l "${7:-null}" --arg k "$1" '. + [
    {id:$id, node_id:"N_\($id)", user:{id:1,login:$u,type:$t}, body:$b, html_url:"https://github.com/octo/demo/pull/7#c\($id)", author_association:"NONE"}
    + if $k == "pulls-reviews" then {state:"COMMENTED",submitted_at:"2026-12-24T00:00:00Z",commit_id:null}
      else {created_at:"2026-12-24T00:00:00Z",updated_at:"2026-12-24T00:00:00Z"} end
    + if $k == "pulls-comments" then {path:$p,line:$l,original_line:$l,side:"RIGHT",commit_id:null} else {} end]'
}
gh_comment_edit() { gh_edit "$1-7.json" --argjson id "$2" --arg b "$3" 'map(if .id == $id then .body=$b | if has("updated_at") then .updated_at="2026-12-24T02:00:00Z" else . end else . end)'; }
gh_fails() { printf '%s\n' "$1" > "$PRW/gh/fail"; }
gh_works() { rm -f "$PRW/gh/fail"; }
on_sleep() { printf '%s\n' "$2" >> "$PRW/on-sleep/$1"; }

gh_count() { jq -s --args 'map(select(type == "array" and .[:($ARGS.positional|length)] == $ARGS.positional)) | length' "$@" < "$PRW/gh.log" 2>/dev/null || echo 0; }
gh_count_api() { jq -s --arg e "$1" 'map(select(type == "array" and .[0] == "api" and any(.[1:][]; test($e)))) | length' < "$PRW/gh.log" 2>/dev/null || echo 0; }
clear_log() { : > "$PRW/gh.log"; }
gh_log_bad() {
  jq -c 'select((type == "array" and (
    .[:2] == ["pr","view"] or .[:2] == ["pr","checks"] or .[:2] == ["pr","list"] or .[:2] == ["run","list"] or .[:2] == ["repo","view"]
    or (length == 3 and .[:2] == ["pr","ready"] and (.[2]|test("^[0-9]+$")))
    or (length == 4 and .[:2] == ["run","rerun"] and (.[2]|test("^[0-9]+$")) and .[3] == "--failed")
    or (.[0] == "api" and all(.[1:][]; test("^(-[XfF]|--method|--field|--raw-field|--input|graphql)")|not)))) | not)' "$1"
}
git_log_bad() { grep -E '(^| )(push|rebase) |(^| )branch (.* )?(-D|-d|--delete) ' "$1"; }

run_loop() {
  local id=(CLAUDE_CODE_SESSION_ID="$SID")
  [ "$SID" != unset ] || id=(-u CLAUDE_CODE_SESSION_ID)
  (cd "$CO" && exec env "${id[@]}" CLAUDE_PROJECT_DIR="$CO" PATH="$PRBIN:$PATH" timeout -k 2 "${LOOP_MAX:-60}" bash "$script" "$@") < /dev/null
}
read_answer() { one=${out%%$'\n'*}; [ -n "$out" ] || one=${err%%$'\n'*}; all=$out$'\n'$err; }
loop() {
  out=$(run_loop "$@" 2> "$PRT/err")
  rc=$?
  err=$(cat "$PRT/err")
  read_answer
}

say() {
  if [ "$1" = 0 ]; then echo "ok   $2"; else printf 'FAIL %s (last answer: exit %s, %.150s)\n' "$2" "$rc" "${one:-no output}"; fail=1; fi
}
check() { eval "$2"; say $? "$1"; }
is() { [ "$rc" = "$2" ] && [ "$one" = "$3" ]; say $? "$1"; }
ids_are() {
  local p=$1
  shift
  [[ $one == "$p "* ]] && [ "$(grep -oE 'F[0-9]+' <<< "${one#"$p "}" | sort -u | paste -sd' ')" = "$*" ]
}
refused() { [ "$rc" = 2 ] && [[ $one == "refused: "* ]]; }

rec() { jq -r "$1" "$REC" 2>/dev/null; }
rec_is() { jq -e "$1" "$REC" > /dev/null 2>&1; }
keep() { rm -f "$PRT/keep"; cp "$REC" "$PRT/keep" 2>/dev/null; }
kept() { [ -f "$PRT/keep" ] && cmp -s "$REC" "$PRT/keep"; }
rec_age() {
  python3 -I - "$REC" "$1" "$2" <<'PY' 2>/dev/null
import datetime, json, sys

path, field, secs = sys.argv[1], sys.argv[2], int(sys.argv[3])
moved = 0


def shift(v):
    global moved
    if isinstance(v, dict):
        return {k: v[k] if k == "sha" else shift(v[k]) for k in v}
    if isinstance(v, bool) or v is None:
        return v
    if isinstance(v, (int, float)) and v > 1e9:
        moved += 1
        return v - secs * (1000 if v > 1e12 else 1)
    if isinstance(v, str):
        if v.isdigit() and int(v) > 1e9:
            moved += 1
            return str(int(v) - secs)
        try:
            t = datetime.datetime.fromisoformat(v) - datetime.timedelta(seconds=secs)
        except ValueError:
            return v
        moved += 1
        s = t.isoformat(sep=v[10:11] or "T")
        return s.replace("+00:00", "Z") if v.endswith("Z") else s
    return v


with open(path) as f:
    rec = json.load(f)
rec[field] = shift(rec.get(field))
with open(path, "w") as f:
    json.dump(rec, f)
sys.exit(not moved)
PY
}

begin() {
  loop start 7 --head "$(head_sha)" --ci "$1"
  [ "$1" = no ] || loop tests 7 unit-tests CI
}
settle() { loop next 7; rec_age head_seen 180; }
list() { printf '%s\n' "$@" | jq -s . > "$PRW/list.json"; }
finding() { jq -nc --arg s "$1" --arg r "$2" --arg a "$3" '{source:$s,reported:$r,area:$a,text:"it is wrong"}'; }
with() { jq -c "$2" <<< "$1"; }
again() { jq -nc --arg i "$1" --arg s "$2" --arg r "$3" '{id:$i,source:$s,reported:$r}'; }
record() { list "$@"; loop record 7 "$PRW/list.json"; }
judge() {
  local r=$1
  shift
  list "$(printf '%s\n' "$@" | jq -Rnc --arg r "$r" 'inputs | {id:., result:$r}')"
  loop record 7 "$PRW/list.json"
}
review_end() {
  local how=$1
  shift
  list "$@"
  loop review-end 7 "$how" "$PRW/list.json"
}
review() { loop review-start 7; review_end "$@"; }
change() {
  local f
  for f in "$@"; do printf '# more\n' >> "$PRW/co/$f"; done
}
commit() { change "$@"; co add -- "$@"; co commit -q -m "change $*"; }
note() { loop commit 7 "$(head_sha)" "$@"; }
fix() { commit "$1"; note "${@:2}"; }
push() { co push -q origin feat/x 2>/dev/null; }
name_again() {
  local t
  mapfile -t t < <(rec '.tests_check | arrays[][]')
  [ ${#t[@]} = 0 ] || (loop next 7; loop tests 7 "${t[@]}")
}
ship() { push; green; name_again; }
other_commit() {
  local o=$PRW/other
  rgit -C "$o" fetch -q origin
  rgit -C "$o" checkout -q -B "$1" "origin/$1"
  printf '%s\n' "${3:-# from another machine}" >> "$o/$2"
  rgit -C "$o" commit -q -a -m "other $2"
  rgit -C "$o" push -q origin "$1" 2>/dev/null
  rgit -C "$o" rev-parse HEAD
}
