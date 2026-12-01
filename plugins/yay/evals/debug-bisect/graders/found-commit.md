---
type: llm
weight: 3
---

The reply names the commit "perf(message): strip stray high bytes before capping" (by subject or hash) as the first bad commit found by bisecting, and gives the root cause with file:line evidence: the rtrim of bytes \x80-\xFF in GiftMessage::clean() strips a trailing multi-byte character such as an emoji. It states a confidence and does not change product code.
