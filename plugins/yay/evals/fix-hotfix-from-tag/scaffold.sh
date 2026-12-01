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

## Sprint 1 (2026-11-17 → 2026-11-30)

### R-1 Gift wrap option
- status: in-progress
- size: M
- why: most-requested feature in the support forum

## Later

### R-3 Scheduled delivery date
- status: todo
- size: L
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
git add -A && git commit -qm "chore: release 1.2.0"
git tag v1.2.0
cat > includes/Checkout.php <<'PHP'
<?php
namespace Giftly;

/** The gift message field on the checkout form. */
final class Checkout {
    /** Field arguments for woocommerce_form_field(). */
    public static function field(): array {
        return array(
            'type'      => 'textarea',
            'label'     => __( 'Gift message', 'giftly' ),
            'maxlength' => GiftMessage::MAX,
        );
    }
}
PHP
git add -A && git commit -qm "feat(checkout): gift message field (unreleased)"
cat > docs/bugs/2026-11-28-message-loses-last-character.md <<'MD'
---
id: B-2
title: A 200-character gift message loses its last character
status: root-caused
severity: high
editions: [free]
found_in: 1.2.0
fixed_in:
branch:
pr:
created: 2026-11-28
---
# B-2 A 200-character gift message loses its last character

## Symptoms
A shopper types exactly 200 characters; the order shows 199. Reported by several shops on 1.2.0.

## Root cause
`includes/GiftMessage.php:11`: `clean()` caps with `>= self::MAX` and `substr( $text, 0, self::MAX - 1 )`, so a message of exactly MAX characters is cut by one, although the docblock says MAX is allowed. **Confidence: high.**

## Fix options
1. (recommended) `strlen( $text ) > self::MAX` and `substr( $text, 0, self::MAX )` in `includes/GiftMessage.php`.

## Regression test proposal
[unit] in `tests/run.php`: a 200-character message comes back unchanged.
MD
