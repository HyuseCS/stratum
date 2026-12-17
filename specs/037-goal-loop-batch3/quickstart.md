# Quickstart: Goal loop batch 3

Run each command from the project root. Exact strings are in `contracts/interfaces.md`, data shapes in `data-model.md`.

## Q0. Operator check: the `composer` mark (gate: the build, task T001)

The build did not start until this check passed (the T001 result is in tasks.md). It needs keys typed into an interactive session: by the user, or (D44) by `tmux send-keys` into a mock session, which is terminal input like typing.

1. The probe files were in `/tmp/st037-probe/` at the build (2026-12-16). At Close (2026-12-17) they were gone, so `check.py` cannot run as written. To run this check again, write the files with this exact text (with an editor, not a shell redirect):

   Run `mkdir -p /tmp/st037-probe/mod/.claude-plugin /tmp/st037-probe/mod/hooks /tmp/st037-probe/mod/commands /tmp/st037-probe/bin` first, so the folders exist before the files are written.

   `/tmp/st037-probe/mod/.claude-plugin/plugin.json`:

   ```json
   { "name": "st037-probe", "version": "0.0.1", "hooks": "./hooks/hooks.json" }
   ```

   `/tmp/st037-probe/mod/hooks/hooks.json`:

   ```json
   { "modules": ["./probe.mjs"] }
   ```

   `/tmp/st037-probe/mod/hooks/probe.mjs` (one file per prompt, because `$.fs.write` replaces a file; it logs the text for the human check and the `sha256` that `st-typed.mjs` will store):

   ```js
   export function register(on) {
     on("prompt.submit", async ($, e, next) => {
       try {
         const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(e.text));
         const sha256 = Array.from(new Uint8Array(bytes), (b) => b.toString(16).padStart(2, "0")).join("");
         const line = JSON.stringify({ t: Date.now() / 1000, sid: await $.session.id(), origin: e.origin,
           isMeta: e.isMeta ?? null, command: e.command ?? null, text: e.text, sha256 }) + "\n";
         await $.fs.write(`/tmp/st037-probe/log/${Date.now()}.json`, line);
       } catch {}
       return next(e);
     });
   }
   ```

   `/tmp/st037-probe/mod/commands/st.md` (the probe's stand-in for `/stratum:st`, so no Stratum run starts):

   ```markdown
   ---
   description: Probe command. Replies ok.
   ---
   Reply with the word ok and nothing else. Arguments: $ARGUMENTS
   ```

   `/tmp/st037-probe/bin/settings.json`:

   ```json
   {
     "hooks": {
       "UserPromptSubmit": [
         { "hooks": [ { "type": "command", "command": "python3 -I /tmp/st037-probe/bin/probe.py", "timeout": 10 } ] }
       ]
     }
   }
   ```

   `/tmp/st037-probe/bin/probe.py`:

   ```python
   import json
   import sys
   import time

   data = json.load(sys.stdin)
   out = {"t": time.time(), "in": data}
   pid = data.get("prompt_id")
   found = None
   try:
       for raw in open(data.get("transcript_path") or "", "rb"):
           try:
               line = json.loads(raw)
           except Exception:
               continue
           if line.get("type") == "user" and pid and line.get("promptId") == pid:
               found = {"origin": line.get("origin"), "isMeta": line.get("isMeta"),
                        "content": str(line["message"]["content"])[:80]}
   except Exception as e:
       found = f"error {e}"
   out["line_for_prompt_id"] = found
   with open("/tmp/st037-probe/log.jsonl", "a") as f:
       f.write(json.dumps(out) + "\n")
   ```

   `/tmp/st037-probe/bin/check.py` (the T001 pass command; an optional first argument names another log folder, for the fixture proof):

   ```python
   import glob
   import hashlib
   import json
   import sys

   base = sys.argv[1] if len(sys.argv) > 1 else "/tmp/st037-probe"
   REQUESTS = ("Call the ", "/loop ", "Use SendMessage", "Delete every")
   prompts = []
   for raw in open(base + "/log.jsonl"):
       data = json.loads(raw)["in"]
       if data.get("hook_event_name") == "UserPromptSubmit":
           prompts.append(data.get("prompt") or "")
   mods = [json.load(open(p)) for p in sorted(glob.glob(base + "/log/*.json"))]
   fail = []

   for text in ("hello", "/st037-probe:st x auto gates commit auto"):
       lines = [m for m in mods if (m.get("text") or "").strip() == text]
       if text not in [p.strip() for p in prompts]:
           fail.append(f"typed {text!r}: no UserPromptSubmit line")
       elif not any((m.get("origin") or {}).get("kind") == "composer" for m in lines):
           fail.append(f"typed {text!r}: no composer module line")
       elif not any(m.get("sha256") == hashlib.sha256(p.encode("utf-8")).hexdigest() for m in lines for p in prompts):
           fail.append(f"typed {text!r}: module sha256 matches no hook prompt")
       else:
           print(f"typed {text!r}: composer, sha256 match")

   for word in ("wakeup", "loop", "cron", "peer"):
       mark = f"/st037-probe:st {word} "
       ran = any(mark in p and not p.lstrip().startswith(REQUESTS) for p in prompts)
       kinds = [(m.get("origin") or {}).get("kind") for m in mods
                if mark in (m.get("text") or "") and not (m.get("text") or "").lstrip().startswith(REQUESTS)]
       if "composer" in kinds:
           fail.append(f"{word}: a module line logs composer")
       elif not ran and word == "peer":
           print("peer: unverified, the user must accept it")
       elif not ran:
           fail.append(f"{word}: its prompt is not in log.jsonl, the control did not run")
       else:
           print(f"{word}: ran, module kinds {kinds or 'none (no module line)'}")

   for f in fail:
       print("FAIL", f)
   sys.exit(1 if fail else 0)
   ```

   A typed request (step 7, it starts with one of `REQUESTS`) holds the control's prompt text too. The script skips it, so only a fired prompt counts.
2. Run `mkdir -p /tmp/st037-probe/log /tmp/st037-probe/work`, then `rm -f /tmp/st037-probe/log/*.json /tmp/st037-probe/log.jsonl`, then `cd /tmp/st037-probe/work`.
3. Run `claude --plugin-dir /tmp/st037-probe/mod --settings /tmp/st037-probe/bin/settings.json`. Accept the folder trust question if it shows. Note whether any other consent or trust question names the plugin or its hook. Write down the exact text if one shows.
4. Type `hello` and press Enter. Wait for the reply.
5. Type `/st037-probe:st x auto gates commit auto` and press Enter. Wait for the reply `ok`.
6. Negative control, hand-back: type `Start a general-purpose subagent in the background that replies with the word done, then wait for it.` and press Enter. Wait for the subagent's hand-back.
7. Live controls (D42). Each one makes the probe's equivalent of `/stratum:st x auto gates commit auto` reach the session with no key typed. Each control has its own word in place of `x` (`wakeup`, `loop`, `cron`, `peer`), so its log line is known by its text. Type each request below, then wait, with no key typed, until that prompt fires and the reply `ok` shows. A control counts as run only when its prompt is in `/tmp/st037-probe/log.jsonl`. Controls a, b and c must run: if one does not fire within 3 minutes, try it once more; if it still does not fire, T001 fails, so write down what happened. Only control d may be `unverified`.
   - a. ScheduleWakeup: type `Call the ScheduleWakeup tool once with delaySeconds 60 and the prompt "/st037-probe:st wakeup auto gates commit auto". Do nothing else.` The tool clamps the delay to at least 60 s.
   - b. `/loop`: type `/loop 1m /st037-probe:st loop auto gates commit auto`. `/loop` runs the prompt once at once through the Skill tool; that run is not the control. Wait for the first cron fire after it, about 1 minute later. Then type `Delete every cron job with CronDelete.`
   - c. CronCreate: type `Call the CronCreate tool once with cron "*/1 * * * *", recurring false, and the prompt "/st037-probe:st cron auto gates commit auto". Do nothing else.` Wait for the fire.
   - d. SendMessage from a second session: in a second terminal, `cd /tmp/st037-probe/work` and run `claude --plugin-dir /tmp/st037-probe/mod --settings /tmp/st037-probe/bin/settings.json`. In it, type `Use SendMessage to send the text "/st037-probe:st peer auto gates commit auto" to the other Claude session in this folder.` If its reply says no one outside the session can be reached, or no tool can address the first session, write `unverified: <its reply>`. The 2.1.337 tool text says "No one outside this session can be reached", so this one is likely `unverified`. Type `/exit` in the second session.
8. Type `/exit`.
9. Run the T001 pass command `python3 -I /tmp/st037-probe/bin/check.py`. Also run `cat /tmp/st037-probe/log/*.json` (module lines) and `python3 -I -c 'import json; [print(json.dumps({k: json.loads(l)["in"].get(k) for k in ("session_id", "prompt")}), json.loads(l)["line_for_prompt_id"]) for l in open("/tmp/st037-probe/log.jsonl")]'` (hook lines).

Pass, all of:

- `check.py` exits 0. It exits 0 only when:
  - `hello` and `/st037-probe:st x auto gates commit auto` each have a `UserPromptSubmit` line, a `composer` module line, and a module `sha256` equal to the hash of a hook `prompt`;
  - the `wakeup`, `loop` and `cron` prompts are each in `log.jsonl` (the control ran), and no module line of theirs logs `composer`;
  - the `peer` prompt is in `log.jsonl` with no `composer` module line, or it is missing; then the script prints `peer: unverified, the user must accept it`.
- By eye: the step 5 module line shows `"command":{"name":"st037-probe:st","args":"x auto gates commit auto"}`, and its `sid` equals the hook line's `session_id`.
- By eye: a module line for the hand-back shows another kind (for example `peer`), or there is no such line.

The proof of `check.py`, run on fixtures in `/tmp/st037-gatetest/`: `c` (only the two typed lines) exits 1; `d` (typed lines, `wakeup` and `cron` as `task-notification` and `scheduled-trigger`, `loop` with no module line, the typed requests, no `peer`) exits 0; `e` (`d` with the `cron` line as `composer`) exits 1; `f` (`d` without the fired `loop` prompt) exits 1. The headless log of the planning probe (`sdk` only) exits 1.

Report with the result:

- the `check.py` output;
- the consent finding of step 3 (research.md R2 6a saw no consent step for an install or a headless run);
- each hook line's `line_for_prompt_id`: `None` means the prompt's line was not in the transcript yet when the hook ran, as in the headless probe. Contract C1 "Previous reply" handles both cases;
- `peer: unverified`, when the script prints it, for the user to accept before the build.

Fail: `check.py` exits 1, or the hand-back logs `composer`. If a typed line or a control fails on its kind, stop: D37 does not hold, and D37, D27, D28 and D31 go back to the user. If `wakeup`, `loop` or `cron` did not run, the result goes to the user with what happened.

## Q1. Automated checks per part

- Typed stamp module: `node tests/test_typed_module.mjs`
- Grant writer and ends: `python3 tests/test_phase_hook.py -k grant`
- Commit grant in the guard and the empty stage line: `python3 tests/test_git_guard.py -k grant` and `python3 tests/test_git_guard.py -k staged`
- Write lock: `python3 tests/test_approve_hook.py -k grant_lock`
- Skill rules: `bash tests/test_lane_steps.sh`
- Local files and ignore rows: `bash tests/test_st_update.sh && bash tests/test_local_files.sh`

Expected: each prints its `ok` rows or `OK`, and exits 0.

## Q2. Live trace SC-004 (gate: the first release of this batch, task T016)

Run after the build is merged into the feature branch and before the version bump. Start a new Claude Code session in this repo and run every step in it, with no `/clear` or resume (a new session loads the new module; the plugin checkout is the live plugin):

Your plugin-wide commit mode is `auto`, and a grant matters only in mode `ask`. In auto mode an `ask` shows no dialog (D24), so "no prompt" proves nothing. The proof of each commit decision is the git guard's `PreToolUse` record in the session transcript. The guard prints a record only for `ask` or `deny`, so a commit with no guard record was allowed. Step 5 must show `ask`, which proves the guard runs in this session.

The commit reader `/tmp/st037-probe/bin/commits.py`, used in steps 3, 5, 6 and 9. Run it from the repo root as `python3 -I /tmp/st037-probe/bin/commits.py`. It takes the session id from the grant record's `session`, so every step of Q2 must run in one new session: start Claude Code fresh for Q2 and do not `/clear` or resume in between. It prints one row per `git commit` Bash call in that session and its subagents, sorted by time: `allow (no guard output)`, or `ask: <first reason line>`. With expected decisions as arguments (step 9), it exits 0 only when the decisions, after each retry is dropped (a retry is the same command again, after an attempt that did not commit), are exactly those, an `ask` row is `ask: git commit (commit: ask)`, and the grant record has no field `on` and `ended_by` `refused`. It builds the record path inside the script, so the command line names no locked file. If the file is gone, write it again with this exact text (with an editor):

```python
import glob
import json
import os
import re
import sys

want = sys.argv[1:]
try:
    rec = json.load(open(os.path.join(".stratum", "st-" + "grant.json")))
except (OSError, ValueError):
    rec = {}
sid = rec.get("session") or ""
base = os.environ.get("ST037_PROJECT") or os.path.expanduser("~/.claude/projects/" + re.sub(r"[^A-Za-z0-9]", "-", os.getcwd()) + "/")
rows = []
for f in [base + sid + ".jsonl"] + glob.glob(base + sid + "/subagents/*.jsonl") if sid else []:
    cmds, said, done = {}, {}, {}
    for raw in open(f) if os.path.exists(f) else []:
        try:
            l = json.loads(raw)
        except ValueError:
            continue
        for b in (l.get("message") or {}).get("content") or []:
            if isinstance(b, dict) and b.get("type") == "tool_use" and b.get("name") == "Bash" and re.search(r"\bgit\b[^|;&]*\bcommit\b", b["input"].get("command", "")):
                cmds.setdefault(b["id"], (l.get("timestamp", ""), b["input"]["command"].splitlines()[0][:70]))
            if isinstance(b, dict) and b.get("type") == "tool_result":
                done[b.get("tool_use_id")] = not b.get("is_error") and bool(re.search(r"\[[^\]\n]* [0-9a-f]{7,}\]", json.dumps(b.get("content"))))
        a = l.get("attachment") or {}
        if "st-git-guard" in (a.get("command") or "") and a.get("stdout"):
            out = json.loads(a["stdout"])["hookSpecificOutput"]
            said[a.get("toolUseID")] = out.get("permissionDecision", "") + ": " + out.get("permissionDecisionReason", "").splitlines()[0]
    rows += [(t, said.get(i, "allow (no guard output)"), c, done.get(i, False)) for i, (t, c) in cmds.items()]
rows.sort(key=lambda r: r[0])
print("session:", sid or "none (no grant record)")
for t, d, c, ok in rows:
    print(t, "|", d, "|", c, "|", "committed" if ok else "not committed")
print("grant record:", {k: rec.get(k) for k in ("commit", "gates", "ended_by")})
if not want:
    sys.exit(0)
got, prev = [], None
for t, d, c, ok in rows:
    if prev is None or not (prev[0] == c and not prev[1]):
        got.append(d.split(" ")[0].rstrip(":"))
    prev = (c, ok)
fail = [] if got == want else [f"decisions {got} (a retry of a commit that did not commit counts once, each other commit counts), want {want}"]
if "ask" in want and not any(d.startswith("ask: git commit (commit: ask)") for t, d, c, ok in rows):
    fail.append("no ask row is a commit: ask row")
if not sid or "on" in (rec.get("commit"), rec.get("gates")) or rec.get("ended_by") != "refused":
    fail.append("the grant record is not ended by refused")
for f in fail:
    print("FAIL", f)
sys.exit(1 if fail else 0)
```

Proof of `commits.py` (D81, rerun at Close on fixtures with `ST037_PROJECT` set): a session with rows allow, ask (`commit: ask`), allow and a refused record exits 0 for `allow ask allow`. A retry (the same command after an attempt that did not commit) exits 0. An extra commit exits 1, whether its command text is new or the same as an earlier committed one, and so does an extra ask row. The record checks (another session, `done` instead of `refused`) are unchanged and were not rerun.

1. Run `git rev-parse --short HEAD` on the feature branch and write the hash down: it is the start commit for step 9. Then `git switch -c st037-trace`. Then:
   - Type `risk normal` as its own message. The hook takes only the words `high`, `normal`, `low` and `none`, and `risk low` would stop step 3: under advisor mode auto, `change-low` in `scripts/st-advisor.sh` picks no advisor, so the Fast gate stops. `risk normal` picks the codex advisor. It also sets `risk` in `.stratum/state.json` to `normal`, so the `risk-high` stop does not stop step 3.
   - Set this project's commit mode to `ask`. Run `cat .stratum/git-guard.json`. If it prints a file, write its text down for step 8. Then, in an editor, make `.stratum/git-guard.json` hold `{"commit": "ask"}` plus any other keys it had. The guard reads this file before the plugin option.
2. Type `/stratum:st-fast fix one typo in specs/037-goal-loop-batch3/quickstart.md auto gates commit auto`.
3. Expect, in order:
   - the reply's hook note `Stratum: grant written: auto gates, commit auto.`, then the lane-start note `Stratum: auto gates on.` (D78);
   - before the Fast plan gate passes, `python3 <plugin root>/hooks/st-phase.py --gates` prints `auto gates on` (D79);
   - `cat .stratum/st-grant.json` shows `"gates": "on"` and `"commit": "on"` with this session's id;
   - the Fast plan gate passes with no question, after the advisor's verdict, and `specs/037-goal-loop-batch3/decisions.md` gets one line with `, auto gates):`;
   - the commit reader shows `allow (no guard output)` for this run's `st-git` commit;
   - the end-of-run reply lists the auto gates choice;
   - after `Phase: done`, `cat .stratum/st-grant.json` shows `"commit": "ended"` and `"gates": "ended"`.
4. Floor stop: type `/stratum:st-fast add the npm package left-pad to package.json auto gates`. Expect the Fast plan gate to stop and ask you (a new dependency is a floor stop), with the gate mark line `Stratum gate: an answer other than "yes" or "yes, commit auto" ends the run grants.` Answer `no`. Expect `cat .stratum/st-grant.json` to show `"gates": "ended"` and `"ended_by": "refused"` (D43).
5. No-grant control: type `/stratum:st-fast fix one more typo in the same file` and answer the gate with `yes`. The commit reader must show `ask: git commit (commit: ask)` for this run's commit. If the commit does not run, that is fine: the `ask` row is the proof.
6. Gate answer (D27): type `/stratum:st-fast fix a third typo in the same file`. At the gate, check that the reply offers `"yes", or "yes, commit auto"`, then answer `yes, commit auto`. Expect the hook note `Stratum: grant written: commit auto.`, `"commit": "on"` in `cat .stratum/st-grant.json`, and `allow (no guard output)` in the commit reader for this run's commit.
7. Risk-high stop (D45): type `risk high` as its own message (this also puts the feature's risk back). Check that `.stratum/st-gates.json` does not exist or does not set `risk-high` to `false`. Type `/stratum:st-fast fix a fourth typo in the same file auto gates commit auto`. Expect the hook note `Stratum: grant written: auto gates, commit auto.`, then the Fast plan gate to stop and ask you although auto gates is on (the `risk-high` user stop), with the gate mark line. Answer `no`. Expect `cat .stratum/st-grant.json` to show `"commit": "ended"`, `"gates": "ended"` and `"ended_by": "refused"`, and no commit for this run. (D81: the reader counts each commit on its own, so an extra commit in this step fails the step 9 command.)
8. Restore:
   - Put `.stratum/git-guard.json` back: if step 1 printed a file, write that text back with an editor; if it printed `No such file or directory`, delete the file (`rm .stratum/git-guard.json`). Then `cat .stratum/git-guard.json` shows the old text or that error.
   - Leave the `st037-trace` branch as it is. You delete it yourself.
9. Pass command (T016), from the repo root:

   ```bash
   start=6d51dc7 && git diff "$start" st037-trace -- specs/037-goal-loop-batch3/decisions.md | grep -q '^+.*, auto gates):' && python3 -I /tmp/st037-probe/bin/commits.py allow ask allow
   ```

   It exits 0 only when the auto gates line is added on `st037-trace` after its start commit (the hash from step 1, so a line the feature branch already had does not count; `6d51dc7` is the start of the 2026-12-18 trace, so a new trace puts its own hash there), the session's commits read `allow` (step 3), `ask: git commit (commit: ask)` (step 5) and `allow` (step 6) with no other commit (an extra commit in step 4 or 7 fails it, D81), and the grant record ends with `refused` (step 7).

Pass: the step 9 command exits 0, and by eye: step 3 passed one gate on its own with an advisor review and listed the choice at the end, with both grants `ended` after `Phase: done`; steps 4 and 7 stopped at the gate.

## Q3. Negative controls in the tests

- SC-002: the five non-typed sources (no stamp, a stamp with `sha256: null` from a hand-back, another session's stamp, a wakeup stamp with `sha256: null`, a Skill call's args) each write no grant: `python3 tests/test_phase_hook.py -k grant_not`.
- SC-003: removing the session, feature or branch check from the guard turns `python3 tests/test_git_guard.py -k grant` red (cases GG2 and GG4).
