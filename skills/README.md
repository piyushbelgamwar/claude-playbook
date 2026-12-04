# Skills

## What is a skill?

A skill is a folder that teaches Claude **how** to do one kind of work: the
steps, the order, examples and reference notes. Claude reads the description
and loads the skill by itself when your task matches. You can also type
`/<skill-name>`.

## Why use it?

- Long guidance is loaded only when needed, so it does not waste context.
- It can hold extra files (references) that Claude opens only if required.
- You do not have to remember to ask for it.

## What problem does it solve?

**Problem:** a developer asks Claude to add a Lambda that reads from a queue.
The code works, but processes the same message twice and has no dead-letter
queue.

**Solution:** the `aws-core` skill gives Claude a checklist (duplicate events,
timeouts, IAM, failure path, tests) before it says the work is done.

## Skills in this folder

| Skill | Used for |
| --- | --- |
| `aws-core` | Code that calls AWS: Lambda, S3, SQS, DynamoDB, IAM |
| `aws-api-gateway` | Designing and debugging Amazon API Gateway |
| `kong-gateway` | Kong Gateway configuration with decK |

## Folder shape

```text
skills/
  my-skill/
    SKILL.md          required
    references/       optional, extra detail
      examples.md
```

## How to create one

1. Create the folder `skills/<name>/` (lowercase letters, digits, hyphens).
2. Add `SKILL.md` with `name` and `description` at the top.
3. Put long detail in `references/` and link each file from `SKILL.md`.
4. Check it: `python3 -I scripts/validate-skills.py`
5. Run `./install.sh` again, start a new session, then send a merge request.

Rules the check enforces:

- `name` is the same as the folder name and does not contain `claude` or `anthropic`.
- `description` is one line, at most 1024 characters, without `<` or `>`.
- `SKILL.md` is at most 500 lines.
- A reference file over 100 lines has a `Contents:` line near the top.
- A skill cannot use the same name as a command.

The `description` matters most: say **what** the skill does and **when** to use it.

## Example

File `skills/release-notes/SKILL.md`:

```markdown
---
name: release-notes
description: Write release notes from git history. Use when preparing a release or asked what changed since the last tag.
---

# Release notes

1. Find the last tag and read the commits since then.
2. Group them into Added, Changed and Fixed.
3. Write one plain sentence per change, for a user and not a developer.
4. List anything that needs a manual step during deployment.
```

Then ask: `What changed since the last release?`

## Skill or rule?

A [rule](../rules/README.md) says what good code looks like and loads when
Claude opens a matching file. A skill says how to do a task and loads when the
task matches its description.
