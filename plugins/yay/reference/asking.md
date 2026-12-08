# yay asking rules

Ask rarely, ask well, show why. These hold for every `/yay:*` skill and for ordinary requests in a yay repo. How work ends and is reported is in `reporting.md`.

**When to ask**

- **Read the request first.** A real question ("is pagination possible here?") gets an answer, not a build. Two readings that would be built differently, or no clear outcome at all ("it feels clunky"), make the reading your first question: ask it before you write or build anything.
- **Look before you ask.** The code, `.yay/config.json`, the artifacts and briefs, `docs/knowledge/`, `yayh lessons` and git history. Never ask what they answer.
- **Only one-way doors.** Ask when a wrong guess is expensive to undo or the choice is the user's. Before deciding there's nothing to ask, look at each place those hide: the reading of the request, what customers see, Free or Pro, stored data (kept, changed, deleted), money, scope and what ships, which design to commit to. Two-way doors (naming, structure, defaults, versions, draft status, the next step) are yours.
- **Can it wait? Then it waits** for the report, the PR or a decision note. It can't wait when the answer changes what you write or build next.
- **Confirm what destroys or leaves the machine:** deleting or overwriting work (the harness wipe, `--force` over hand edits), writes to a live site or database, posting outside (an issue), pushing tags (skills don't push them: they print the command). Pushing a work branch and opening its PR needs no confirmation.

**How to ask**

- **One round of 1–3 questions, early:** one AskUserQuestion after you've looked and before you build, highest impact first. A run asks again only for these: the reading of the request, asked before a picture (the first rule above); a confirmed picture a later skill must change (its `Changed:` lines, once: `preview.md`); a confirmation (above); and `/yay:roadmap` offering briefs once its roadmap is committed (`reference/briefs.md`).
- **A change customers or merchants will see gets a picture instead.** In `/yay:brainstorm`, `/yay:plan` and `/yay:implement` from a requirement, that round is the preview loop (`reference/preview.md`): a picture of the outcome in a plain turn, discussed until the user says it matches. The questions you'd have asked are its ⚠️ assumptions, and the choice of direction is made inside it; nothing is asked apart. It runs once per item, and later skills reuse the confirmed picture. Where it's skipped and you weren't told not to ask (nothing visible, "no preview"), the round above applies (a brainstorm then asks which direction, once). `/yay:design` draws no picture: it asks its hard questions in the round above, with the mockup in each option's `preview`, and its `ready` design is then the picture.
- **Stand alone.** The user may see only the dialog: open with what you found in one line, then ask for a decision. "I read it as X; right?" is the best shape.
- **2–4 real options, your pick first** as "(Recommended)". Every option's description carries its proof from a source checked in this run (`file:line`, an artifact id, a brief, a knowledge doc, a PR or commit, a number with its source). The others say what speaks against them: cost, breakage, conflict.
- **No source, say so:** `judgment: <reason>` or `no data: <what would settle it>`. Never invent a citation, number or quote.
- **Plain words.** No internal id without what it is. One line of proof per option; code or a mockup goes in `preview`.

**After asking, or deciding without asking**

- **Record an answer once** in the artifact it settles, apply it to everything it implies, never ask it again.
- **Always list what you decided, even when you asked nothing**, so it can be overruled: a **Decided** list in your final reply (and the PR or artifact, if any; in a plan it is `## Decisions`), one line per choice (names, where it hooks in, defaults, scope), each with `because <proof>`. An open question that doesn't block becomes a **decision note** (`yayh artifact new backlog "<question>" kind=decision from=<id> default="<what you did>"`), later work a **deferred note** (`kind=deferred`); the next skill on that item picks them up (`yayh backlog open --for=<id>`).
- **Nobody to ask is something you're told, never something you guess.** Told is the user's words ("don't ask", "just do it", "just write it", "use your judgment", "unattended", "nobody's here", "run it overnight") or the skill that called this one saying so. Then take the recommended answers, list them under **Decided** with their proof, and skip what needs a confirmation. Not told: ask the question, or show the picture, in plain text and end the turn there, also in a scripted run (`claude -p`), a sandbox, or with no question tool. A question nobody answers loses nothing, because nothing was written; a guess that nobody was there builds the wrong thing. This one rule holds for questions and for the preview alike. "No preview" is narrower: it skips the picture only, and the round above still applies.

Sources: one-way/two-way doors (Bezos), spec-kit `/clarify` coverage scans, decision memos, and agent studies that rank silent guessing and misread requests as the costliest failures.
