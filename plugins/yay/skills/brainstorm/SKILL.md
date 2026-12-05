---
name: brainstorm
description: Explore options for a Yay plugin change before planning. Use when the user says "brainstorm", "explore options", "how should we approach", or starts a roadmap item, backlog idea or unclear fix. Challenges the idea, tries 2-4 directions against the code, throws most away, shows a picture of the outcome and discusses it with you until it matches, then writes docs/brainstorms/ BS-<n> with the chosen direction and why.
argument-hint: "<topic> [--from=R-<n>|BL-<n>|B-<n>] [--quick] [--research]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(open *), Read, Grep, Glob, Write, Edit, AskUserQuestion, WebSearch
---

# /yay:brainstorm

Arguments: `$ARGUMENTS`

Diverge: find the real problem, try really different answers against the code, keep one. The output is one `BS-<n>` file (new, or the brainstorm on the same topic it continues): the direction and why, not tasks; breaking it down is `/yay:plan`'s job. A change customers or merchants will see is shown as a picture and discussed before the file is written (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`). `--quick`: two directions, no questions and no preview. `--research`: also search the web and cite it.

1. **Context.** With `--from=<id>`: `yayh artifact context <id>`. Its acceptance and brief (rules, out of scope, done when) bind every direction; a bug starts from its root cause. A brainstorm on the same topic already there (`yayh artifact list brainstorm`): offer to continue it. Then read the knowledge docs and the code the topic touches. Old data, options and every edition must keep working.
2. **Draft, write nothing yet.** 2-4 really different directions checked against real files and hooks, the one you'd build (size S/M/L, why, what would change your mind), the rest with one line each, the risks of the problem itself. Open points don't get a question round of their own: they go into the picture as ⚠️ assumptions. Only two readings that would be built differently, with nothing to tell which, are asked first (`${CLAUDE_PLUGIN_ROOT}/reference/asking.md`): one question, in plain text when there's no question tool, then stop until the answer comes.
3. **Picture.** Does the preview run (`preview.md`, When it runs)? Then run its loop on the direction you'd build, with the others under it as Other directions: the picture, the HTML mockup when layout is the question, the plain turn, until the user says it matches, picks another direction, or says "leave it open" or "stop". Nothing is written before that.
   **Skipped** (`--quick`, nothing visible, the user said so, or you were told nobody will answer): go to step 4. When the directions still differ in a way only the user can weigh and someone's there to ask, one AskUserQuestion to pick: your direction first "(Recommended)", the strongest discarded ones, each with its proof (`asking.md`). "Don't ask", "just write it", `--quick`, nobody to ask, or no answer: nobody picked, so it stays `open` with your direction as the recommendation.
4. **Write it.** `yayh artifact new brainstorm "<title>" from=<id>` prints the path; fill in the template. A confirmed picture goes in `## Picture`, then `yayh fm set <file> picture "confirmed <today>"` (and `mockup`, renaming the HTML to `<BS-n>-picture.html`); a skipped one: `picture "skipped <reason>"` and no section. Keep a screenshot as `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Screenshots) says. `decided` only when the user confirmed the picture or picked a direction: then `yayh artifact decide <BS-n> "<name>"`. A skipped preview with no pick, or "leave it open": never run `decide`; it stays `open` (the report says which direction you recommend, and `/yay:plan --from=BS-<n>` settles it). Run `yayh brainstorm check <BS-n>` and fix what it reports.
5. **Report.** The file, the decision (or open), the picture line (`preview.md`, After it's confirmed), the open questions, and the **Next** line (`reporting.md`), usually `/yay:plan --from=BS-<n>`.

Inside `/yay:implement`, skip step 3 and the report: it runs the picture in its own round (`${CLAUDE_PLUGIN_ROOT}/reference/implement-unplanned.md`).
