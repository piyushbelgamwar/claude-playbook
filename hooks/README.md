# Hooks

## What is a hook?

A hook is a script that Claude Code runs automatically at a fixed moment.
Rules and commands are advice that Claude reads. A hook is a real program that
always runs.

## The two scripts to know first

| Script | Who runs it | When |
| --- | --- | --- |
| [`install.sh`](../install.sh) | **You** | Once, to set up. Again after the team changes something |
| `session-start.sh` | **Claude Code** | Every time a session opens |

### 1. install.sh: set up once

```bash
~/claude-playbook/install.sh
```

It connects the team commands, agents, skills, rules, settings and these hooks
to your `~/.claude`. After that they work in every repository. To remove them:
`~/claude-playbook/install.sh --uninstall`.

It is not a hook. It lives in the main folder.

### 2. session-start.sh: runs by itself

It tells Claude the current branch, how many files are changed, and warns if
`jq` is not working. You do not run it. To see what it prints:

```bash
hooks/session-start.sh
```

```text
Git branch: main
Uncommitted files: 3
This is a shared branch. Suggest a feature branch before changing code.
```

**How it helps:** you do not have to explain where you are, and Claude is
reminded to use a feature branch.

## All hooks in this folder

| Script | Runs | What it does | How it helps you |
| --- | --- | --- | --- |
| `session-start.sh` | When a session opens | Reports branch, changed files, `jq` | Claude starts with the right context |
| `block-secrets.sh` | Before `Write` or `Edit` | Refuses to write secrets | A password or key does not end up in a file by mistake |
| `readonly-reviewer-bash.sh` | Before `Bash` | Keeps reviewer agents read-only | A review cannot change or push your code |
| `_common.sh` | Not a hook | Helper functions for `block-secrets.sh` | |

Hooks are guardrails, not a full security boundary. See
[docs/security-limits.md](../docs/security-limits.md).

No hook formats your code or runs your tests. Ask Claude to run lint and tests,
or run them yourself.

## How to use them to your advantage

- **Run `install.sh` once**, then forget about the setup.
- **Try the secret guard:** ask Claude to write `password: hunter2` into
  `application.yml`. The write should be refused.
- **Use `/review-mr` before you share code.** The reviewer cannot edit, so you
  decide what to change.
- **Add a hook when you repeat the same warning.** If something must never
  happen, a hook is stronger than a sentence in `CLAUDE.md`.

## How to create one

1. Write `hooks/<name>.sh` and make it executable: `chmod +x hooks/<name>.sh`.
2. Claude Code sends details as JSON on standard input.
3. Choose the exit code:
   - `0` allow and continue
   - `2` block; the text on standard error goes to Claude
4. Register it in [settings.json](../settings.json).
5. Add tests in [tests/run.sh](../tests/run.sh), run them, then `./install.sh`.

## Example: stop edits to old database migrations

File `hooks/protect-migrations.sh`:

```bash
#!/usr/bin/env bash
# Block changes to a migration file that already exists.
set -u

file=$(jq -r '.tool_input.file_path // empty')

if [[ "${file}" == */db/migration/* && -f "${file}" ]]; then
  echo "Do not change an existing migration. Add a new one." >&2
  exit 2
fi
exit 0
```

Add it to the existing `PreToolUse` list in `settings.json`:

```json
{
  "matcher": "Write|Edit",
  "hooks": [
    {
      "type": "command",
      "command": "${CLAUDE_PROJECT_DIR}/.claude/hooks/protect-migrations.sh"
    }
  ]
}
```

This short example needs `jq`.
