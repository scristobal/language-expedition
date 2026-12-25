---
name: check-clean-checkout
description: Verify that the documented first run works from a fresh copy. Use after setup, dependency, packaging or cleanup changes, or to diagnose a build that only works locally.
---

# Check a clean checkout

Read [Development](../../../AGENTS.md#development) for the starting directory, tools, inputs and expected result.

1. Choose what to verify. For a release, use a fresh checkout of the exact revision. For work in progress, copy the declared inputs with pending edits into a new temporary directory. Include new inputs and flag any that would be missing from a fresh clone.
2. Start without prior outputs, personal settings or user data. Follow the documented setup and normal command in the copy. Watch for undeclared dependencies on local caches, sibling projects or skill scripts.
3. Open the result as a user would. Try one defining action from the [North Star](../../../AGENTS.md#approved-north-star-guidelines) or the documented first run if no guideline applies. For a package, use its contents outside the source tree. A successful build alone leaves this step unverified.
4. If cleanup changed, place disposable examples of data that must survive beside the outputs in the copy. Run cleanup there. Confirm the outputs disappear, the examples survive intact and the next run still works.

If only the original checkout works, compare inputs and environments at the first failing step. Report the discrepancy and the revision or pending changes you tested. When a fix is in scope, correct the dependency or setup instruction and repeat with a fresh copy.
