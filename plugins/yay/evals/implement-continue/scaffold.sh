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

## Sprint 2 (2026-12-01 → 2026-12-14)

### R-2 Gift message preview
- status: in-progress
- size: S
- why: shoppers can't see how long their message may be
- acceptance: the field shows how many characters are left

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
git add -A && git commit -qm "chore: fixture"
git switch -q -c feat/p-1-character-counter
cat > docs/plans/2026-11-28-character-counter.md <<'MD'
---
id: P-1
title: Character counter under the gift message
status: in-progress
from: R-2
roadmap: R-2
design:
type: feat
branch: feat/p-1-character-counter
pr:
editions: [free]
created: 2026-11-28
---
# P-1 Character counter under the gift message

## Goal
Shoppers see how many characters they have left while typing a gift message, so they aren't surprised when it's cut. Done means the field shows "N characters left" and the readme lists it.

## Tasks
- [x] T1 Add `GiftMessage::remaining( string $text ): int` (MAX minus the cleaned length, never below 0) — `includes/GiftMessage.php` [size: S]
- [ ] T2 Show "%d characters left" as the field's description, from `GiftMessage::remaining( '' )` — `includes/Checkout.php` [size: S]
- [ ] T3 Add a changelog line "New: character counter under the gift message." — `readme.txt` [size: S] [risk: 1]

## Verify
- `php tests/run.php` → exit 0
- `php -l includes/Checkout.php` → exit 0
- On the checkout page, the gift message field shows "200 characters left" under it.

## Risks
- Wording only; roll back by reverting the branch.
MD
git add -A && git commit -qm "docs(plan): P-1 start character counter" -m "Plan: P-1"
python3 - <<'PY'
p='includes/GiftMessage.php'
s=open(p).read()
s=s.replace("""        return strlen( $text ) >= self::MAX""","""        return strlen( $text ) >= self::MAX""")
s=s.rstrip().rstrip('}').rstrip()+"""

    /** Characters left before MAX. */
    public static function remaining( string $text ): int {
        return max( 0, self::MAX - strlen( self::clean( $text ) ) );
    }
}
"""
open(p,'w').write(s)
PY
sed -i.bak 's/^- \[ \] T1/- [x] T1/' docs/plans/2026-11-28-character-counter.md 2>/dev/null; rm -f docs/plans/*.bak
git add -A && git commit -qm "feat(checkout): P-1 add GiftMessage::remaining()" -m "Plan: P-1"
