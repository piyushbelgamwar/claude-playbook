# Example project package

A small, made-up package to copy when you create your own.

Install it into one repository, then commit the result there:

```bash
./scripts/install-project.sh example /path/to/repo
```

The repository records it in `.claude/standards-project`. To take it out:
`./scripts/install-project.sh --remove example /path/to/repo`.

It adds one rule, a short design note, a starting `CLAUDE.md` and settings that
**deny** the AWS CLI and deploy commands in that repository.
