---
id: {{id}}
title: {{title}}
status: draft
from: {{from}}
surfaces: []
editions: [{{artifact_editions}}]
mockup:
created: {{today}}
---
# {{id}} {{title}}

## Job
<!-- Who uses it (store admin, shop manager, customer), when, and what "done" looks like for them, in one or two sentences. -->

## Where it lives
<!-- The entry point and how people find it: the menu, tab or settings section, the product/cart/checkout/My Account spot (classic and block), the block or shortcode. Reuse an existing place before adding one. -->

## Flow
<!-- Numbered steps of the main path, then the one or two other paths that matter (first use, an error, Free without Pro). -->
1.

## Statechart
<!-- Only when the feature stores a status with 3+ states that change on user or system events (a return request, a points balance, a booking). One ```mermaid block with stateDiagram-v2 from the user's point of view: states named as the user sees them, each transition `A --> B: <event>, <who>`, the ways out (cancel, reject, expire) and the end states (`--> [*]`). Behaviour, not classes or tables. Every transition gets an Acceptance line. Otherwise delete this section. -->

## Screens
<!-- One ### per screen or state that looks different. Each: a wireframe in a ``` block, then one line per element: what it is, the existing component or pattern it reuses (with its file), and how it behaves. -->

## States
<!-- Empty, loading or saving, success, validation error, failure, no permission, Pro feature seen in Free. Say what the user sees in each, or "n/a" with the reason. -->
- Empty:
- Saving:
- Success:
- Error:

## Copy
<!-- Every user-visible string: labels, help text, buttons, notices, emails. Sentence case, plain words, text domain {{plugin.textDomain}}. -->

## Accessibility
<!-- Labels on every field, keyboard order, focus after save or error, notices announced (aria-live), contrast, RTL. -->

## Decisions
<!-- The choices made and the simpler or richer alternative not taken, one line each. Parked calls become backlog decision notes (BL-<n>). -->

## Acceptance
<!-- Checks a reviewer or test can run, one per line: the action and the visible result. They feed the plan's Verify items; browser-only ones end in (e2e). -->
-
