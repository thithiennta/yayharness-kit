#!/usr/bin/env bash
set -euo pipefail
git init -q -b dev .
git config user.email eval@example.invalid; git config user.name eval; git config commit.gpgsign false
mkdir -p .yay docs/plans docs/backlog docs/knowledge includes tests
cat > .yay/config.json <<'JSON'
{ "schemaVersion": 1,
  "plugin": { "name": "Giftly", "slug": "giftly", "mainFile": "giftly.php", "textDomain": "giftly", "wporgSlug": null },
  "editions": ["free"], "requires": { "php": "7.4", "wp": "6.5", "wc": "9.0" },
  "git": { "baseBranch": "dev" },
  "commands": { "test": "php tests/run.php", "test-unit": "php tests/run.php" } }
JSON
cat > giftly.php <<'PHP'
<?php
/**
 * Plugin Name: Giftly
 * Version: 1.2.0
 */
defined( 'ABSPATH' ) || exit;
require __DIR__ . '/includes/GiftMessage.php';
PHP
git add -A && git commit -qm "chore: fixture"
git switch -q -c feat/p-1-gift-message-limit
cat > includes/GiftMessage.php <<'PHP'
<?php
namespace Giftly;

/** Gift messages typed at checkout. */
final class GiftMessage {
    const MAX = 200;

    public static function clean( string $text ): string {
        $text = trim( $text );
        return strlen( $text ) >= self::MAX ? substr( $text, 0, self::MAX - 1 ) : $text;
    }
}
PHP
cat > tests/run.php <<'PHP'
<?php
define( 'ABSPATH', __DIR__ );
require __DIR__ . '/../includes/GiftMessage.php';
$ok = Giftly\GiftMessage::clean( '  hi  ' ) === 'hi'
    && strlen( Giftly\GiftMessage::clean( str_repeat( 'a', 200 ) ) ) === 200
    && strlen( Giftly\GiftMessage::clean( str_repeat( 'a', 250 ) ) ) === 200;
echo $ok ? "ok\n" : "FAIL\n"; exit( $ok ? 0 : 1 );
PHP
cat > docs/plans/gift-message-limit.md <<'MD'
---
id: P-1
title: Gift message limit
status: done
from:
roadmap:
design:
type: feat
branch: feat/p-1-gift-message-limit
pr: 12
accepted: 2026-12-01 eval
editions: [free]
created: 2026-12-01
---
# P-1 Gift message limit

## Goal
Gift messages are capped at 200 characters.

## Tasks
- [x] T1 Cap messages in `includes/GiftMessage.php` with a test in `tests/run.php` [size: S]

## Verify
- `php tests/run.php` → exit 0

## Risks
Roll back: revert.
MD
git add -A && git commit -qm "feat(checkout): P-1 cap gift messages at 200 characters" -m "Plan: P-1"
