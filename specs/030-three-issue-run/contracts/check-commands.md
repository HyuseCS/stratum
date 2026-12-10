# Contract: run checks

One Bash file, `specs/030-three-issue-run/check`, holds the checks of this run. Run it as `bash specs/030-three-issue-run/check <name> <args>` from the main checkout `/home/hyuse/Desktop/stratum`. It has no `.sh` name, so the CI shellcheck step (`git ls-files -z '*.sh'`, `.github/workflows/ci.yml:47`) does not lint it. Each check prints one `ok <name>` line and exits 0, or prints `FAIL <name>: <reason>` and exits 1. It changes no file.

| Name and args | Passes when | FR, SC |
|---|---|---|
| `owns <task file>` | It prints the `Owns:` paths with the same `awk` line as `scripts/st-worker.sh:329`, one per line. Exit 1 when it prints none. | helper |
| `text <task file> <NNN>` | The file holds each of: `In scope`, `Out of scope`, `/stratum:st-full`, `specs/<NNN>-`, `Test command`, `Gate answers`, `R1.` to `R6.`, `Do not push`, `PR step`. `owns` prints at least one path. Each path has no `*`, `?` or `[`, does not start with `/`, `~` or `./`, has no `..` part, and its folder is `.` or is in `HEAD` (`git cat-file -e HEAD:<folder>`). Exactly one line of the file holds `Owns:`. | FR-001, FR-004, FR-005, FR-009 |
| `disjoint <task file>...` | No path is printed by `owns` for two of the files. | FR-002, SC-001 |
| `goal <file>` | The file has 4000 characters or fewer (`wc -m`), starts with `/goal `, and holds `Needs the user`, `no merge, no push`. | FR-016 |
| `base` | `git status --porcelain -- specs/030-three-issue-run` prints nothing, and `HEAD` holds `specs/030-three-issue-run/plan.md`, `tasks.md`, `check`, `roster.tsv`, `workers/140.md` and `workers/153.md`. `git diff --cached --name-only` prints nothing. | FR-003 |
| `fresh <branch>` | `git rev-parse --verify -q refs/heads/<branch>` fails, `git ls-remote --heads origin <branch>` prints nothing, and `gh pr list --head <branch> --state all --json number -q length` prints `0`. | branch rule |
| `probe <branch> <NNN> <worktree>` | `git log --format=%h main..<branch> -- specs/<NNN>-*/spec.md` prints a commit, and `<worktree>/.stratum/approve/dropped` does not exist. | FR-018 |
| `model <worktree>` | A `.jsonl` file in `~/.claude/projects/<glob>/` holds `"model":"claude-opus-5-5"` and `"output_config":{"effort":"xhigh"}`. `<glob>` is the worktree path with each character that is not a letter or a digit changed to `?`, for example `?home?hyuse?Desktop?stratum?140?140`. Exactly one folder matches. | D150 |
| `branch <branch> <task file> <NNN>` | Each path of `git diff --name-only main...<branch>` is printed by `owns <task file>` or starts with `specs/<NNN>-`. No path starts with `.claude-plugin/`. No path starts with `specs/03` and another number. | FR-008, FR-009, SC-003, US2 scenario 3 |
| `review <branch> <rounds>` | The review record `/home/hyuse/Desktop/stratum/.stratum/advisor/branch/<branch>.md` exists. `scripts/st-advisor.sh:134` writes it in the main checkout, not in the worktree. It has exactly `<rounds>` header lines that match `^## .* \| sha256 [^ ]* \| (APPROVED\|REVISE\|BLOCKED)$` (`scripts/st-advisor.sh:290`). The last header is not `BLOCKED`. Each `- [HIGH]` or `- [CRITICAL]` line of the last block has its location in a line of `tasks.md` that starts with `  - dropped: <location>` (a false finding, with the reason) or `  - fixed: <location> in <sha>`, where `git merge-base --is-ancestor <sha> <branch>` exits 0 (a simplify round after the confirming round). | FR-012, SC-006 |
| `decisions` | `specs/030-three-issue-run/decisions.md` has, for each n from 1 to 8, exactly one line that holds `(#143 item <n>)` and `Your words: "`. | FR-006, SC-004 |
| `board` | Each line of `specs/030-three-issue-run/tasks.md` that starts with `- [` holds `Owner:` and `State:`. A line that starts with `- [x]` holds `State: done`. | FR-010, SC-005 |
| `current <branch>` | `git merge-base --is-ancestor main <branch>` exits 0. | FR-014 |

`board` checks the form of the list, not that each state is true. The orchestrator checks the truth in the same turn as each worker event, against the event (FR-010).
