# What the guardrails do and do not stop

The hooks and deny rules in this repo catch mistakes and obvious misuse.
**They are not airtight.** Do not describe them to the team as a security
boundary, and do not give Claude credentials you would not be comfortable
seeing misused.

## Known gaps

| Guardrail | What slips past it |
| --- | --- |
| `Bash(rm -rf *)` deny | `rm -fr x`, `rm -r -f x`, `/bin/rm -rf x`, `find x -delete`, a script that deletes, `bash -c 'rm -rf x'`. Bash deny rules match the command text; the docs say they are not a security boundary. |
| `Bash(git push --force *)` / `-f` deny | `git -C . push --force`, `git push origin +main`, `sh -c "git push -f"`, aliases. |
| `Bash(aws iam *)`, `aws s3 rm/rb` deny | Other write commands (`aws dynamodb delete-table`, `aws s3api delete-bucket`), `bash -c`, a script, an SDK call from test code. |
| `Bash(aws *)` ask (shared settings), deny (strict project packages) | One rule covers every `aws` verb, so no write verb can be missed. It matches the command text only: `bash -c "aws ..."`, `env aws ...`, a wrapper script, an absolute path (`/usr/local/bin/aws`) or `python`/`node` code using boto3 or the AWS SDK are not matched. In shared settings it also prompts on read-only `aws` commands (cost of not listing verbs). In those repos the deny is deliberate for reads too: a deny cannot be approved from a prompt, so developers run `aws s3 ls` and similar themselves. |
| `Bash(sam deploy *)`, `Bash(cdk deploy *)`, `Bash(terraform apply *)`, `Bash(terraform destroy *)` ask (shared), deny (strict project packages) | The trailing `*` also matches the bare command (`sam deploy` with no arguments). Wrappers, absolute paths, `bash -c`, and other tools (`serverless deploy`, `pulumi up`, a Makefile target that deploys) are not matched. |
| `Bash(deck gateway sync *)`, `apply`, `deck sync` ask; `Bash(deck gateway reset *)`, `deck reset` deny | Command text only: `bash -c "deck ..."`, an absolute path, a wrapper script or Makefile target, `kong2kic` output applied with `kubectl apply`, and direct Admin API writes (`curl -X POST/PUT/PATCH/DELETE` to port 8001 or a Konnect API) are not matched. Rules with a trailing ` *` also match the bare command. The `kong-gateway` skill tells Claude not to write to a shared gateway at all; admin credentials for shared gateways should not be in the environment Claude runs in. |
| Skills | Instructions, not controls. A skill shapes what Claude does when it loads; it blocks nothing. A skill may not load for a task its description does not match. If you already have a skill folder of the same name in `~/.claude/skills/`, the installer keeps yours and does not install the team one (it warns). Personal skills also take precedence over a module's synced `.claude/skills/` copy of the same name. |
| Jenkins / CI deploys | A deny rule only applies to Claude's Bash tool. A Jenkins deploy job, and a pipeline triggered via the Jenkins CLI or curl (or `gh workflow run`, a GitLab trigger token, and so on), is not covered. Deploys are expected to go through those pipelines, not from a laptop. |
| `curl`/`wget` to `*amazonaws.com*` ask/deny, `awscurl` | OpenSearch domains are called over HTTPS, not through the `aws` CLI. The pattern needs the host in the command text: a URL held in a variable or file, `httpie`/`http`, `python -c "requests..."`, a custom domain name, or a VPC endpoint not under `amazonaws.com` are not matched. SigV4-signing tools other than `awscurl` are not covered either. |
| `Read(**/.env)` and credential-file denies | They stop the Read tool. Best-effort for Grep and Glob. A shell command (`cat .env`, `grep -r PASSWORD .`, `bash -c 'cat ~/.aws/credentials'`) is not a Read. |
| `block-secrets.sh` | Only sees `Write` and `Edit` content. Not a file created by a shell command (`echo KEY=... > f`, `sed -i`, a build script) or a notebook edit (NotebookEdit's input fields are not documented in the hooks reference, so we do not parse them). Pattern based: a secret in an unusual format, or a password in a `.json` / `.xml` / `.env`-like file with another name, is not caught. |
| `block-secrets.sh` on code | In `environment*.ts` it flags quoted literals of 8+ characters on key/secret/token/password-style keys. In other ts/js/java/kt **non-test** code it flags only quoted literals of 20+ characters that mix letters and digits (to avoid false positives), so shorter or purely alphabetic secrets, secrets built by concatenation, and values in test directories are not caught. Public values (a Firebase web `apiKey`) need `nosecret` in a comment on the line. |
| `block-secrets.sh` scope | Applies in **every** repo, including non-team ones, by design (it only refuses to write secrets). It stands down only where the repo carries its own synced copy. |
| Installer record | Rules the team ships are removed on a later run only if the marker `~/.claude/.claude-standards-install.json` recorded them. An install made by v1.2.0 or older has no record, so rules it merged earlier stay until you remove them by hand. |
| `disallowed-tools` on `/plan` | Removes the listed tools for that turn. It does not cover MCP tools, and we have not verified whether it carries into subagents Claude spawns. Plan Mode is the stronger option. |
| `readonly-reviewer-bash.sh` | Limits reviewer subagents' Bash to read-only git. A guardrail written as a command-text check, so the same caveat applies; reviewers also have no Edit/Write tools. |
| Path-scoped `rules/` | Load when Claude reads or edits a matching file. Work on something with no matching file (a new directory, a question) and a rule may not load. |

## What actually enforces things

1. **Credentials.** Give developers read-only AWS access for local work. Never
   put production credentials in the environment Claude runs in. This is the
   only control that holds regardless of what any tool does.
2. **Sandbox.** OS-level limits on shell commands (filesystem and network).
   Not available on native Windows. See [roadmap.md](roadmap.md).
3. **Managed settings.** Org-level deny rules and
   `disableBypassPermissionsMode`, which developers cannot override.
   See [roadmap.md](roadmap.md).
4. **Review.** MR review and CI remain the control for what reaches `main`.

## If you find a bypass

Treat it as a gap in the list above, not a user error. Add a line to this
file and, if it is cheap to close, a test in `tests/run.sh`.
