---
name: test
description: Write, run or triage PHP unit, PHP integration and JS tests for a Yay plugin, choosing the right layer for each risk. Use when the user says "test this", "write a unit test", "add tests for P-4", "regression test for B-7", "run the tests", "why is this test failing". Goes down the ladder (unit, integration, js, e2e, manual), writes tests tagged with the plan or bug they prove, proves they fail without the change, and runs them.
argument-hint: "<P-<n>|B-<n>|<file or Class::method>|\"<behaviour>\"> [--run[=<layer>|<ID>]] [--triage]"
allowed-tools: Bash, Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion
---

# /yay:test

Arguments: `$ARGUMENTS`

Tests at the cheapest layer that proves each risk, tagged with the artifact they prove. The layers, the ladder and the writing rules are in `${CLAUDE_PLUGIN_ROOT}/reference/testing.md`. Read it first; it applies to every test this skill writes.

## Options

| Option | Effect |
|---|---|
| `P-<n>` | Write the tests the plan's Verify items name (`(unit)`, `(integration)`, `(js)`), tagged `P-<n>`. |
| `B-<n>` | Write one regression test at the layer of the bug's root cause, tagged `B-<n>`. It must fail without the fix. |
| `<file>` / `Class::method` | Cover one unit: the risky cases of that code (tag `baseline`). |
| `"<behaviour>"` | A described behaviour: find the code that implements it, then test it. |
| `--run[=<layer>\|<ID>]` | Only run: one layer, one artifact's tests (`--run=P-4`), or `all` (default). |
| `--triage` | Run, then classify every failure (step 5) without writing new tests. |

The ladder picks each layer, unless the user names one. Commit only when the user asks, on the current branch (never the base). `/yay:implement` and `/yay:fix` commit as part of their own flow.

## Steps

1. **Preflight.** `yayh test status`.
   - If `unit` is `no`, and the ladder will need it, point to `/yay:test-init`. You can still write the test into the plan, marked `(not set up)`.
   - `deps missing` → run `yayh run install`.
   - Integration with the tests site down and Docker running → `yayh e2e env start`.
   - Docker not running → write the integration tests anyway, and mark them **not run**. Never wait.
2. **The risks.**
   - **`P-<n>`:** read the plan's Goal and Verify section. Each Verify item ending in `(unit)`, `(integration)` or `(js)` is a test at that layer. An older plan's Tests line counts the same: each `[unit]`, `[integration]` or `[js]` item on it is a test at that layer.
     - If there are none, apply the ladder to the Verify items. If a risk deserves a test, add its layer to the item first, then write it.
   - **`B-<n>`:** read Root cause and Regression test proposal. Test at the layer where the root cause lives (`reference/testing.md`, "Bugs").
     - If the cause is markup, JS rendering or a click path that only a browser shows, hand over to `/yay:e2e B-<n>`.
   - **A unit or a behaviour:** read the code, its callers and its `git log`. List 2–4 cases (input → expected), each backed by the code, a docblock or history. A limit (a cap, a minimum, a threshold) gets three cases: one below it, one exactly at it, and one just above it (for a 200 cap: 199, 200, 201). A case far past the limit doesn't stand in for the one just above it.
   - For each risk, pick the layer by the ladder (or the one the user named).
   - **Existing coverage first:** `yayh test list`, `yayh test list <ID>`, and the **Coverage** table in `docs/knowledge/testing.md`. Extend the existing test class for that unit instead of adding a near-copy.
3. **Write.** Read `TestCase.php` (unit), one existing test from the same layer, and the bootstrap, then write in their style, following `reference/testing.md` (Writing tests).
4. **Run.** `yayh test run <layer> --id=<ID>`. Then:
   - **Regression:** with the fix stashed it must fail; with the fix back it must pass.
   - **New feature test:** it must be able to fail. Run it before the code exists, or break the code once and restore it.
   - **Baseline on existing code:** break the code once: it must fail, then pass again once restored.
   - Once it has failed without the change and passed with it, a test is proven: don't re-run it to be sure. The exception is an integration test that depends on time, order or a background job: two passes in a row.
5. **Triage** each failure (`--triage`, or any failure in step 4):
   - **Product bug:** the code is wrong, and the evidence says what's right. Report it with the failing assertion and suggest `/yay:debug`.
   - **Test bug:** fix the test.
   - **Environment:** fix it (`yayh run install`, `yayh e2e env reset`) and re-run once. A pass on the re-run without a change means the test is **flaky**: report it, don't call it green.
6. **Coverage map:** update the unit's row in `docs/knowledge/testing.md`'s **Coverage** table (`tests` = the file and tag), or add a row for a new unit.
7. **Commit** (only when the user asks): stage the test files, any `TestCase` or bootstrap change, and `docs/knowledge/testing.md`, by path. Commit them as `test: <unit or behaviour>`, with the `Plan: P-<n>` or `Refs: B-<n>` trailer.
8. **Report:**
   - the tests written: file, test names, layer and why that layer
   - each run's result: passed, failed and classified, or not run (no Docker)
   - the fail-first evidence
   - anything handed to `/yay:e2e`
   - **Decided:** the layers chosen and the cases picked
   - the **Next** line (`reference/reporting.md`): `yayh next <the P-/B-<n>>` when the tests belong to one, else `/yay:debug` for a product bug found

## Don'ts
- Don't test at a costlier layer than the ladder picks, and don't assert the same outcome at two layers.
- Don't invent expected values, edit product code, or loosen an assertion to make a test pass.
- Don't add `markTestSkipped`, `.skip` or retries to hide a failure. A skipped test needs a reason and a backlog item.
- Don't run integration tests against the dev site or `site.wpPath`. Use `yayh test run integration`.
