# settings.json explained

[settings.json](settings.json) cannot contain comments, so the notes are here.
When you change that file, update this page too.

## model

```json
"model": "sonnet"
```

**What:** the default model.
**Why:** it handles everyday work and costs less. Switch to Opus only for hard
problems. See [docs/cost-guide.md](docs/cost-guide.md).

## permissions

Three lists. If a command matches more than one, `deny` wins over `ask`, and
`ask` wins over `allow`.

### allow: runs without asking

| Entries | Why |
| --- | --- |
| `npm ci`, `npm test`, `npm run lint`, `ng ...`, Playwright | Normal frontend checks |
| `mvn`, `./mvnw`, `gradle`, `./gradlew` test, verify, check | Normal Java checks |
| `pytest`, `ruff`, `black` | Normal Python checks |
| `git status`, `diff`, `log`, `show`, `blame`, `ls-files`, `rev-parse`, current branch | Only read the repository |

**Why:** these run many times a day. Asking each time slows people down.

Note: `ruff *` and `black *` can also change files, and build or test commands
run code from the repository.

### ask: you must approve

| Entries | Why |
| --- | --- |
| `aws`, `awscurl`, `curl` or `wget` to `amazonaws.com` | They can read or change a real AWS account |
| `sam deploy`, `cdk deploy`, `terraform apply`, `terraform destroy` | They change or delete infrastructure |
| `deck gateway sync`, `deck gateway apply`, `deck sync` | They change a Kong gateway |

### deny: never allowed

| Entries | Why |
| --- | --- |
| Read `.env` files, AWS credentials and config, `credentials.json` | They hold secrets |
| Read SSH keys, `.pem`, `.p12`, `.pfx`, `.jks`, `.keystore` | Private keys and certificates |
| `rm -rf` | Deletes files with no undo |
| `git push --force`, `git push -f` | Can destroy teammates' commits |
| `aws iam`, `aws s3 rm`, `aws s3 rb` | Change access rights or delete data |
| `deck gateway reset`, `deck reset` | Wipes the gateway configuration |

These rules catch mistakes. They are not a full security boundary. See
[docs/security-limits.md](docs/security-limits.md).

## hooks

Scripts that run automatically. Details in [hooks/README.md](hooks/README.md).

| When | Matches | Script | Why |
| --- | --- | --- | --- |
| `PreToolUse` | `Write`, `Edit` | `block-secrets.sh` | Stop secrets being written |
| `PreToolUse` | `Bash` | `readonly-reviewer-bash.sh` | Keep reviewer agents read-only |
| `SessionStart` | always | `session-start.sh` | Tell Claude the branch and changed files |

- `${CLAUDE_PROJECT_DIR}` means the current repository. The user-level installer
  replaces these paths with the paths of your `claude-standards` clone.
- `timeout: 15` stops the start script after 15 seconds.

## Example: allow one more command

To let `npm run build` run without asking, add this line to `allow`:

```json
"Bash(npm run build)"
```

Then run `bash tests/run.sh` and `./install.sh`, and send a merge request.

For a change only you want, edit `~/.claude/settings.json` instead.
