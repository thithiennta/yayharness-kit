---
id: BL-2
title: Board queue: run several items headless with gates
kind: deferred
status: done
from: P-10
affects: [P-10]
default:
decision: P-10, PR #103
created: 2026-12-02
settled: 2026-12-02
---
# BL-2 Board queue: run several items headless with gates

BS-6 step 5. `yayh board run <ids…>` would run each item with `claude -p "<next command>"`. Each run sits in its own tmux window so a dev can watch it or take over, at most N run at once, and each stops at a gate (after a brainstorm or plan) until a human decides. It would notify when a session is waiting or a PR opens.

It waited so the first version of P-10 stays a board and a launcher. It needs the session states from P-10 T2 and T3. It belongs in `plugins/yay/lib/session.sh` and the web board, behind a concurrency limit that respects branchpress ports and RAM, and it only takes explicit ids, never "all".

Built in P-10 as a queue of interactive tmux sessions rather than headless `claude -p`, so each run can still ask its skill's questions: those questions are the gates. `yayh session queue <ids>` (explicit ids only) starts items while fewer than `yayh session max` (3) work; a session waiting for you or done with its turn frees its slot. The web board (every 15 s) and the terminal board drain the queue.
