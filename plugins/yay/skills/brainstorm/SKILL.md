---
name: brainstorm
description: Explore options for a Yay plugin change before planning. Use when the user says "brainstorm", "explore options", "how should we approach", or starts a roadmap item, backlog idea or unclear fix. Challenges the idea, tries 2-4 directions against the code, throws most away, writes docs/brainstorms/ BS-<n> with the chosen direction and why, then asks you to pick.
argument-hint: "<topic> [--from=R-<n>|BL-<n>|B-<n>] [--quick] [--research]"
allowed-tools: Bash(yayh *), Bash(git *), Read, Grep, Glob, Write, Edit, AskUserQuestion, WebSearch
---

# /yay:brainstorm

Arguments: `$ARGUMENTS`

Diverge: find the real problem, try really different answers against the code, keep one. The output is one `BS-<n>` file (new, or the brainstorm on the same topic it continues): the direction and why, not tasks; breaking it down is `/yay:plan`'s job. `--quick`: two directions, no questions. `--research`: also search the web and cite it.

1. **Context.** With `--from=<id>`: `yayh artifact context <id>`. Its acceptance and brief (rules, out of scope, done when) bind every direction; a bug starts from its root cause. A brainstorm on the same topic already there (`yayh artifact list brainstorm`): offer to continue it. Then read the knowledge docs and the code the topic touches. Old data, options and every edition must keep working.
2. **Ask only if it changes the direction.** Rough input with no clear outcome (and not `--quick`): one AskUserQuestion, at most 3 questions, recommended answer first, each option with its proof (`${CLAUDE_PLUGIN_ROOT}/reference/asking.md`). No question tool: ask the same questions in plain text and **stop there**; write no file until the answer comes. Otherwise write the assumptions down and go on.
3. **Write it.** `yayh artifact new brainstorm "<title>" from=<id>` prints the path; fill in the template: 2-4 really different directions checked against real files and hooks, the one you'd build (size S/M/L, why, what would change your mind), the rest in Discarded with one line each, the risks of the problem itself. Keep a screenshot as `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Screenshots) says. Run `yayh brainstorm check <BS-n>` and fix what it reports.
4. **Pick.** One AskUserQuestion: your direction first "(Recommended)", the strongest discarded ones, each with its proof (`asking.md`), at most 2 open questions. On a pick: `yayh artifact decide <BS-n> "<name>"` (rewrite Direction first if they chose another). No answer or "don't ask": leave it `open`. Inside `/yay:implement`, skip steps 2 and 4: it asks.
5. **Report.** The file, the decision (or open), the open questions, and the **Next** line (`reporting.md`), usually `/yay:plan --from=BS-<n>`.
