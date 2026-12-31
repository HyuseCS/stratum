# Decisions: 043-decision-records

Source: issue #198. S1 to S8, P1 to P4 and A1 to A17 are the codes of that issue.

## Decided by the user (2026-12-31)

- D1: Only phase P1 of issue #198 is built: S1 (capture), S2 (why) and S6 (limits), with A1, A2, A3, A14 and A15. Rejected: the later phases in the same feature.
- D2 (Q1 of the issue): O1. The records are private files under `~/.claude`, one record file for each machine. Recommended: O1. Rejected: O2 (the user's notes vault).
- D3 (Q3 of the issue): Release, access, secrets and money always wait for the user. This is fixed for everyone, not a setting.
- D4: The asking stops at 30 working days, 60 reasons or 10 skips in a row, whichever comes first. The three numbers are defaults of a user setting, and the asking can be off.
- D5: The count is for the person, not for each repo.
- D6: An agreed answer is recorded too, with no question.
- D7: The 44 old cases are not loaded.
- D8: Tests never write into the real `~/.claude`.
- D9: No tracked file has a quote of the user, a client name or a private path.
- D10: The session decides technical questions itself and shows them with the spec. No code before the user agrees the spec.

## Decided by the session, not by the user

The user can undo each one. "Measured" means a run on Claude Code 2.1.358 on 2026-12-31.

- D11: A small script writes the record and does the counting. The session calls it, and the script answers if the session may ask "why". The cost: Claude Code shows the call as a tool row on the screen, also for an agreed answer. Rejected: a hook that reads a record line from the reply, because the hook runs only after the reply is done, too late to say if the session may ask. Also rejected: a tool of the plugin module, because that interface is early access, and a change there would stop all recording.
- D12: The record command causes no permission question. A Stratum hook allows only this command, only in the main session, and nothing that is joined to it. Measured: in Manual mode the command is refused without the hook and runs with it; in auto mode it runs both ways. Rejected: an allow rule that each user adds, because the installed path has the version in it and the rule stops working at each update.
- D13: The private folder is `~/.claude/stratum`, also when Claude Code runs with another config folder. One person can use more than one config folder, and the count is for the person (D5). Tests and live checks give the script another home folder (D37). Rejected: the config folder of the session.
- D14: The private folder has its own ignore file, so git never takes it when `~/.claude` is in a git repo. A file sync still carries it to the second machine.
- D15: The setting is a file in the private folder, and `/stratum:st-model why` shows and changes it. Rejected: a plugin option, because a script that the session runs cannot see it, and because it would not be the same on both machines.
- D16: The session asks on 30 working days. On day 31 it does not ask, because then 30 earlier days have a record of the user. Days also count while the asking is off or stopped.
- D17: A skip is a "why" question with no reason after it. There is no skip command. Only a reason ends a row of skips.
- D18: Only answers with the mark `user` are asked about and counted for the three limits. `relay` and `unsure` are only recorded.
- D19: An answer goes the other way when it takes another option, brings an own idea, rejects the recommended option, or takes out or replaces a part of it. The recommended option with a small addition is an agreed answer. The record says which of the two it was.
- D20: When the answer already holds the reason, the session records it and does not ask. It counts as a reason given.
- D21: One reply has at most one "why" line. When one message has several overrides, only one of them is asked about. The others count as not asked.
- D22: The "why" line stands at the end of the reply or directly above the next work question. It is left out when the reply ends at a gate or a question dialog, because a few words typed at a gate can end the run grants or can be read as the approval, and a dialog has no place for the reason. A record counts as asked only when the line is written, so a question that never came is no skip. The cost: some reasons are not asked for. Known limit: when a gate comes later with no message of the user in between, a reason typed there still ends the run grants, and the user can give them again.
- D23: The reason goes only into the record, also not in other words into a file of the project, a commit, a pull request, an issue or a brief, unless the user asks for that. The quote in a program decision holds only the choice. When the reason also holds a condition that the work must meet, the condition goes into the project as a requirement, in neutral words.
- D24: The session decides who answered from what it can see. An agent that answers in another session must label its answer. Keys that a tool sends with no label still look like the user's own (known limit, D38 of spec 037). This is less than the issue asks: there, such an answer must never become a record of the user.
- D25: A setting file that cannot be read turns the asking off until it is repaired, and the session says so. The record is still written. Rejected: the defaults, because a person who turned the asking off would be asked again.
- D26: The session start text has one short sentence that names a file with the details. Rejected: all details in the start text, because only its first 2,000 characters are sure to arrive when the handoff is long.
- D27: The new floor words also hold when the user turned the `risk-high` stop off. That is the effect of D3.
- D28: The review prompt and the read list for Codex name the private folder as not allowed, because Codex is another company's service.
- D29: A session that starts in a subfolder of a project gets no capture sentence. It gets none of the other Stratum reply rules today either.
- D30: When the user changes an answer later, or when the session corrects its recommendation and asks again, that is a new answer with its own record. The old record stays. Nothing links the two yet.
- D31 (Plan): The hook also allows the main session to read one file, the rule file of this feature in the plugin. Measured: in Manual mode a session cannot read a plugin file without a permission question, and with the hook it can. Without this, the first record of each session would cause a question, also for an agreed answer, against FR-006. Rejected: the whole rule in the session start text (D26).
- D32 (Inspect): FR-007 has one exception that was not in the agreed spec. A late reason for a record whose ID is gone from the conversation (after a compaction) needs a look into the record files, and Claude Code can ask before that in Manual mode. The session looks only at the last records of the same repo. Rejected: such a reason is lost.
- D33 (Inspect): The start text also says that an agent labels its own answer in another main session, because a session that only answers others never reads the rule file.
- D34 (Build): For the record command, only the marks `.stratum/worker` and `.stratum/approve` make a worker, not a branch name that starts with `worker-`. A user can name a branch like that, and then each record was refused. Rejected: the older test with the branch name, which the other locks keep.
- D35 (Build): The worker skill sends only the choice of the user, in a follow-up task and to the monitor. A program decision names the recommended option too, as the decision of a feature does. Rejected: the words of the user, because they can hold the reason (FR-020).
- D36 (Build): A `.gitignore` of the private folder that is a link is a fault. Git does not follow such a link, so the records could get into a project. Rejected: only a look at its content.
- D37 (Build): The script has no variable and no flag for the place of the records. An earlier variable for tests could come from the settings file of a project, and then the private records would land inside the project. Tests set their own `HOME`, and the live check gives the Bash calls of a session their own `HOME` with an env file of Claude Code. Rejected: the variable with a check of the folder, because two versions of that check still had a way into a project. Also rejected: the home folder of the user database in place of `HOME`, because then a test with a mistake would write into the real records, and a project that sets `HOME` controls Python before this script starts.
- D38 (Build): Two sessions that answer at the same moment can both ask at the last place of a limit, so one question too many can come. This is a known limit. Rejected: a lock file, because one question more does no harm.
- D39 (PR review): The private folder itself must not be a link. The script would change another folder: put a `.gitignore` in it, change its mode and write the records there. Rejected: follow the link, for a person who keeps the folder elsewhere. That person can link `~/.claude`, or let a file sync carry the folder.
