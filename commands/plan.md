---
description: Produce an implementation plan and wait for approval before coding
argument-hint: "[task to plan]"
allowed-tools: Read Grep Glob
disallowed-tools: Edit Write NotebookEdit Bash
---

Produce an implementation plan for: $ARGUMENTS

Editing and shell tools (Edit, Write, NotebookEdit, Bash) are removed for this turn, so this is research and planning only. Use Read, Grep and Glob to research the codebase, then present a plan and wait for approval. The tools come back on your next message.

The plan should include:

1. Goal and constraints, including any assumptions you need confirmed
2. Approach, in a few short paragraphs, matching existing patterns
3. Files you expect to add or change
4. Test plan (unit, slice, E2E) and the commands you will run
5. Risks, especially schema changes, AWS permissions, auth, and breaking APIs
6. A suggested order of work, in small steps

Keep it short enough to review in a few minutes. If the task is too vague to plan, ask questions instead of inventing scope.

When the user approves, follow the plan and only then start coding.
