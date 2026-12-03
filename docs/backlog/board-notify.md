---
id: BL-4
title: Notify on the desktop when a session needs you
kind: deferred
status: open
from: P-10
affects: [P-10]
default:
decision:
created: 2026-12-02
---
# BL-4 Notify on the desktop when a session needs you

Split from P-10 (2026-12-02). The board already marks a session that asks a question or a permission (`waiting`) and shows what it asks, but you only see it with the board open. An opt-in, per-machine setting (for example `yayh config set board.notify true`) would show a macOS notification such as "R-2 needs your answer" when `session-track.sh` moves a session to `waiting`. It was kept apart because people want different things here, and it needs macOS's notification permission (`osascript` or `terminal-notifier`). It must stay non-blocking and under the hook's 100 ms budget, so the notification should be fired in the background.
