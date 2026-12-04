# The orchestrator's rules

`yayh session run items` reads this table on every tick, for every item of the run. The first row that matches the item's state gives the next action. **auto** runs it in a fresh session, **gate** stops the item and waits for you (other items keep going), **advice** asks the one-shot advisor (`models.steps.advise`). Change a row here and the next tick follows it: to stop applying the advisor's answers, change the `advise` row's kind to `gate`.

The state of an item:
- **Stage:** where it stands, from `yayh roadmap queue`: `brainstorm`, `decide` (an open brainstorm), `plan`, `accept` (a plan no person accepted yet, P-12), `implement`, `continue`, `review` (its plan is done and its PR open), `done`, `dropped`.
- **PR:** only in `review`. `merged`, `closed`, `base-merged` (a stacked PR whose base branch is gone), `conflict`, `checks-failing`, `human-review` (changes requested, a reviewer still to approve, or a person's comment the PR's author hasn't answered), `bot-comments` (a bot commented since the last commit), `behind` (the base moved, no conflict: the follow-up merges it in), `checks-pending`, `ready`, `unknown` (gh can't read it). In `done`: `none` when a build finished and no PR names the item. Else `-`.
- **Session:** `running`, `waiting` (it asks you something), `stalled` (no activity for 20 minutes and its pane unchanged since the last tick), `gone` (its window closed mid-step), `stuck` (it ended its turn without moving the item and without asking), `free` (nothing works on it: no session, or its last step moved the item). A session you opened yourself and left idle counts as `waiting`: the run never replaces it.
- **Tries:** how many times the current step already failed (stalled, gone or stuck) without moving the item. It goes back to 0 when the item moves; a PR that is only settling (checks running or failing, bot comments, behind) hasn't moved, so a follow-up that leaves the same failure counts.

A cell lists the values it matches, `*` any; tries are `0`, `1+` or `*`. Proof for the split between auto and gate: BS-8 (approved on 2026-12-04), `asking.md` (ask only what is expensive to undo or only a person can decide), P-11 (Retarget stays a button), P-12 (only a person accepts a plan).

<!-- rules -->
| Stage | PR | Session | Tries | Action | Kind | Why |
|---|---|---|---|---|---|---|
| dropped | * | * | * | done | auto | dropped from the roadmap |
| * | * | running | * | wait | auto | its session works |
| * | * | waiting | * | gate:answer | gate | its session asks you something |
| * | * | stalled, gone | 0 | retry | auto | it stopped mid-step: one fresh try |
| * | * | stalled, gone, stuck | 1+ | gate:failed-twice | gate | the same step failed twice |
| * | * | stuck | 0 | advise | advice | it ended its turn without moving the item and without asking |
| brainstorm | * | free | * | brainstorm | auto | choosing the skill is a two-way door |
| decide | * | free | * | gate:pick-direction | gate | pick a direction in its brainstorm |
| plan | * | free | * | plan | auto | its direction is picked |
| accept | * | free | * | gate:accept-plan | gate | accept its plan: yayh plan accept |
| implement, continue | * | free | * | build | auto | its plan is accepted |
| review | merged | * | * | done | auto | its PR merged |
| review | base-merged | free | * | gate:retarget | gate | its base PR merged: retarget it |
| review | conflict | free | * | gate:conflict | gate | its PR conflicts with the base |
| review | checks-failing | free | * | follow-up | auto | fixing failing checks |
| review | human-review | free | * | gate:human-review | gate | a reviewer is a person: reply or let it fix |
| review | bot-comments | free | * | follow-up | auto | answering bot comments |
| review | behind | free | * | rebase | auto | the base moved: merge it in when that is clean |
| review | checks-pending | free | * | wait | auto | its checks are running |
| review | unknown | free | * | wait | auto | gh can't read its PR |
| review | ready | free | * | gate:merge | gate | ready to merge: merging is yours |
| done | none | free | * | gate:answer | gate | no PR open for it yet: open its session and see |
| done | * | * | * | done | auto | built |
| * | * | * | * | advise | advice | no rule for this state |
<!-- /rules -->

**Never auto:** merging, releasing, tagging, opening issues, retargeting, replying to a person, a rebase with a conflict, anything customers see, Free/Pro, deleting data or money. A step that would do one of these stops in its session and asks, and the item turns into a gate.
