# yay asking rules

Ask rarely, ask well, show why. These hold for every `/yay:*` skill and for ordinary requests in a yay repo. How work ends and is reported is in `reporting.md`.

**When to ask**
- **Read the request first.** A real question gets an answer, not a build. Two readings that would be built differently, or no clear outcome ("it feels clunky"), make the reading your first question, before you write or build anything.
- **Look before you ask:** the code, `.yay/config.json`, the artifacts and briefs, `docs/knowledge/`, `yayh lessons`, git history.
- **Only one-way doors:** a wrong guess that is expensive to undo, or a choice that is the user's (what customers see, Free or Pro, stored data, money, scope). Naming, structure, defaults and the next step are yours. What can wait for the report, the PR or a decision note waits.
- **Confirm what destroys or leaves the machine:** deleting or overwriting work (the harness wipe, `--force` over hand edits), writes to a live site or database, posting outside (an issue), pushing tags. Pushing a work branch and opening its PR needs no confirmation.

**How to ask**
- **One round of 1–3 questions, early**, in one AskUserQuestion. A customer-visible change gets the preview loop instead (`preview.md`), with the questions as its ⚠️ assumptions. Later rounds only for a confirmed picture that must change, a confirmation, or `/yay:roadmap` offering briefs (`briefs.md`).
- **Stand alone:** open with what you found in one line; "I read it as X; right?" is the best shape. **2–4 real options, your pick first** as "(Recommended)", each with its proof from this run (`file:line`, an artifact id, a brief, a PR or commit, a number with its source), and what speaks against the others. No source: `judgment: <reason>` or `no data: <what would settle it>`; never invent one. Plain words, no internal id without what it is.

**After asking, or deciding without asking**
- **Record an answer once**, in the artifact it settles, and never ask it again.
- **Always list what you decided** under **Decided** in the final reply (and the PR or artifact), one line per choice with `because <proof>`, so it can be overruled. An open question that doesn't block becomes a decision note (`yayh artifact new backlog "<question>" kind=decision from=<id> default="<what you did>"`), later work a `kind=deferred` note.
- **Nobody to ask is something you're told, never something you guess.** Told is the user's words ("don't ask", "just do it", "use your judgment", "unattended", "run it overnight") or the calling skill saying so: then take the recommended answers, list them under **Decided**, and skip what needs a confirmation. Not told: ask, or show the picture, in plain text and end the turn, also in `claude -p`, a sandbox or with no question tool.
