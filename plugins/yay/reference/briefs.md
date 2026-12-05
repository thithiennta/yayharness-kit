# Item briefs

A brief says what one roadmap item **is**, so developers, and Claude in brainstorm, design and plan, don't have to guess. The product manager owns it. How to build it stays with the developers. It's not the release brief (`docs/roadmap/release-<v>.md`, one per version). The file shape is in `artifacts.md` (Item brief).

`/yay:roadmap` writes briefs **on request** (`--brief`) or **offered after planning** (below). Either way, every brief goes through the same steps.

## Write a brief (`--brief[=R-<n>] "<notes>"`)

1. **The item.** With `--brief=R-<n>`, the item must exist (`yayh roadmap list`). With `--brief "<idea>"` and no id, add the item first, as in **Quick edits** `--add` (sprint `later` unless the user names one), then brief it. An item that already has a brief (`yayh brief path R-<n>`) is updated, not replaced: change what the notes change, and keep the rest.
2. **Gather.** Start from the user's words. Then read the item (`why`, `acceptance`, `from`, screenshots), its evidence (the bug, backlog note or issue it came from), and enough of the plugin to name real screens and settings: the knowledge docs, `yayh e2e surfaces`, and the screens the item touches. **Never invent** a number, a quote, a customer or a rule. What you don't know is an open question.
3. **Create and draft.** `yayh brief new R-<n> [--lang=…]` prints the path and links the item. The language is the config's `language` (`yayh config get language en`) unless the user asks for another; the notes can be in either. Fill every section as its comment in the file says, in screen words, not code. The item's one-line `acceptance` must be one of the Done when checks, or covered by them; when the brief changes what done means, update it (`yayh roadmap set R-<n> acceptance "…"`).
4. **Ask once.** Find the gaps that would make a developer guess: an edge case the flow implies but no rule covers, scope a reader would assume, a check that can't be tested. If the user is there, ask **one** AskUserQuestion round (at most 3 questions, your leaning first, marked "(Recommended)", each option with its proof, `asking.md`) on the gaps that change what gets built, and write the answers in. Every other gap goes under Open questions with your leaning. With nobody to ask, everything goes there.
5. **Check.** `yayh brief check R-<n>`: fix every error, and fix each warning or keep it with a reason. Repeat until there are no errors.
6. **Cold reader.** Give **only** the text of `yayh brief render R-<n> --text` to one Agent (general-purpose), with `model` and `effort` from `yayh model resolve reader`, in the brief's language:
   > You are a developer new to this plugin. You'll build this item from this brief alone. Answer in one line each: 1) What will you build? 2) What would you have to guess? List each guess. 3) Which "Done when" check couldn't you test, and why? 4) Which words did you have to read twice?

   Answer 1 must match In one line. Each guess in 2 and 3 becomes a rule, a check or an open question. Words from 4 get rewritten. Check and test again, at most 2 rounds.
7. **Status.** `ready` (`yayh fm set <brief> status ready`) when check passes, Open questions says "None" and the product owner was there to answer or accept it; otherwise it stays `draft`, and a brief written with nobody to ask is always `draft`. `ready` is the product owner's sign-off on what customers see. Nothing waits on the status: developers can use a draft, but its preview is the full picture, where a `ready` brief needs only what the direction adds (`reference/preview.md`).
8. **Commit** on the roadmap branch (**Where the edit happens**): `git add -- <brief> docs/roadmap` (the item's `- brief:` and `acceptance` bullets), `docs(roadmap): brief R-<n>`, then push and the PR as usual. With `--publish`, or when the user wants to send it: `yayh brief render R-<n>`, then publish that file as it is with the Artifact tool (`icon: "note"`). Never restyle it.
9. **Report:** the brief's path, its status, the questions asked with their answers, the open questions left, what the cold reader still guesses, and `Next: /yay:brainstorm --from=R-<n>` (or `/yay:implement R-<n>` for a small, clear item).

## Offer after planning

Once `/yay:roadmap` has **written and committed** a plan, a version plan or `--add` items, it offers briefs for what it just scheduled. This is the one second round `asking.md` allows.

1. **Candidates:** every item this run added or scheduled with no brief yet (`yayh brief path R-<n>` exits 3), of any size. No candidates: no offer.
2. **No offer** with nobody to ask (`--multi-agent`, a non-interactive run), or in `--status` and `--close`. There, the Next line names `/yay:roadmap --brief=R-<n>` for the candidates instead.
3. **The offer**, one AskUserQuestion after the report: "The roadmap is written. Write briefs for these items now?" Options: all candidates (Recommended, naming them), only the first sprint's (when the candidates span sprints), "Pick in chat", "Not now". "Not now" ends the run with the `--brief` commands as Next.
4. **Draft all, then ask once.** Steps 1–3 for every chosen item first, then step 4 as **one** round for all of them: at most 4 questions, on the gaps that change the most work, each naming its item ("R-5 Gift wrap: …").
5. Then steps 5–7 for each brief, with the cold readers in parallel (one Agent per brief). One commit for all (`docs(roadmap): brief R-3, R-5, R-6`) on the same branch, pushed to the open roadmap PR.

## For developers' skills

When an item has a brief (`yayh brief path R-<n>`), read it before the code. It's the product source of truth:
- the Goal starts from In one line
- What the user sees and Rules and edge cases bind every option and every task
- Out of scope goes in the plan's Goal, as what it doesn't change
- every Done when check becomes a Verify check (`yayh brief checks R-<n>` says how many; `yayh plan check` warns when Verify has fewer)
- an open question that changes the work goes to the run's question round, or becomes a backlog decision note with the brief's leaning as its default
- the brief decides how much the preview shows (`reference/preview.md`): a `ready` brief isn't redrawn, only what the direction adds beyond it; what the direction adds or changes in what customers see goes to the product owner as a decision note, and the brief itself is never edited by the developer's run

No brief is the usual case: work from the item's title, `why` and `acceptance`. A missing brief never blocks the work, and is no reason to ask.

Don't edit the brief from a developer's skill. When the code shows the brief is wrong or can't be done, say so in the report and leave a decision note (`from=R-<n>`) for the product manager.
