# Commands

## What is a command?

A command is a saved prompt that you run by typing `/` and its name. The file
name is the command name: `plan.md` becomes `/plan`.

## Why use it?

- You type the long instructions once, not every day.
- Everyone in the team gets the same steps and the same output.
- A command can limit which tools Claude may use.

## What problem does it solve?

**Problem:** five developers ask for a new REST endpoint in five different
ways. One forgets tests, another forgets validation.

**Solution:** everyone runs `/new-endpoint`, which already lists the tests,
validation, DTOs and security rules.

```text
/new-endpoint GET /orders/{id} returns one order
```

## Commands in this folder

| Command | What it does |
| --- | --- |
| `/plan` | Makes a plan and waits for your approval. Cannot edit |
| `/explain-module` | Explains how a project is organised |
| `/new-component` | Creates an Angular standalone component |
| `/new-endpoint` | Adds a Spring Boot endpoint with tests |
| `/write-tests` | Writes unit or end-to-end tests |
| `/fix-a11y` | Finds and fixes accessibility problems |
| `/review-mr` | Reviews your changes with the `code-reviewer` agent |

## How to create one

1. Create `commands/<name>.md`.
2. Add the settings block at the top.
3. Write the prompt. Use `$ARGUMENTS` for the text typed after the command.
4. Run `./install.sh` again, start a new session, and type `/`.
5. Send a merge request.

| Setting | Meaning |
| --- | --- |
| `description` | Short text shown in the `/` menu |
| `argument-hint` | Reminder of what to type after the command |
| `allowed-tools` | Tools that run without asking you |
| `disallowed-tools` | Tools removed while the command runs |
| `context: fork` and `agent` | Run the command inside an agent |

For a command only you need, use `~/.claude/commands/`.

## Example

File `commands/explain-error.md`:

```markdown
---
description: Explain an error message and suggest a fix
argument-hint: "[paste the error]"
allowed-tools: Read Grep Glob
---

Explain this error in simple words: $ARGUMENTS

1. Find the code that causes it.
2. Say why it happens.
3. Suggest the smallest fix. Do not change files until I agree.
```

Run it: `/explain-error NullPointerException in OrderService`

## Command, skill or agent?

| Use | When |
| --- | --- |
| Command | **You** decide when to run it |
| [Skill](../skills/README.md) | **Claude** should load it by itself when the task matches |
| [Agent](../agents/README.md) | The job needs a separate helper with its own tools |
