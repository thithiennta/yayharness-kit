---
id: BL-3
title: Open the board on a phone
kind: deferred
status: done
from: P-10
affects: [P-10]
default:
decision: P-10, PR #103
created: 2026-12-02
settled: 2026-12-02
---
# BL-3 Open the board on a phone

Dropped from the first version (BS-6, 2026-12-02). The web board listens on 127.0.0.1 behind a token, so phone access is only a layer in front of it. The two options are:
- **Tailscale.** `tailscale serve --bg 4387`, one free personal tailnet per person. It's private, the URL is fixed, and it needs the app on the phone.
- **Cloudflare Quick Tunnel.** The key goes in the URL fragment and is swapped for an HttpOnly cookie. Nothing needs installing on the phone, but it's public to anyone with the link, its URL changes on restart, and it has no uptime promise.

Either way, never use `tailscale funnel` or bind to 0.0.0.0. A phone layout for the kanban would come with it. The team has no domain, so a named Cloudflare Tunnel is out.

Built in P-10 with Tailscale: `yayh board --web --phone` runs `tailscale serve` (never funnel) and prints the tailnet https link. The server allows that host only for the Tailscale user signed in on the Mac, still needs the token, and stopping the board turns serving off. The board is live with every action; on the phone, answering goes through Remote Control.
