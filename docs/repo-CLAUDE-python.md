# Module instructions (Python)

Team-wide Claude Code rules already apply from the user-level install
(`~/.claude/CLAUDE.md`). Use this file only for what is local to this
repository. Drop it in as `CLAUDE.md` at the repo root if you want
Claude to see these commands automatically.

## This repository

- Name:
- Python version:
- Package manager: pip | poetry | uv | pipenv | other
- Framework: FastAPI | Django | Flask | other | none

## Commands

Confirm or replace these defaults.

- Install: `python -m pip install -e .[dev]` or `poetry install` or `uv sync`
- Tests: `pytest`
- Lint: `ruff check .`
- Format: `black .` (or `ruff format .` if this repo uses Ruff for formatting)

Run the same tools via `python -m pytest`, `python -m ruff`, or
`python -m black` when the executables are not on `PATH`.

## Layout and local rules

- Source package:
- Tests:
- Virtualenv / tool versions (`.python-version`, `pyproject.toml`):
- Anything that differs from the team standards:

-

## Gotchas

One line each, specific and learned the hard way. Add yours through a normal
MR the same day Claude (or a reviewer) hits the problem; you do not need to
wait for the claude-standards repo. Delete lines Claude follows without being
told.

-
