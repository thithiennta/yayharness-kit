---
name: design
description: Design a simple UI/UX for a Yay plugin change that adds or changes something people see - an admin page or tab, a list table, a modal, a notice, a product/cart/checkout/My Account element, a block, an email. Use when the user says "design the UI", "how should this screen look", "wireframe", "UX for", "mock it up", or when a brainstorm or plan has UI work and no design. Writes docs/designs/ UX-<n>, grounded in the plugin's existing screens.
argument-hint: "<topic|BS-<n>|R-<n>|P-<n>|B-<n>> [--quick] [--check]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(open *), Read, Grep, Glob, Write, Edit, AskUserQuestion, Artifact
---

# /yay:design

Arguments: `$ARGUMENTS`

Turn a change that has a UI into a small, buildable design: a `UX-<n>` file that `/yay:plan` turns into tasks and `/yay:implement` builds to. The format is in `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Design); the template's comments say what each section holds.

**Simple is the goal.** The best design is the smallest one that does the job, fits where it lives in the plugin, and needs no explaining. Its prototype is drawn in `${CLAUDE_PLUGIN_ROOT}/reference/design-look.md` (shadcn/ui, minimal); the build follows the design's content, not that look. A new screen, field or setting has to say why the job needs it.

## Options

| Option | Effect |
|---|---|
| `<topic\|id>` | What to design, or its source: `BS-<n>` (the usual case), `R-<n>`, `B-<n>` (a UX bug), or `P-<n>` (a plan with UI work and no design). Words after an id narrow it (`BS-3 the settings tab only`). |
| `--quick` | One pass for a small change (one screen, a field, a notice): Job, Where, one wireframe, States, Copy, Acceptance. No prototype. |
| `--check` | Review an existing design: `yayh design check`, then step 5's review against the code as it is now (do the screens and components it reuses still exist?). Blocking issues and suggestions apart; change nothing unless the user agrees. |

Commit the design only when the user asks, on a non-base branch (`docs(plan): add UX-<n> …`), with its `docs/assets/UX-<n>` screenshots, if any.

## Steps

1. **Does it need a design?** Read the source (`yayh artifact resolve <id>`) and, for a roadmap item, its brief (`yayh brief path R-<n>`): its What the user sees is the flow, its rules are the states (`reference/briefs.md`). A confirmed picture on the source (`## Picture`, `picture: confirmed`, `${CLAUDE_PLUGIN_ROOT}/reference/preview.md`) is where the design starts: detail its screens and states, and don't decide again what it settled. A design that has to change something it shows says so, shows those `Changed:` lines once and updates the source's picture (`preview.md`, After it's confirmed). Only a change that needs a design gets one (`preview.md`, Does it need a design?). Otherwise: give the one-line UI note for the plan (where, label, default) and stop. An existing design on the topic (`yayh artifact list design`): continue it. Settle the open decisions you can from `yayh backlog open --for=<source id>`.
2. **Ground it in what exists.** An attached screenshot is the strongest evidence: say what it shows and keep it (`reference/artifacts.md`, Screenshots). Read the project block and `docs/knowledge/` (frontend and admin surfaces, JS/React conventions, `e2e.md`'s Flows). Then find:
   - **Where users already reach the plugin:** `yayh e2e surfaces` (admin pages, tabs, shortcodes, blocks, My Account, cart and checkout hooks, emails, with `file:line`).
   - **The UI stack:** `package.json` (`@wordpress/components`, `@woocommerce/components`, shadcn, Vue, a CSS framework), the admin markup (`form-table`, the WC settings API, a React root), the plugin's own CSS classes and variables.
   - **The nearest existing screen** doing a similar job: copy its layout, components, notices and save pattern. `yayh code find <noun> <component>` finds reusable ones.
   - **Constraints:** what Free shows when it's Pro, classic and block cart/checkout, storefront themes, RTL, narrow screens.
3. **Design it.** `yayh artifact new design "<title>" from=<id>` (unless continuing one) and fill every section as its comment says. Beyond the comments:
   - **Where it lives:** an existing menu, tab or section first. A new top-level menu, settings page or checkout step is justified under **Decisions**.
   - **Statechart** only when a stored status has 3 or more states; delete the section otherwise.
   - **Acceptance:** 3–8 checks (more is fine when every statechart transition needs one).
   - Set `surfaces` (`yayh fm set <design> surfaces "[admin, checkout]"`).
4. **Prototype**, so the user can try the flow before anyone builds it. Make one unless the wireframes already say everything (one small screen, nothing moves); say which. In the look of `design-look.md`, with real copy from **Copy** and sample data; nothing is saved and nothing calls the network. It's for discussion: the markdown stays the source of truth.
   - **A canvas by default**, from the Design artifact type (the artifacts `guide` with intent `design` names it); follow the type's instructions. The source's `mockup` is a canvas (the picture's): add a page `UX-<n>` to that same canvas and leave its `Picture` page as it is. Else start one titled `UX-<n> <title>`; a source's HTML picture (`<id>-picture.html`) is where its artboards start. One artboard per screen in **Screens** and per state that changes the layout (empty, error, Pro in Free), the **Flow** as prototype links, a **Statechart**'s transitions as links between its state artboards. Comments left on it become edits to the markdown. It starts private: the report says to share it before review. `yayh fm set <design> mockup <canvas url>`.
   - **The HTML file** when there's no artifacts tool or Design type, or the user wants a local file: `.yay/designs/<slug>.html` (gitignored; leave a source's `<id>-picture.html` there as it is, and reuse its look), self-contained, inline CSS, no external scripts, fonts or images. One `<section data-state="<name>">` per state and per screen, one shown at a time, a bar on top to switch between them. A small inline `<script>` (plain JS, `addEventListener`): the primary button shows saving, then success, or the error state when the bar's "Simulate an error" is on; links and tabs move along **Flow**; with a **Statechart**, only the transitions out of the current state are enabled buttons. `yayh fm set <design> mockup .yay/designs/<slug>.html`, and `open` it when the user is present.
5. **Simplify, then check.** Review it as a skeptical product designer, and apply what you find:
   - Can a field, setting, screen or step go? Can a default replace a choice? Can an advanced option hide behind a toggle or link?
   - One obvious primary action per screen?
   - Does it work the way the plugin's screens and WooCommerce already work (where settings live, how saving and notices behave), so nothing needs explaining?
   - Is every state covered, and does every error say how to fix it?
   - Statechart: can every state be left or is it an end, can an event arrive twice (double click, webhook retry), does every transition have an Acceptance check?
   - Free shows a locked feature honestly, only where the plugin already upsells?
   - Storefront: classic and block checkout, narrow screens, checkout still works when this fails?

   Then `yayh design check <UX-n>`: fix every `error`, and the `warn`s unless there's a reason.
6. **Hard questions only** (`reference/asking.md`). For design these are: where it lives when that changes navigation, what customers see at checkout, what Free shows. Put the mockup or wireframe in each option's `preview`. A call not worth asking becomes a decision note (`from=UX-<n>`), listed under **Decisions**. No `design check` errors and nothing hard open: `yayh fm set <design> status ready`.
7. **Link it.** A plan for this work (the source is `P-<n>`, or `yayh artifact list plan` finds one from the same source) that is `draft` or `ready` and untracked: `yayh fm set <plan> design UX-<n>`, and say its UI tasks and Verify should follow the design (`/yay:plan P-<n>`). A tracked plan is updated on its branch by `/yay:implement`.
8. **Report.** The file, the screens (one line each), the key decisions, the canvas link (or mockup path), the notes parked, and the **Next** line (`reference/reporting.md`): usually `/yay:plan UX-<n>`, or `/yay:plan P-<n>` to revise one.

## Don'ts
- Don't write code, CSS or components, and don't change other docs: only the design file and its prototype.
- Don't invent a navigation: new screens live in the menus and tabs that exist.
- Don't design screens the source doesn't need. Extra ideas go into a deferred note (`kind=deferred from=UX-<n>`).
