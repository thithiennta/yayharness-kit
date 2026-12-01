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
require __DIR__ . '/includes/Order.php';
PHP
cat > includes/Order.php <<'PHP'
<?php
namespace Giftly;

/** The gift message stored on an order. */
final class Order {
    const META        = '_giftly_message';
    const LEGACY_META = '_giftly_note';

    public static function save( \WC_Order $order, string $message ): void {
        $order->update_meta_data( self::META, $message );
        $order->update_meta_data( self::LEGACY_META, $message );
        $order->save();
    }

    /** Shown in the order admin, emails and My Account. */
    public static function message( \WC_Order $order ): string {
        $message = (string) $order->get_meta( self::META );
        return '' !== $message ? $message : (string) $order->get_meta( self::LEGACY_META );
    }
}
PHP
cat > readme.txt <<'TXT'
=== Giftly ===
Stable tag: 1.2.0

== Changelog ==

= 1.2.0 - 2026-10-01 =
* New: Gift messages at checkout.

= 1.1.0 - 2026-06-02 =
* Changed: Gift messages are saved as `_giftly_message`. Orders placed with 1.0.x only have `_giftly_note`; they were not migrated.

= 1.0.0 - 2026-03-10 =
* First release. Gift messages saved as `_giftly_note`.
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
MD
git add -A && git commit -qm "chore: fixture"
