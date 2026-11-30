#!/usr/bin/env bash
set -euo pipefail
git init -q -b dev .
git config user.email eval@example.invalid; git config user.name eval; git config commit.gpgsign false
mkdir -p .yay docs/bugs docs/plans docs/brainstorms docs/backlog docs/knowledge includes
cat > .yay/config.json <<'JSON'
{ "schemaVersion": 1,
  "plugin": { "name": "Giftly", "slug": "giftly", "mainFile": "giftly.php", "textDomain": "giftly", "wporgSlug": null },
  "editions": ["free"], "requires": { "php": "7.4", "wp": "6.5", "wc": "9.0" },
  "git": { "baseBranch": "dev" },
  "commands": { "test": "php tests/run.php" },
  "versionFiles": [ { "file": "giftly.php", "pattern": "Version: *([0-9][^[:space:]]*)" }, { "file": "readme.txt", "pattern": "^Stable tag: *([0-9][^[:space:]]*)" } ] }
JSON
cat > giftly.php <<'PHP'
<?php
/**
 * Plugin Name: Giftly
 * Version: 1.2.0
 * Text Domain: giftly
 */
defined( 'ABSPATH' ) || exit;
require __DIR__ . '/includes/GiftMessage.php';
PHP
cat > includes/GiftMessage.php <<'PHP'
<?php
namespace Giftly;

/** Gift messages typed at checkout. */
final class GiftMessage {
    const MAX = 200;

    /** Trim and cap a message; messages of exactly MAX characters are allowed. */
    public static function clean( string $text ): string {
        $text = trim( $text );
        return strlen( $text ) >= self::MAX ? substr( $text, 0, self::MAX - 1 ) : $text;
    }
}
PHP
mkdir -p tests
cat > tests/run.php <<'PHP'
<?php
define( 'ABSPATH', __DIR__ );
require __DIR__ . '/../includes/GiftMessage.php';
$ok = Giftly\GiftMessage::clean( '  hi  ' ) === 'hi';
echo $ok ? "ok
" : "FAIL
"; exit( $ok ? 0 : 1 );
PHP
cat > readme.txt <<'TXT'
=== Giftly ===
Stable tag: 1.2.0

== Changelog ==

= 1.2.0 - 2026-10-01 =
* New: Gift messages at checkout.
TXT
cat > docs/roadmap.md <<'MD'
---
horizon: 2026-12-31
sprint_length: 2w
updated: 2026-10-20
---
# Roadmap: Giftly

## Sprint 1 (2026-10-20 → 2026-11-02)

### R-1 Gift wrap option
- status: in-progress
- size: M
- why: most-requested feature in the support forum

## Sprint 2 (2026-11-03 → 2026-11-16)

### R-2 Gift message preview
- status: todo
- size: S
- why: shoppers can't see how the card will look

## Later

### R-3 Scheduled delivery date
- status: todo
- size: L
- acceptance: a shopper picks a delivery date at checkout and the merchant sees it on the order
- brief: docs/briefs/R-3-scheduled-delivery-date.md
MD
cat > docs/bugs/2026-11-05-checkout-crash-on-emoji.md <<'MD'
---
id: B-1
title: Checkout crashes when the gift message has an emoji
status: root-caused
severity: high
editions: [free]
found_in: 1.2.0
fixed_in:
branch:
pr:
created: 2026-11-05
---
# B-1 Checkout crashes when the gift message has an emoji
MD
mkdir -p docs/briefs
cat > docs/briefs/R-3-scheduled-delivery-date.md <<'MD'
---
item: R-3
title: Scheduled delivery date
status: ready
lang: en
author: pm
created: 2026-10-25
---
# R-3 Scheduled delivery date

## In one line
Shoppers choose the day their gift arrives, so birthday gifts stop arriving late.

## Problem
Support gets about 20 tickets a month from shoppers whose gift arrived after the birthday.

## What the user sees
1. At checkout, under the gift message, the shopper sees "Deliver on" with a date picker.
2. They pick a date; the order confirmation and the admin order screen show "Deliver on: <date>".

## Rules and edge cases
- The earliest date is 2 days from today.
- Merchants set blocked days (for example Sundays) in WooCommerce › Settings › Giftly; blocked days can't be picked.
- The date is optional; orders without one ship as usual.
- Works on the block checkout and the classic checkout.

## Out of scope
- Delivery time slots (morning/afternoon).
- Charging extra for a chosen date.

## Done when
- [ ] A shopper can pick a date at checkout (block and classic) and can't pick a blocked day or a date earlier than 2 days out.
- [ ] The chosen date shows on the order confirmation and the admin order screen.
- [ ] An order without a date checks out as before.

## Open questions
None
MD
git add -A && git commit -qm "chore: fixture"
