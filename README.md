# yayharness

The marketplace for **`yay`**, the shared Claude Code harness for YayCommerce WordPress plugins. The plugin lives in [`plugins/yay/`](plugins/yay/README.md), and the build plan and its progress are in [`PLAN.md`](PLAN.md).

**New to the team? Start with [`ONBOARDING.md`](ONBOARDING.md)**: install, the daily workflow, git rules and troubleshooting. For a worked example from roadmap to release, see [`docs/yay-workflow.md`](plugins/yay/templates/docs/yay-workflow.md) (every plugin repo gets a copy).

```bash
claude plugin validate .       # marketplace manifest
claude plugin validate plugins/yay
```

Working on the kit itself, two repo-local skills do the git work: **`/kit-ship`** takes the working tree to a merged PR on `main` (branch, CHANGELOG entry, validate, commit, PR, merge), and **`/kit-release`** releases a version (bump, dated CHANGELOG, PR, merge).
