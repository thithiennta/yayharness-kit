---
id: {{id}}
title: {{title}}
status: open
severity: {{severity}}
editions: [{{artifact_editions}}]
found_in:
fixed_in:
branch:
pr:
created: {{today}}
---
# {{id}} {{title}}

## Symptoms
<!-- What the merchant or shopper sees. Quote the report, error text, or log line. -->

## Environment
<!-- Plugin version and edition, PHP, WordPress, WooCommerce, theme, checkout type (block/classic), HPOS, other plugins involved. -->

## Repro steps
1.

## Root cause
<!-- `file:line` evidence, why it happens, and when it started (commit or version). Confidence: high | medium | low. -->

**Why now:** <!-- what changed that made it appear: a commit, a version, a setting, a new integration -->
**Blast radius:** <!-- other flows that run the same code; /yay:fix checks them again -->

## Fix options
1.

## Regression test proposal
<!-- [unit|integration|js|e2e] name (file) — the risk it guards, at the layer of the root cause (reference/testing.md). Or "none: <why>, manual check: <exact check>". -->
