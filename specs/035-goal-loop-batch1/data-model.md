# Data model: 035 goal loop batch 1

No new file, field or format. The rules below change on data that exists today.

## Owns path (task `Owns:` line)

- Source: the backticked paths on the task's `Owns:` line (`owns()` in `scripts/st-worker.sh`).
- Kept rules (FR-008): no glob (`*`, `?`, `[`), not absolute, no leading `~`, no leading `./`, no `..` part.
- Empty and dot parts (new in this feature, same refusal line as the kept rules): no `//` inside the path, no `/./` part. A trailing `/` (a folder path) is accepted, as at base.
- New rule (FR-005): no path part equal to `.git`, `.stratum`, `.claude`, `.githooks` or `.husky`, matched without letter case (G13): `.Claude/x` and `src/.GIT/x` are refused. `.github`, `.gitignore` and `.gitkeep` pass. `edit_ok` in `hooks/st-approve.py` stays exact-case (outside the brief's Owns, for the Open line).
- New rule (FR-006): no parent prefix with mode `120000` in the checked commit, and no parent prefix that is a symlink in the worktree when the worktree exists (`adopt` second check, `followup`).
- Dropped rule (FR-004): the parent folder no longer has to be in the base commit.
- Check order per path: in `chkowns`, kept rules, deny list, commit symlink. Then, where a worktree exists, `chklinks`: worktree symlink. The first rule that fails prints its line.

## Owns file (`<worktree>/.stratum/approve/owns`)

- One path per line. Written by `start --autonomous` and `adopt --autonomous`, added to by `followup`, removed with `.stratum/approve` by `close`.
- New use (FR-007): a worker is live while this file exists (G5). Same path means an exact whole-line match.

## Roster row

- 4 fields kept in `R` per row: name, machine, branch, task. The worktree of a row is the `git worktree list --porcelain` entry whose `branch` is `refs/heads/<branch>`, on that row's machine. No such entry: not live.
- Rows read by the overlap check: machine equal to the new worker's machine (`${m:-local}`), and `local` rows when the new worker is on a saved machine. Rows on a third machine are skipped (known limit, `ponytail:` marker).

## `.stratum/models.json`

- Deny (FR-009): bad JSON, a top level that is not an object, or a problem in the entry whose key is the called agent's name (after `stratum:`). When other keys also have problems, the deny carries them as a `systemMessage` (G14).
- Warn (FR-010): a problem in any other key, an unknown agent name included. The call goes on with the called agent's entry applied.
- `{}`: no output.
