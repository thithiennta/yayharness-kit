---
name: issue
description: Turn an urgent, off-roadmap request for a Yay plugin into a clear GitHub issue. Use when the user says "create an issue", "open an issue", "file this on GitHub", "tạo issue", "đưa lên issue", or has a task that must be done now and isn't on the roadmap. Reads the code to ground it, asks 1-3 questions so it doesn't go the wrong way, shows the draft, and on OK posts it in English with gh and records a backlog note (BL-n) linked to it.
argument-hint: "<the request, in any words or language> [--type=bug|feature|change|chore] [--label=<name>] [--assignee=<login>|@me] [--yes]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(gh *), Read, Grep, Glob, Write, Edit, AskUserQuestion
---

# /yay:issue

Arguments: `$ARGUMENTS`

Some work can't wait for the roadmap. Turn the user's request into one issue a developer can pick up and build **without coming back to ask**: what's wrong or wanted, why now, what's in and out, and how we know it's done. Writes no product code. Asking rules: `${CLAUDE_PLUGIN_ROOT}/reference/asking.md`. The issue is **always in English**, whatever language the request is in.

| Option | Effect |
|---|---|
| `<request>` | What the user wants, in their words. Pasted tickets, chat and screenshots count. |
| `--type=<t>` | `bug` (something that worked or should work is broken), `feature` (new), `change` (existing behaviour changed), `chore` (no user-visible change). Default: read it from the request. |
| `--label=<name>` | Extra label; repeatable. Only labels that exist in the repo (`gh label list`) are used; never create one. |
| `--assignee=<login>` | Assign it (`@me` for the user). Default: nobody. |
| `--yes` | Post without showing the draft first. |

1. **Read the request.** Pull out what's already said: the type, the area (admin screen, product page, cart, checkout, email, REST, block), who notices (merchant, shopper, support), the edition (Free/Pro, `yayh config get editions`), why it's urgent (a customer, a deadline, a broken release), and for a bug the steps, what happens and what should happen. Keep the user's exact words for anything you'll quote.
2. **Ground it.** Before asking anything, find out what the repo can tell you:
   - The project block and the area's `docs/knowledge/` doc; then the code: `yayh code find <verb> <noun>` and Grep for the screen text, setting or hook the user named. Note 1–5 `file:line` places the work most likely touches, and how the code behaves today.
   - **Already tracked?** `gh issue list --state open --search "<2-4 key words>"`, the roadmap (`grep -rn -i "<key word>" docs/roadmap* docs/briefs`), open backlog notes (`yayh artifact list backlog`) and bugs (`yayh artifact list bug`). An open issue for the same thing: stop, give its link, and offer to add the new details as a comment (`gh issue comment`). A roadmap item or bug for it: say so and ask in step 3 whether this is still a separate issue.
   - `gh` missing or not logged in, or no GitHub `origin`: carry on; step 6 prints the command instead.
3. **Ask, once.** One AskUserQuestion, **1–3 questions, always at least one**: the point of this skill is not to go the wrong way. Pick the ones whose answer changes what gets built:
   - **Your reading first.** Restate the request as you understood it, grounded in what the code does now ("The coupon field is hidden on the block checkout because … — make it show there like on the classic one?"), with the recommended reading first and 1–2 other readings that would be built differently.
   - Then what's still open, in this order: **done when** (the expected behaviour or result, when the request doesn't say), **scope** (which editions, screens, block vs classic checkout, existing data), **urgency** (when it must ship, when the request implies a deadline it doesn't name).
   - Never ask what the code, the config or the request already answers. Each question has a recommended option first, marked "(Recommended)", and every option carries its proof (`file:line`, a ticket, a doc) or `judgment:` (asking.md).
4. **Draft it.** Write `.yay/runs/issue-<YYYY-MM-DD>-<slug>.md` (gitignored), English, in this shape:
   - **Title:** `<type>: <the outcome in plain words>`, under 70 characters ("bug: coupon field missing on block checkout", "feature: export gift messages to CSV").
   - **Body** sections, in order, leaving out a section that would be empty:
     - `## Summary`: 1–2 sentences: what and for whom.
     - `## Why now`: why this skips the roadmap (the customer, the deadline, the release it broke). Only what the user said.
     - Bug: `## Steps to reproduce`, `## Actual`, `## Expected`, `## Environment` (edition, version, WP/WC/PHP, theme, block or classic checkout, as far as known). Feature, change or chore: `## What to build`, the behaviour from the user's side.
     - `## Scope`: **In** and **Out** bullets, so nobody builds more or less than asked.
     - `## Acceptance criteria`: a `- [ ]` checklist, each item one check a tester can do and see pass or fail.
     - `## Technical notes`: the `file:line` places from step 2, how the code behaves today, the editions it touches, risks (data, upgrade, Free/Pro, HPOS, block checkout). Facts you found, not a design.
     - `## Open questions`: only what's still unknown and didn't block the issue, each with the default the developer should follow.
   - **Never invent.** A version, a customer, a deadline or a step the user didn't give and the code doesn't show is left out or written as "not known". Translate the user's meaning, don't copy their sentences.
   - Labels: the type's label when it exists (`bug`, `enhancement` for feature and change), plus `--label`.
5. **Show it and confirm.** An issue leaves the machine, so it's confirmed (asking.md). Unless `--yes`: put the title, labels, assignee and the whole body in your reply, then one AskUserQuestion: **Post it (Recommended)** / **Change something** / **Don't post**. On a change, edit the draft, show it again, and ask the same question again. On "Don't post", stop: the draft stays in `.yay/runs/`. Nobody to ask (a non-interactive run): don't post; keep the draft and print the step 6 commands.
6. **Post it.**
   - The backlog note first, so the issue can name it: `yayh artifact new backlog "<title without the type prefix>" kind=deferred`. Its body: 1–2 lines on what the work is and "Off-roadmap, urgent: tracked in the GitHub issue." with why it skipped the roadmap.
   - Add `Backlog note: BL-<n>` as the last line of the draft body, then `gh issue create --title "<title>" --body-file <draft> [--label <l>]… [--assignee <a>]`. It prints the URL.
   - `yayh fm set <note> from "#<n>"`: the note's links block now links the issue.
   - Leave the note uncommitted: `/yay:fix` and `/yay:implement` carry it into their branch, and settle it with `yayh backlog settle BL-<n> done "<PR>"` when the work lands.
   - `gh` can't post: keep the note, give the exact `gh issue create` command, and say the note has no issue link yet.
7. **Report.** The issue URL, the backlog note id and path, the labels and assignee, and under **Decided** what you chose without asking (the type, the labels, defaults in Open questions). Remind once: the PR that does the work says `Closes #<n>`. End with the **Next** line: `/yay:debug "#<n> <title>"` for a bug whose cause isn't known, `/yay:fix "#<n> <title>"` when it is, `/yay:implement "#<n> <title>"` for a feature, change or chore.

## Don'ts
- Don't write product code, a plan or a branch. The issue is the output.
- Don't post before the user says so, unless `--yes`.
- Don't put a roadmap item's work in an issue without saying it's on the roadmap.
- Don't create labels, milestones or projects.
