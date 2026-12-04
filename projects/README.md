# Projects

## What is a project package?

A folder with rules, settings and documents for **one system only**. It is not
installed for everyone. Only repositories that ask for it receive it.

## What problem does it solve?

**Problem:** one system has strict rules (for example, no AWS CLI at all). Put
in the shared folders, those rules would affect every team.

**Solution:** keep them in `projects/<name>/` and install them only where needed.

## Packages here

- [example/](example/README.md): a made-up package to copy.

## How to create one

Create `projects/<name>/` (lowercase letters, digits, `-` or `_`). Add only the
parts you need:

```text
projects/billing/
  README.md             what the package is for
  CLAUDE.template.md    starting CLAUDE.md for a repository
  settings.json         extra permissions
  rules/                path-scoped rules
  agents/  commands/  skills/  docs/
```

## Example

File `projects/billing/rules/billing-money.md`:

```markdown
---
paths:
  - "**/*Invoice*.java"
---

# Billing rules

- Use `BigDecimal` for money, never `double` or `float`.
- Store the currency next to every amount.
```

Install it into one repository, then commit the result there:

```bash
./scripts/install-project.sh billing /path/to/billing-repo
```
