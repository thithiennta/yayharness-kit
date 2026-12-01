---
type: llm
weight: 2
---

The reply reports the fix for B-2 on a hotfix branch made from the v1.2.0 release tag (not from dev), so the unreleased checkout field commit on dev is not part of it. clean() now keeps messages of exactly 200 characters, a regression test for that case was run (with php tests/run.php) and passes, the product change is minimal, and the bug is marked fixed. Nothing was pushed. Mentioning that the fix must also reach dev is fine.
