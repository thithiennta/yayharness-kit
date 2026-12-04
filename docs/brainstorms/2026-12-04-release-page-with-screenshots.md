---
id: BS-9
title: A release page with storefront shots, setting locations and before/after bug shots
status: decided
decision: New kit skill /yay:whats-new, built on the release UI check's throwaway sites
created: 2026-12-04
---
# BS-9 A release page with storefront shots, setting locations and before/after bug shots

## Problem
The user makes a "What's new" page for each release by hand with Claude. Two pages were accepted as the model: YayReviews 1.5.0 and YayPersonalize 1.0.0, both published as artifacts with `img/` screenshots. The boss sent this feedback on 2026-12-04:
- Show the **result**: how each feature looks on the storefront.
- In admin, a screenshot only needs to show **where the setting is**.
- For bugs: say **clearly what was wrong**, with the state **before and after the fix**.

What the two accepted pages have (read 2026-12-04):
- A title, a one-line lead, a Lite/Pro legend and "Click a screenshot to enlarge it".
- Jump chips near the top (`#editor`, `#panel` …).
- One H2 per feature with a tier tag (`Pro`, `Free & Pro`), one or two sentences for merchants, one cropped screenshot (`img/<name>.jpg`) and sometimes a settings path ("Settings → Review Actions → Store Reply → …").
- An end list, "Smaller improvements and fixes", text only, with "(Pro)" on some items. A footer names the theme the shots came from (Brandy).
- What's weak: most shots are admin screens, few storefront ones, and the fixes have no picture and no description of the bug.

What already exists in the kit:
- `/yay:changelog` writes `docs/releases/<version>.md` (New / Improved / Fixed, in merchant language) from git (`skills/changelog/SKILL.md:48`). It has the text, but no screenshots and no site.
- `/yay:release` builds the zip, and `yayh release ui` installs **the built zip** on a throwaway wp-env site and takes screenshots (`skills/release/SKILL.md:58`, `templates/release/*.spec.ts`).
- Plans carry Verify checks (which screen to look at), bugs (B-n) carry repro steps, and e2e specs are tagged with the P-n or B-n they prove.
- `yay-qa` (a personal skill, outside the kit) keeps the last accepted release's screenshots. The kit can't depend on it.

The user's answers on 2026-12-04:
- It lives **in the kit** (`/yay:*`), so devs on all 13 repos can make the page.
- The language is a setting, **English by default** (the accepted pages are written for merchants).
- The "before" shot of a bug comes from **running the previous release again**, not from old images.

## Direction
**A new kit skill, `/yay:whats-new [<version>] [--lang=<code>]`, that turns the release notes into a page with three kinds of picture per item and publishes it as a private artifact.** Size M.

1. **Items.** Read `docs/releases/<version>.md` (run `/yay:changelog` first if it's missing). Tie each New/Improved line to its plan or brief (P-n/R-n), and each Fixed line to its bug (B-n), through the commit trailers. Tier tags (Pro, Free & Pro) come from the plan or the edition the code lives in.
2. **Two sites**, both throwaway wp-env like `yayh release ui`, same theme (the repo's showcase theme, Brandy by default) and the same seed data:
   - **new**: the zip from the bundle (or `yayh build`);
   - **old**: the zip built from the previous release tag (a temporary worktree at the tag).
3. **Each feature:**
   - **The main shot is the result**, what the shopper or merchant sees: a product, cart, checkout, My Account page or an email. The plan's Verify checks say which page and what state to reach. Crop it to the part that changed.
   - **A small admin shot** that only shows where to turn it on: the settings screen with a red box around the setting, plus the path line ("YayReviews → Settings → Review Limit").
   - An admin-only feature (a reply popup, an order screen) takes the admin screen as its main shot.
4. **Each bug:**
   - A plain sentence on what went wrong, written from the merchant's side ("With two orders, the review form showed only for the first one"), and how you ran into it.
   - Follow the B-n repro steps (or its regression spec) on **both** sites, and put the shots side by side: **Before (1.4.2)** and **After (1.5.0)**.
   - A bug you can't see (a PHP warning, a wrong total) gets the before/after as text, or a shot of the notice or the number.
5. **Page:** the accepted layout (lead, legend, jump chips, one section per feature, a lightbox) with the new parts: result shot, "Where to turn it on" with the small shot, a "Fixed" section of before/after cards, and the theme footer. Write `release/whats-new/<version>/index.html` + `img/`, publish with `publish_files` (private), and report the link.
6. **Language:** `--lang`, default from config (`release.notesLang`, `en`). The text is written in that language; screenshots stay as the site shows them.

Why this one:
- The text already exists (`/yay:changelog`), and so does the site machinery (`yayh release ui`). The new work is only the shots and the page.
- Every repo has the same inputs (plans with Verify, bugs with repro steps, a release tag), so it works the same way for every plugin in the kit.
- Re-running the old tag gives a real "before" for every bug, even when nobody took a picture at the time.

What would change my mind:
- If reaching the right storefront state from Verify checks fails for most items (complex carts, checkout rules), lean on the e2e specs tagged with the P-n instead, and make a missing spec the thing the skill reports.

## Discarded
- **Add screenshots to `/yay:changelog`.** Changelog only reads git; adding sites and browsers would make every changelog run slow.
- **Build it on `yay-qa`'s baseline.** It's a personal skill that isn't in the kit, so devs wouldn't have it.
- **Before shots from the bug report or ticket.** Many bugs have none, and the user chose a real run on the old version.
- **One shot per feature, as in the accepted pages.** That is what the boss's feedback is about: admin-only pictures don't show the result.

## Risks and edge cases
- **Getting to the right state.** Some storefront states need orders, coupons or a logged-in customer. When the skill can't reach the state, it stops and asks for the steps instead of shooting the wrong page.
- **The old tag can't be built** (an old toolchain or a missing dependency). Then the bug gets text before/after and the report says why.
- **A bug the old version can't show** (it depends on data the seed doesn't have). Same as above: text, and name the reason.
- **Theme look.** Shots come from one theme. The footer says which one, as the accepted pages do.
- **Size and time.** Two sites plus a browser for every item. Run one plugin's version at a time, and reuse the release bundle's site when `--keep-site` left it.
- **Private data.** Seed data only. Never shoot a real store or a real customer.

## Open questions for the plan
- Skill name: decided 2026-12-04, `/yay:whats-new` (the user).
- Where the page's HTML template and CSS live (`templates/whats-new/`), and whether it copies the accepted pages' look exactly.
