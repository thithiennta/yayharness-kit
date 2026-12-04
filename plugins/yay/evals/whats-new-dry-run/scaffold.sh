#!/usr/bin/env bash
set -euo pipefail
git init -q -b dev .
git config user.email eval@example.invalid; git config user.name eval; git config commit.gpgsign false; git config tag.gpgsign false
mkdir -p .yay docs/plans docs/bugs docs/releases includes
cat > .yay/config.json <<'JSON'
{ "schemaVersion": 1,
  "plugin": { "name": "Giftly", "slug": "giftly", "mainFile": "giftly.php", "textDomain": "giftly", "wporgSlug": null },
  "editions": ["free", "pro"], "requires": { "php": "7.4", "wp": "6.5", "wc": "9.0" },
  "git": { "baseBranch": "dev" },
  "versionFiles": [ { "file": "giftly.php", "pattern": "Version: *([0-9][^[:space:]]*)" } ] }
JSON
printf '<?php\n/**\n * Plugin Name: Giftly\n * Version: 1.2.0\n */\n' > giftly.php
git add -A; git commit -q -m "chore(release): 1.2.0"; git tag v1.2.0
cat > docs/plans/gift-preview.md <<'MD'
---
id: P-4
title: Gift card preview on the product page
status: done
---
# P-4 Gift card preview on the product page

## Goal
Shoppers see the gift card they are buying before they add it to the cart.

## Verify
- As a guest, open a gift card product: a preview card with the amount and the message shows under the price
- Giftly → Settings → Display → "Show preview" turns it off
MD
cat > docs/bugs/message-cut.md <<'MD'
---
id: B-7
title: Gift message cut at 199 characters
status: fixed
---
# B-7 Gift message cut at 199 characters

## Symptoms
A 200-character message lost its last character in the order.

## Repro steps
1. As a customer, add a gift card with a 200-character message
2. Check out and open the order in My Account: the message ends one character short
MD
cat > docs/releases/1.3.0.md <<'MD'
---
version: 1.3.0
---
See the gift card before you buy it.

## New
- A preview of the gift card on the product page. <!-- P-4 -->

## Fixed
- Gift messages of exactly 200 characters are kept whole. <!-- B-7 -->
MD
printf '<?php\n/**\n * Plugin Name: Giftly\n * Version: 1.3.0\n */\n' > giftly.php
git add -A
git commit -q -m "feat(display): P-4 gift card preview" -m "Plan: P-4"
git commit -q --allow-empty -m "fix(checkout): B-7 keep 200-character messages" -m "Fixes: B-7"
