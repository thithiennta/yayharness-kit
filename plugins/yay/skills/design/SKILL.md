---
name: design
description: Design a simple UI/UX for a Yay plugin change that adds or changes something people see - an admin page or tab, a list table, a modal, a notice, a product/cart/checkout/My Account element, a block, an email. Use when the user says "design the UI", "how should this screen look", "wireframe", "UX for", "mock it up", or when a brainstorm or plan has UI work and no design. Writes docs/designs/ UX-<n>, grounded in the plugin's existing screens.
argument-hint: "<topic|BS-<n>|R-<n>|P-<n>|B-<n>> [--from=<id>] [--quick] [--mockup] [--canvas] [--check]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(open *), Read, Grep, Glob, Write, Edit, AskUserQuestion, Artifact
---

# /yay:design

Arguments: `$ARGUMENTS`

Turn a change that has a UI into a small, buildable design: a `UX-<n>` file that `/yay:plan` turns into tasks and `/yay:implement` builds to. The format is in `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Design); the template's comments say what each section holds.

**Simple is the goal.** The best design is the smallest one that does the job, looks like the rest of the plugin and of WordPress, and needs no explaining. A new screen, field or setting has to say why the job needs it.

## Options

| Option | Effect |
|---|---|
| `<topic\|id>` | What to design, or its source: `BS-<n>` (the usual case), `R-<n>`, `B-<n>` (a UX bug), or `P-<n>` (a plan with UI work and no design). |
| `--from=<id>` | The source, when the first argument is a topic. |
| `--quick` | One pass for a small change (one screen, a field, a notice): Job, Where, one wireframe, States, Copy, Acceptance. No mockup. |
| `--mockup` | Also write the clickable HTML prototype (step 4) and open it. |
| `--canvas` | Make the prototype a Claude Design canvas instead (step 4): one artboard per screen side by side, a flow that plays, comments for review. Costs about 15–20k more tokens; use it when someone else approves the UI before it's built. |
| `--check` | Review an existing design: `yayh design check`, then step 5's review against the code as it is now (do the screens and components it reuses still exist?). Blocking issues and suggestions apart; change nothing unless the user agrees. |

Commit the design only when the user asks, on a non-base branch (`docs(plan): add UX-<n> …`), with its `docs/assets/UX-<n>` screenshots, if any.

## Steps

1. **Does it need a design?** Read the source (`yayh artifact resolve <id>`) and, for a roadmap item, its brief (`yayh brief path R-<n>`): its What the user sees is the flow, its rules are the states (`reference/briefs.md`). A confirmed picture on the source (`## Picture`, `picture: confirmed`, `${CLAUDE_PLUGIN_ROOT}/reference/preview.md`) is where the design starts: detail its screens and states, and don't decide again what it settled. A design that has to change something it shows says so, shows those `Changed:` lines once and updates the source's picture (`preview.md`, After it's confirmed). Only something people will see new or different needs one. Backend work, one string, or one extra option in an obvious existing place: give the one-line UI note for the plan (where, label, default) and stop. An existing design on the topic (`yayh artifact list design`): continue it. Settle the open decisions you can from `yayh backlog open --for=<source id>`.
2. **Ground it in what exists.** An attached screenshot is the strongest evidence: say what it shows and keep it (`reference/artifacts.md`, Screenshots). Read the project block and `docs/knowledge/` (frontend and admin surfaces, JS/React conventions, `e2e.md`'s Flows). Then find:
   - **Where users already reach the plugin:** `yayh e2e surfaces` (admin pages, tabs, shortcodes, blocks, My Account, cart and checkout hooks, emails, with `file:line`).
   - **The UI stack:** `package.json` (`@wordpress/components`, `@woocommerce/components`, Vue, a CSS framework), the admin markup (`form-table`, the WC settings API, a React root), the plugin's own CSS classes and variables.
   - **The nearest existing screen** doing a similar job: copy its layout, components, notices and save pattern. `yayh code find <noun> <component>` finds reusable ones.
   - **Constraints:** what Free shows when it's Pro, classic and block cart/checkout, storefront themes, RTL, narrow screens.
3. **Design it.** `yayh artifact new design "<title>" from=<id>` (unless continuing one) and fill every section as its comment says. Beyond the comments:
   - **Where it lives:** an existing menu, tab or section first. A new top-level menu, settings page or checkout step is justified under **Decisions**.
   - **Statechart** only when a stored status has 3 or more states; delete the section otherwise.
   - **Acceptance:** 3–8 checks (more is fine when every statechart transition needs one).
   - Set `surfaces` (`yayh fm set <design> surfaces "[admin, checkout]"`).
4. **Mockup** (with `--mockup`, or when the layout is hard to judge from ASCII and the user is around): one self-contained, clickable HTML file at `.yay/designs/<slug>.html` (gitignored; a source's `<id>-picture.html` there is the picture's mockup: leave it, and reuse its look), so the user can try the flow before anyone builds it.
   - **Look:** inline CSS imitating the real surface (wp-admin's grey canvas, white panels, blue primary buttons, `form-table`, or a plain storefront page) and real copy from **Copy**. No external scripts, fonts or images.
   - **States:** one `<section data-state="<name>">` per state in **States** (empty, success, error…) and per screen in **Screens**, one shown at a time. A bar on top switches between them, with the current one marked.
   - **Clicks:** a small inline `<script>` (plain JS, `addEventListener`). The primary button shows the saving state, then success; a "Simulate an error" toggle in the bar makes it end in the error state instead. Links and tabs move between screens along **Flow**. With a **Statechart**, each transition is a button labelled with its event that moves to the next state, and only the transitions out of the current state are enabled.
   - Nothing is saved and nothing calls the network: sample data only, reset on reload.
   - `yayh fm set <design> mockup .yay/designs/<slug>.html`, and `open` it when the user is present. It's for discussion; the markdown stays the source of truth.
   - **Canvas** (with `--canvas`, instead of the file): start a canvas from the Design artifact type (the artifacts `guide` with intent `design` names it), titled `UX-<n> <title>`, and follow the type's instructions: one artboard per screen in **Screens** and per state that changes the layout, the **Flow** as prototype links, real **Copy**, the wp-admin or storefront look. It starts private. `yayh fm set <design> mockup <canvas url>`. Reviewers' comments become edits to the markdown. No Design type, or no artifacts tool: write the local file and say so.
5. **Simplify, then check.** Review it as a skeptical product designer, and apply what you find:
   - Can a field, setting, screen or step go? Can a default replace a choice? Can an advanced option hide behind a toggle or link?
   - One obvious primary action per screen?
   - Does it look like the plugin's screens and like WordPress and WooCommerce (notices, buttons, list tables, settings layout), not a new app?
   - Is every state covered, and does every error say how to fix it?
   - Statechart: can every state be left or is it an end, can an event arrive twice (double click, webhook retry), does every transition have an Acceptance check?
   - Free shows a locked feature honestly, only where the plugin already upsells?
   - Storefront: classic and block checkout, narrow screens, checkout still works when this fails?

   Then `yayh design check <UX-n>`: fix every `error`, and the `warn`s unless there's a reason.
6. **Hard questions only** (`reference/asking.md`). For design these are: where it lives when that changes navigation, what customers see at checkout, what Free shows. Put the mockup or wireframe in each option's `preview`. A call not worth asking becomes a decision note (`from=UX-<n>`), listed under **Decisions**. No `design check` errors and nothing hard open: `yayh fm set <design> status ready`.
7. **Link it.** A plan for this work (the source is `P-<n>`, or `yayh artifact list plan` finds one from the same source) that is `draft` or `ready` and untracked: `yayh fm set <plan> design UX-<n>`, and say its UI tasks and Verify should follow the design (`/yay:plan P-<n>`). A tracked plan is updated on its branch by `/yay:implement`.
8. **Report.** The file, the screens (one line each), the key decisions, the mockup path or canvas link, the notes parked, and the **Next** line (`reference/reporting.md`): usually `/yay:plan --from=UX-<n>`, or `/yay:plan P-<n>` to revise one.

## Don'ts
- Don't write code, CSS or components, and don't change other docs: only the design file and its mockup.
- Don't invent a new visual style, component library or navigation when the plugin or WordPress already has one.
- Don't design screens the source doesn't need. Extra ideas go into a deferred note (`kind=deferred from=UX-<n>`).
