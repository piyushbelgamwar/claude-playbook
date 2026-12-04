---
description: Explain how this module is structured and how to work in it
argument-hint: "[optional area or question]"
disallowed-tools: Edit Write NotebookEdit
allowed-tools: Read Grep Glob Bash(git log *) Bash(git ls-files *)
---

Explain this module so a new teammate can work in it confidently.

Focus (optional): $ARGUMENTS

Do not modify files. Read the repo instead of guessing: README, CLAUDE.md, package.json, pom.xml or build.gradle, src layout, tests, and CI.

Cover, as they apply:

- What the module is for, and which systems it talks to (UI, other services, MySQL, S3, DynamoDB, OpenSearch)
- Top-level folder map and where a new feature or endpoint should go
- Frontend or backend conventions that are local to this module (and any exceptions to the team CLAUDE.md)
- How to run it locally, and the lint, test, and build commands
- How to run unit and E2E tests, including any special flags
- Important environment or config (without opening or quoting secret files)
- How changes are reviewed and merged

Keep the write-up concise and concrete, with file paths a new joiner can open. If something is unclear, say so rather than inventing it.

If a focus area was given, go deeper on that area and keep the rest brief.
