---
name: ask
description: Answer a question about a Yay plugin, its code or the work in flight, without changing anything. Use when the user types /yay:ask, says "just answer", "quick question", "don't change anything", "how does X work", "why does X happen", "where is X", "what does this error mean", "is X possible here", "what's the best way to", "should we use A or B", "hỏi chút", "giải thích", or otherwise wants an answer or advice instead of edits. Explains with file:line proof, or compares 2-3 approaches and recommends one. Writes no file.
argument-hint: "<the question, in any words>"
allowed-tools: Read, Grep, Glob, WebSearch, Bash(yayh artifact context *), Bash(yayh artifact list*), Bash(yayh artifact resolve *), Bash(yayh artifact where *), Bash(yayh status*), Bash(yayh next*), Bash(yayh config get *), Bash(yayh fm get *), Bash(yayh brief path *), Bash(yayh backlog open*), Bash(yayh roadmap queue *), Bash(yayh code find *), Bash(yayh code similar *), Bash(yayh lessons list*), Bash(yayh knowledge stale*), Bash(git log*), Bash(git show*), Bash(git diff*), Bash(git blame*), Bash(git status*), Bash(git grep*)
---

# /yay:ask

Arguments: `$ARGUMENTS`

The user wants an **answer**, not a change. Look as far as the question needs, then reply. Don't do the work the question is about, and write nothing: no file, no artifact, no backlog note, no lesson.

**Read-only.** Read and search the code; run commands that only look (`git log`, `git diff`, `git blame`, the `yayh` commands that print: `artifact context|list|where`, `status`, `next`, `config get`, `code find`, `lessons list`); search the web and read docs. Never edit, create or delete a file, install, commit, push, or run anything that changes a site, a database or the repo. When the only way to answer is a run that changes something (a test that writes fixtures, a migration, a wp-env site): give the command and what it would show, and leave the run to the user.

1. **Read the question.** Three kinds, picked from the words and never asked for:
   - **How or why** ("how does…", "why does…", "where is…", "what does this error mean", "is X possible here"): the user wants to understand.
   - **Which way** ("how should we…", "what's the best way to…", "A or B?"): the user wants to decide.
   - **Anything else** (a general or WordPress question, wording, an opinion): a direct answer.
   Two readings whose answers would differ a lot, with nothing to tell which: ask that one question first (`${CLAUDE_PLUGIN_ROOT}/reference/asking.md`), in plain text when there's no question tool. Otherwise take the likelier reading and say it in one line. Never ask what the repo answers.
2. **Look before you answer.** What's written down first, then the code:
   - an id in the question (`R-`, `BS-`, `P-`, `B-`, `UX-`, `BL-<n>`): `yayh artifact context <id>`; "where are we", "what's left": `yayh status`;
   - `docs/knowledge/` (architecture, conventions, integrations, known issues, decisions) and the CLAUDE.md project block; a knowledge line is a lead, so open the code it cites before repeating it, and say so when the two differ;
   - the code path itself: follow the calls and the hooks (`yayh code find <words>`), don't guess from names. For "why did this change": `git log` and `git blame`;
   - WordPress, WooCommerce or library behaviour that depends on the version: check the version the repo requires or has installed, then the official docs, and link the page.
3. **Answer first.** The direct answer in the first line or two, then what supports it. No preamble, no restating the question, and as short as the question allows: a yes/no gets one line and one line of why.
   - **How or why:** the mechanism, as numbered steps when it's a flow, each with its `file:line`; an error by its root cause, not its message. Then the catch, when there is one: an edge case, Free against Pro, block against classic checkout, HPOS.
   - **Which way:** `Recommendation:` the pick and its main reason in one sentence. Then 2–3 real options, the pick first, each with what it is, what speaks for it and what against, and its proof from this repo (`file:line`, an artifact, a knowledge doc). No straw men: when one clearly wins, the others get a line each. Then what decided it here, and the condition under which the pick stops being right. "It depends" only with what it depends on and the pick in each case.
   - **Anything else:** the shape the question calls for (steps as a list, a comparison as a table, an explanation as prose).
4. **Proof.** A claim about the code carries `file:line`; a command's result quotes the line that shows it; a doc is linked. Never invent a path, a function, a hook, an option name or a number. Looked and didn't find it: say where you looked. From memory with nothing to check: `judgment: <reason>`, or `not verified against <version>`.
5. **End.** When the answer points to work, one line `Next: <command> — "<title>"` (`reporting.md`: title and a `why now` line, never an id alone) with the skill that would do it (`/yay:debug "<symptom>"`, `/yay:fix B-<n>`, `/yay:brainstorm "<topic>"`, `/yay:plan <id>`, `/yay:implement "<requirement>"`), and run it only when the user says "go". A question that needs nothing done ends without a `Next:` line.

A request to change something ("fix it", "rename it", "add…") isn't a question: say in one line which skill does it, and stop. The user asked for answers here.
