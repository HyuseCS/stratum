# Quickstart: check the small git guard

Each check here is a gate for the **first release**: the merge of the PR. None is a gate for the build. Run all commands from the root of this checkout.

## 1. Test files

```bash
python3 tests/test_git_guard.py
python3 tests/test_git_rules.py
python3 tests/test_approve_hook.py
python3 tests/test_phase_hook.py
bash tests/test_session_hooks.sh
bash tests/test_st_update.sh
bash tests/test_st_worker.sh
bash tests/test_pr_loop_rules.sh
```

Each one ends green. `wc -l hooks/st-git-guard.py` shows fewer than 300.

## 2. Live run (SC-001, SC-002, US5)

```bash
python3 specs/042-small-git-guard/live.py
```

It makes throwaway repos in a temp folder, with a local folder as remote. Expected last line: `total <n> bad 0`. The control part shows `run` for the commands that the rules stopped. It needs a Claude login and uses your account.

## 3. Replay (SC-003)

```bash
uv run --no-project --with tree-sitter --with tree-sitter-bash python specs/042-small-git-guard/live.py replay <file with the saved commands>
```

The file is a JSON list of command texts. It is private and never goes into the repo. For each command, the replay compares whether the hook finds a `git commit` with whether a real Bash parser (tree-sitter) finds one. Expected for the list of 2026-12-28: `29136 commands, 2338 with a commit, 0 where a Bash parser differs`. A difference is printed, and the exit code is then 1.

## 4. By hand, in a throwaway project

Make a git repo with one commit and with this `.stratum/git-guard.json`: `{"commit": "ask", "reset_hard": "ask", "push": "auto"}`. Start `claude --plugin-dir <this checkout>` in it. The machine needs the Stratum marketplace (`claude plugin marketplace add HyuseCS/stratum`): without it `/stratum:st-update` stops before it looks at the rules.

| Step | Do | See |
|---|---|---|
| 1 | Say hello | Claude tells you that git rules are missing, that `reset_hard` has no effect now, and to run `/stratum:st-update` |
| 2 | Run `/stratum:st-update`, and answer no at its questions | No file changed (`git status`) |
| 3 | Run it again: keep the old value, project file. Answer yes when it asks to change `.stratum/git-guard.json` | `.claude/settings.json` and `.claude/settings.local.json` have the rules, also two for `git reset --hard`. `.stratum/git-guard.json` is `{"commit": "ask"}` |
| 4 | Run it again, answer yes to the update, and `skip` at each other question | Its table has no `git-rules` row and no `git-old` row. No file changed |
| 5 | Start a new session | The line is gone |
| 6 | Ask Claude to run `git add -A` | Refused |
| 7 | Ask Claude to run `git push origin main` | A question. Answer no |
| 8 | Ask Claude to run `for f in *; do echo "$(basename "$f")"; done` | It runs, with no question from Stratum |
| 9 | Ask Claude to change a file, stage it by name and commit it | A question. It shows the staged file, or it says that nothing is staged yet when Claude stages and commits in one command |
| 10 | In a second new repo with no `.stratum/`, run `/stratum:st-init`. Pick "only this machine" for the git rules | It asks where the rules go. `.claude/settings.local.json` then has them |
