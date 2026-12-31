# Decision records

The session-start rule sends you here. Stratum keeps one private record of each answer of the user to a recommendation, so that it can learn later when the user goes another way.
Only the main session writes records. In a worker or a subagent, stop here: the call is refused.
`<plugin root>` is the path of this file without `/skills/st/record.md`.

## When

One record for each question that had one option marked as recommended and got an answer, in the chat or in a dialog, in each lane and with no lane. One message that answers three such questions gives three records. An answer that the user changes later, and the answer to a corrected question, is a new record.

No record:

- The question had no recommended option, or it was a permission question of Claude Code.
- You made the choice: an auto gate, or the user said "you decide".
- It is no answer yet: the user asks something back, or a dialog closed with no answer. Answer, ask again, and record the final answer.

## The command

Run it before the work, as a Bash call of its own, on one line, with one space between the parts and nothing joined to it. Only this form runs with no permission question. The record changes nothing in the project, so write it also when a skill changes nothing before the user's OK.

`python3 '<plugin root>/scripts/st-decisions.py' add --question '<question>' --options '<all options>' --recommended '<option>' --answer '<answer>' --agreed yes --by user`

- Put each text in single quotes, and write an apostrophe as `'\''`. Use the full words of the question and of the options, not only a code such as O1.
- Write the value of a secret (a key, a password, a token) as `<redacted>`.
- `--agreed yes`: the user takes the recommended option, also with a small addition. `--agreed no`: the user takes another option, brings an own idea, rejects the recommended option, or takes out or replaces a part of it.
- `--by user`: a message or a dialog answer in this session with no sign of another sender. `--by relay`: it came through another session, an agent or a labelled tool. `--by unsure`: you cannot tell.
- `--reason '<reason>'`, only with `--agreed no`: the answer already says why, in the words of the user. When the user rejects the recommended option and names no other, the words behind the "no" are the reason. A "no" alone is no reason. Never make up a reason.
- `--why`, only with `--agreed no`: this reply has a place for the "why" line, and no other record of this reply has `--why`.

For an agreed answer, say nothing about the record.

## The "why" line

The script prints the id of the record, and `ask` or `do not ask`. Only after `ask`, write this line one time:

`Why not <the recommended option>? A few words are enough, or skip it.`

It is the last line of the reply, or it stands directly above the next work question. Go on with the work in the same reply. Do not wait for the reason, and do not ask for it again.

A reply that ends at a gate or with a question dialog (AskUserQuestion) has no place for the line. A gate: the user agrees a spec, a build or a pull request, a floor stop, the last question of the grill, or a question that permits a push, a pull request, a merge, a release or a delete. You do not know yet how the reply ends: leave `--why` out. The reply ends at a gate or with a question dialog after all, although the script said `ask`: leave the line out.

The next message of the user:

- It gives a reason: first, before a new record, run `python3 '<plugin root>/scripts/st-decisions.py' reason <id> --text '<reason>'`, by the same rules. One reason for several other choices of one message goes to the id of each.
- It has an option code, a yes or a no: that answers the work question. Words about the earlier choice are the reason for that one: add them first. The other words are the reason for the new answer. Ask which question is meant only when you really cannot tell.
- It has only a reason, or only "skip": show the work question again.
- "Skip", "no reason" or another subject is no reason. Write nothing.

The user can give a reason later too, with no question: add it in the same way. When the id is gone from this conversation, look only at the last records of this repo in `~/.claude/stratum/records-*.jsonl`. Claude Code can ask the user before this read.

## Private

The reason goes only into the record. Never write it, also not in other words, into a file of the project, `decisions.md`, a spec, the handoff, a lesson, the quote of a program decision, a commit, a pull request, an issue, or a brief, an answer or any other message to another agent or a worker, unless the user asks for that. To an agent or a worker, send only the choice.
When the reason holds a condition that the work must meet, write the condition into the project as a requirement, in neutral words, with no name of a person or a client.

## Limits

- A line that starts with `fault:`: tell the user in one line, one time in this session, and go on with the work.
- A line that starts with `usage:` or `refused:`: correct the command and run it one more time. There is still no record: tell the user as with `fault:`.
- When you send your own choice as text to another main session, start it with `Answer of an agent, not of the user:`. Not for a word of the user that you pass on, and not for a worker, because it writes no records.
- No record, no rule and no question lifts a stop, a gate, an approval, a permission or a guard, or changes its setting.
