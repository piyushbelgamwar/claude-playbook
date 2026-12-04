---
paths:
  - "**/*.spec.ts"
  - "**/*.test.ts"
  - "**/*Test.java"
  - "**/*Tests.java"
  - "**/*IT.java"
  - "**/test_*.py"
  - "**/*_test.py"
  - "**/e2e/**"
  - "**/tests/**"
---

# Testing rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- Every behaviour change ships with tests. Bug fixes include a regression
  test that would have failed before the fix.
- Name tests after the behaviour, not the method (`shouldRejectExpiredToken`,
  not `testValidate3`). One logical case per test.
- Keep tests deterministic: no real network, no `Thread.sleep`, no reliance
  on clock or list order unless that is the behaviour. Use testdoubles,
  Testcontainers, or Playwright auto-waiting.
- Do not assert on incidental implementation details (exact log text, private
  method calls, generated identifiers) when a visible behaviour would do.
- Do not disable, skip, or narrow a failing test to make a pipeline green
  unless the skip is temporary, explained, and ticketed.
