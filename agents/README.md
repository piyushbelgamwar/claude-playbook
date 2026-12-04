# Agents

## What is an agent?

An agent (also called a **subagent**) is a helper Claude with one job. It has
its own instructions, its own list of allowed tools, and its own fresh memory.
The main Claude gives it a task, and the agent sends back only the result.

Think of it as a specialist in your team: a reviewer, a test writer, a
security checker.

## Why use it?

- **Focus:** it follows one clear checklist.
- **Clean context:** the files it reads do not fill up your main chat.
- **Safety:** you can remove tools. A reviewer with no `Edit` tool cannot edit.
- **Fresh view:** it has not seen your chat, so it does not share your assumptions.

## What problem does it solve?

**Problem:** you ask Claude to build a feature, then ask the same chat to
review it. It tends to agree with its own work, and may "fix" things while you
only wanted a review.

**Solution:** the `code-reviewer` agent starts fresh, can only read, and returns
a list of blocking issues.

## Agents in this folder

| Agent | Job | Can edit? |
| --- | --- | --- |
| `code-reviewer` | Review a diff against team standards | No |
| `aws-security-reviewer` | Check IAM, S3, DynamoDB, OpenSearch, secrets | No |
| `event-flow-reviewer` | Check retries, dead-letter queues, idempotency | No |
| `java-test-writer` | Write or fix JUnit 5 tests | Yes |
| `ui-test-writer` | Write or fix Playwright tests | Yes |

## How to use one

Claude picks an agent from its `description`, or you name it:

```text
Use the code-reviewer agent to review my changes.
```

## How to create one

1. Create one Markdown file: `agents/<name>.md`.
2. Add the settings block at the top (between the `---` lines).
3. Write the instructions below it.
4. Run `./install.sh` again, then start a new Claude Code session.
5. Send a merge request so the team gets it.

| Setting | Required | Meaning |
| --- | --- | --- |
| `name` | Yes | Must match the file name |
| `description` | Yes | When to use it. Claude reads this to choose |
| `tools` | No | Tools it may use. Without it, it gets all of them |
| `disallowedTools` | No | Tools it must not use |
| `model` | No | For example `sonnet` or `opus` |

For an agent only you need, put the file in `~/.claude/agents/`. For one
repository only, use that repository's `.claude/agents/`.

## Example

File `agents/sql-reviewer.md`:

```markdown
---
name: sql-reviewer
description: Review SQL and migration files for risky changes. Use when a change touches a .sql file or a database migration.
tools: Read, Glob, Grep
model: sonnet
---

You review database changes. Do not edit files.

Check for:

- DROP or TRUNCATE
- SQL built by joining strings with user input
- A new query on a column that has no index

Report each problem with the file, the line, why it matters, and a fix.
```

Then ask: `Use the sql-reviewer agent on my migration.`

Note: the read-only Bash guard (`hooks/readonly-reviewer-bash.sh`) names the
reviewer agents one by one. If a new reviewer has the `Bash` tool and must stay
read-only, add its name to that hook.
