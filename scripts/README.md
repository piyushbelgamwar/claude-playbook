# Scripts

## What is this folder?

Tools that deliver and check these standards. They are not Claude Code features:
you run them. Most people only need `install.sh` in the main
folder.

## What problem does it solve?

**Problem:** one system needs extra rules in its own repository, and a broken
skill folder is easy to miss.

**Solution:** one script installs the extra rules, another checks the skills.

| File | What it does |
| --- | --- |
| `install-project.sh` | Install a [project package](../projects/README.md) into one repository |
| `validate-skills.py` | Check every skill folder |
| `lib.sh` | Shared functions for the shell scripts |
| `*.jq` | Merge `settings.json` files for the installers |

## Example

```bash
./scripts/install-project.sh example /path/to/repo
python3 -I scripts/validate-skills.py
```

## How to add a script

Add the file, run `chmod +x`, support `--help`, add a test in
[tests/run.sh](../tests/run.sh), and check it with `shellcheck`.
