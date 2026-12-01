---
name: debug
description: Find the root cause of a Yay plugin bug without fixing it. Use when the user says "debug", "why does", "investigate", "find the cause", or reports an error, ticket or failing test. Tests hypotheses with parallel read-only agents (optionally WP-CLI repro or bisect) and writes docs/bugs/ B-<n> with file:line evidence, confidence, fix options and a regression test idea.
argument-hint: "<symptom|ticket text|log-path|B-<n>> [--area=<path>] [--since=<ref|version>] [--bisect=<good-ref>] [--logs] [--repro] [--agents=N] [--severity=critical|high|medium|low] [--quick] [--report-only]"
allowed-tools: Bash, Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion
---

# /yay:debug

Arguments: `$ARGUMENTS`

Find **why**, with evidence, and write it down; never fix product code (`/yay:fix` does, from the report). Report format: `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Bug report).

| Option | Effect |
|---|---|
| `<input>` | A symptom, pasted ticket text, a log path, or `B-<n>` to continue a report. |
| `--area=<path>` | Search only this subtree. |
| `--since=<ref\|version>` | It worked there: diff and log from it first. |
| `--bisect=<good-ref>` | `git bisect run` a check script between it and HEAD. |
| `--logs` | Read `debug.log` (`yayh config get site.debugLog`), `<wpPath>/wp-content/uploads/wc-logs/` and the PHP error log first. |
| `--repro` | Reproduce on the local site with read-only WP-CLI (`wp --path="$(yayh config get site.wpPath)"`); ask once before any write. |
| `--agents=N` | Parallel hypothesis checkers (default 3). |
| `--severity=<s>` | Set it instead of inferring it. |
| `--quick` | No agents, no repro: code, history and logs, then the report with honest confidence. |
| `--report-only` | No instrumentation, nothing run against the site. |

1. **Intake.** `B-<n>`: `yayh artifact context B-<n>` and continue from its status. Otherwise pull the facts out of the input first: the exact error, where it shows (storefront, checkout, admin, email, REST), edition and version, WP/WC/PHP, theme, block vs classic checkout, HPOS, other plugins. One AskUserQuestion only for what blocks the investigation and can't be found out. Then `yayh artifact new bug "<short symptom>" severity=<s> editions="<e>" found_in=<version>` and fill in Symptoms and Environment (a screenshot goes in Symptoms, kept as `artifacts.md` (Screenshots) says).
2. **Ground.** The project block, `docs/knowledge/known-issues.md` (it may be known) and the area's knowledge doc; `git log --oneline -20 -- <files>` (from `--since` if given) and `git log -S'<symbol>'`.
3. **Hypotheses.** 2–5, each specific and falsifiable. Unless `--quick`, check them in parallel: one `yay:hypothesis-checker` per hypothesis in **one message**, up to `--agents`, model and effort from `yayh model resolve hypothesis`, each briefed with the hypothesis, symptom, environment, starting files, and read-only WP-CLI when `--repro`. Re-check any "supported" verdict yourself against its cited lines.
4. **Confirm** as the options allow: matching log lines (`--logs`); WP-CLI reads, asking once before a write, else the write is a repro step (`--repro`); temporary logging in product code, every line marked `// yay:debug` (not with `--report-only`; hooks block commits with markers); `git bisect run`, record the first bad commit, reset (`--bisect`).
5. **Write the report.** Repro steps. **Root cause:** what happens, why, `file:line` evidence, the introducing commit or version if known, and **Confidence: high/medium/low** with the reason ("probably" belongs here, not in the cause). **Fix options:** 1–3, smallest first, files and edition impact, the recommended one marked. **Regression test proposal:** the layer where the root cause lives (`[unit]`, `[integration]`, `[js]` or `[e2e]`, `${CLAUDE_PLUGIN_ROOT}/reference/testing.md`), the test name and file, the risk it guards; or "none" with the exact manual check. Status: `root-caused` (high or medium), `open` (low: say what would settle it), or `duplicate`/`wontfix` with the reason.
6. **Wrap up.** Remove your instrumentation; `yayh debug clean` must pass (no markers, no product file changed). A trap others will hit: say so (`/yay:fix` or `/yay:knowledge-update` adds it to known-issues). Report the bug ID, the root cause in one paragraph, the confidence, the recommended fix (when `open`: what would settle the cause instead, with no fix proposed), and the **Next** line (`reference/reporting.md`), usually `/yay:fix B-<n>` (`--hotfix` when severity is critical or high and a release is affected).
