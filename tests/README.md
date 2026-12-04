# Tests

## What is this folder?

`run.sh` tests this repository: installers, hooks, rules, agents and skills.

## What problem does it solve?

**Problem:** a small change to a hook or installer breaks every developer's
setup after the next release.

**Solution:** run the tests before you share the change.

## Run

```bash
bash tests/run.sh      # exit code 0 means everything passed
```

It needs `bash`, `git`, `jq`, `python3` and the usual Unix tools. The PowerShell
checks are skipped if `pwsh` is not installed.

## How to add a test

Add a line to `run.sh` using one of its helpers.

## Example

```bash
is_true  "plan command exists"    test -f "${ROOT}/commands/plan.md"
is_false "no .env file is shipped" test -e "${ROOT}/.env"
expect   "install.sh shows help" 0 "${ROOT}/install.sh" --help
```
