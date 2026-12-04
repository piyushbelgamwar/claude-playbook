# Rules

## What is a rule?

A rule is a short list of standards for one kind of file. It has a `paths:` list.
Claude loads the rule only when it reads or edits a file that matches.

## Why use it?

- The main `CLAUDE.md` stays small.
- Java rules load for Java work, Angular rules for Angular work.
- Standards live in one place and are reviewed like code.

## What problem does it solve?

**Problem:** Claude builds SQL by joining strings, because nothing told it your
team's standard. Putting every standard in `CLAUDE.md` would load all of them in
every session and cost more.

**Solution:** `sql-mysql.md` says "parameterized queries only" and loads when
Claude opens a `.sql`, repository or migration file.

## Rules in this folder

| File | Covers |
| --- | --- |
| `angular.md` | Angular components, services, forms |
| `java-spring.md` | Java 17 and Spring Boot |
| `rest-api.md` | REST API design |
| `sql-mysql.md` | MySQL and migrations |
| `aws.md` | AWS infrastructure and IAM |
| `aws-lambda-events.md` | Lambda and event-driven code |
| `step-functions.md` | AWS Step Functions |
| `testing.md` | Tests |

The installer copies these to `~/.claude/rules/team-<name>.md`. They are copies,
so run `./install.sh` again after you change one.

## How to create one

1. Create `rules/<topic>.md`.
2. Start with `paths:`. Every pattern must be in double quotes.
3. Write short, specific rules. Only what Claude cannot guess from the code.
4. Run `bash tests/run.sh`, then `./install.sh`.
5. Send a merge request.

Do not name a project, partner or team here. Those belong in
[projects/](../projects/README.md).

## Example

File `rules/python.md`:

```markdown
---
paths:
  - "**/*.py"
---

# Python rules

- Add type hints to public functions.
- Use `logging`, not `print`, in application code.
- Never log passwords, tokens or personal data.
- Run `ruff check .` and `pytest -q` before saying the work is done.
```

If a rule seems ignored, open a matching file or ask Claude to apply
`rules/<name>.md`.
