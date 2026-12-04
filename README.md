# claude-playbook

Shared Claude Code standards for the development and testing team.

This repository is the single source of truth for how we use Claude Code:
a short team `CLAUDE.md`, path-scoped `rules/`, permissions and hooks
(session start, secret guard, reviewer guard), slash commands,
subagents, and team skills (`aws-core`, `aws-api-gateway`, `kong-gateway`).
The usual way to adopt it is a **per-developer user-level install**. That
gives every Java, Node, and Python repo you open the same standards without
changing those repos.

## Start here (first-time users)

### 1. What you need

Claude Code (`claude --version`), `git`, and `jq` (`brew install jq`).

### 2. Install

Unzip the project into your home folder as `~/claude-playbook`, then:

```bash
cd ~/claude-playbook
./install.sh
```

Keep the folder there. The installer links to it, so moving or deleting it
breaks the setup. On Windows, run `install.ps1`.

### 3. Try it

Open a project and run `claude`. Then:

| Type | What happens |
| --- | --- |
| `/explain-module` | Claude explains the project |
| `/plan add a health check endpoint` | A plan first, no changes |
| `/review-mr` | Review of your changes |
| `/skills` | The team skills |

Learn in this order: [commands](commands/README.md),
[rules](rules/README.md), [hooks](hooks/README.md),
[agents](agents/README.md), [skills](skills/README.md),
[loop](loop/README.md), [MCP](mcp/README.md).

### 4. Take an update

There is no automatic update. When you get a new version:

```bash
mv ~/claude-playbook ~/claude-playbook-old   # keep the old one for now
unzip ~/Downloads/claude-playbook.zip -d ~
cd ~/claude-playbook && ./install.sh
```

Use the same folder name, then open a new session. If you changed files inside
the old folder, copy those changes across by hand. If your team keeps the
project in git, use `git -C ~/claude-playbook pull` and then `./install.sh`.

### 5. Keep your own CLAUDE.md

`CLAUDE.md` is the notes Claude reads at the start of a session.

| File | Put there | Replaced by an update? |
| --- | --- | --- |
| `~/.claude/CLAUDE.md` | Your habits for all projects | No |
| `<project>/CLAUDE.md` | Facts about that project, shared with the team | No |
| `<project>/CLAUDE.local.md` | Your private notes for that project (do not commit) | No |
| `~/claude-playbook/CLAUDE.md` | Team standards | **Yes** |

In `~/.claude/CLAUDE.md`, write **outside** the block between
`claude-standards:begin` and `claude-standards:end`. The installer manages that
block.

```markdown
# My preferences

- Explain in simple English.
- Show me the plan before changing more than one file.
```

How to maintain it:

- Run `/init` once in a project to get a first draft, then shorten it.
- Add a line when Claude makes the same mistake twice.
- Write specific lines: "Run `./mvnw -q test`", not "test well".
- Delete lines that are out of date. Keep each file short.
- Use `/memory` to open these files and `/context` to see what is loaded.
- Never write passwords or tokens in them.

### 6. Remove it

```bash
~/claude-playbook/install.sh --uninstall
```

## Quick start for developers

Do this once on your machine. You do not need to change any application
repository. **You need `jq`** (the installer and the secret guard use it):
`brew install jq`, `apt-get install jq`, or on Windows
`winget install jqlang.jq` (then open a new terminal). The installer runs
`jq --version` first and changes nothing if it does not work.

### macOS, Linux, WSL, or Git Bash

```bash
git clone <gitlab-url-for-claude-standards> ~/claude-playbook
~/claude-playbook/install.sh
```

The clone can live anywhere; `install.sh` detects its own directory.

### Windows (PowerShell 5 or 7)

```powershell
winget install jqlang.jq        # once; then open a new terminal
git clone <gitlab-url-for-claude-standards> $HOME\claude-playbook
powershell -ExecutionPolicy Bypass -File $HOME\claude-playbook\install.ps1
```

`install.ps1` uses the **same jq program** as `install.sh` for every
settings change, so both installers behave identically.

### What install does (and what it never touches)

- **`~/.claude/CLAUDE.md` stays yours.** The installer appends one managed
  block that imports this clone's `CLAUDE.md` (for example
  `@~/claude-playbook/CLAUDE.md`, using your real clone path). Your own
  text is kept; the first edit is backed up to `~/.claude/backup-<timestamp>/`.
  Uninstall removes only that block.
- **Commands and agents are linked one file at a time** into
  `~/.claude/commands/` and `~/.claude/agents/`. If you already have a file
  with the same name, yours wins and the installer says so. Files the team
  later removes are unlinked on the next run.
- **Skills are linked one folder at a time** into `~/.claude/skills/<name>`
  (a symlink to `skills/<name>/` in this clone; a copy where links are not
  possible, and a junction or copy on Windows). A skill folder you already
  have with the same name is kept and the installer says so. A team skill
  that is later removed is deleted on the next run only if the installer
  recorded it as its own.
- **Rules are copied** to `~/.claude/rules/team-<name>.md` (refreshed on
  every install run). They are flat `team-*.md`
  files rather than a `rules/team/` folder or a symlink because the docs
  only state that subfolders are discovered for *project* rules, and
  symlinks that point outside the working directory are treated as
  external imports (path-scoped rules in them do not load until approved).
  A plain copy avoids both questions.
- **`settings.json` is merged, and cleaned on every run.** Before each merge
  the installer removes the hooks it added earlier (anything pointing into
  this clone, and the auto-update hook of older versions) and the permission rules and
  top-level keys it recorded in `~/.claude/.claude-standards-install.json`,
  then merges the current team settings. So a renamed hook or a dropped
  allow rule disappears on the next run. Rules you already had before the
  first install are never recorded and so never removed. Your other keys
  and hooks are kept.
- Hook commands are rewritten to **absolute paths** in this clone.
- Upgrading from v1.1/v1.2 (whole-directory symlinks): the installer removes
  those symlinks, restores your backed-up originals, then installs as above.

Open a new Claude Code session and type `/` to see team commands such as
`/plan` and `/review-mr`.

### What the hooks do

All hook scripts are bash. On Windows, Claude Code runs shell-form hooks in
Git Bash, so Windows developers need Git for Windows installed (without it
Claude Code falls back to PowerShell, where these scripts will not run).

| Hook | When | Behaviour |
| --- | --- | --- |
| `session-start.sh` | session start | Tells Claude the branch and number of changed files, and warns if `jq` is not working. |
| `block-secrets.sh` | before `Write` / `Edit` | Blocks credential files (`.env`, `~/.aws/credentials`, keys), AWS key ids and secrets, PEM keys, real-looking AWS account ids, literal `*password` / `*secret` / `*api-key` / `*token` values in config files, Angular `environment*.ts` quoted literals, and long high-entropy literals in ts/js/java/kt code (not tests). `nosecret` in a comment suppresses a deliberate public value. Needs a **working** `jq` or `python3` (checked by running them); otherwise it **fails closed** with "no working JSON tool" (not a misleading parse error). |
| `readonly-reviewer-bash.sh` | before `Bash` | Only affects the `code-reviewer`, `aws-security-reviewer` and `event-flow-reviewer` subagents: plain read-only `git status/diff/log/show` only. |

No hook formats code or runs tests. How to use each hook, with examples, is in
[hooks/README.md](hooks/README.md).

**Limits.** Deny rules and these hooks reduce mistakes; they are not a
security boundary. Read [docs/security-limits.md](docs/security-limits.md)
before relying on them, and [docs/roadmap.md](docs/roadmap.md) for the
managed-settings and sandbox plan.

Optional per-repo notes (stack commands and placeholders only) live in
[docs/repo-CLAUDE-java.md](docs/repo-CLAUDE-java.md),
[docs/repo-CLAUDE-node.md](docs/repo-CLAUDE-node.md), and
[docs/repo-CLAUDE-python.md](docs/repo-CLAUDE-python.md). Copy one into a repo as
`CLAUDE.md` only when that repo needs local instructions. The project
package can carry its own template (next section).

### Per-repo project packages

Rules for **one system only** live in [`projects/<name>/`](projects/README.md),
not in the global `rules/`. The user-level install never installs them.

```bash
# copy it into one repo's .claude/ and commit the result
~/claude-playbook/scripts/install-project.sh example /path/to/repo
```

**AWS policy.** The shared `settings.json` has one `ask` rule for every
`aws` command, plus `awscurl` and `curl`/`wget` to `*amazonaws.com*` (that is
how OpenSearch is reached), and for `sam/cdk deploy` and `terraform
apply/destroy`. Read-only commands prompt too: that is the price of not
listing verbs (the v1.3.0 per-verb list missed `dynamodb batch-write-item`,
`transact-write-items`, `execute-statement`, `sqs purge-queue`,
`stepfunctions stop-execution`, `lambda add-permission`, `s3api copy-object`).
A project package can **deny** the AWS CLI (the example does), those HTTP patterns, and the deploy
commands. The deny on `Bash(aws *)` also blocks read-only calls; that is
deliberate (a deny cannot be approved from a prompt), so developers run
reads themselves and paste the output. The gaps that remain are in
[docs/security-limits.md](docs/security-limits.md), including Jenkins deploy
jobs and pipelines triggered via the Jenkins CLI or curl; real credentials
with read-only permissions remain the control that holds.

*Not verified:* whether `claudeMdExcludes` also stops an `@`-imported file
from loading; test it on one repo before relying on it.

### Team skills

Rules say what must hold in a file type; skills say **how to do a kind of
task** (a workflow with a checklist and reference pages). Claude loads a
skill by itself when a task matches its description, or you call it by
name. `/skills` lists what is installed.

| Skill | Use it for | It never does |
| --- | --- | --- |
| `/aws-core` | Java code that uses the AWS SDK v2 or runs in Lambda: clients and timeouts, idempotency, SQS/S3 event handlers, IAM policies, tests, read-only investigation | Change or deploy anything in a real AWS account; it hands the developer the commands to run |
| `/aws-api-gateway` | API Gateway (REST or HTTP API) in front of Lambda: choosing the API type, OpenAPI and IaC, CORS, gateway responses, timeouts, 4xx/5xx troubleshooting | Deploy a stage or change a live API |
| `/kong-gateway` | Kong config as code with decK: services, routes, plugins, `select_tags`, env substitution, offline validation, a local DB-less run | `deck gateway sync`/`apply` (settings ask) or `reset` (settings deny) against a shared gateway; secrets in files |

All three are generic. Project-specific skills go in
`projects/<name>/skills/<skill>/` and are shipped by `install-project.sh`;
a project skill may not reuse a shared skill's name. Before
adding or changing a skill, run `python3 -I scripts/validate-skills.py`
(frontmatter, name, description length, links, reference contents lines).

**Team decisions the skills leave open** (each skill says so where it
matters): whether LocalStack is allowed (it needs an auth token since
March 2026, and the free plan is for non-commercial use); which Kong image
and version the team runs (Kong stopped publishing open-source images after
3.9; `kong/kong-gateway` is the Enterprise image, so confirm whether a
licence is needed for local use); and whether to add Kong's own Claude Code plugin
(`/plugin marketplace add kong/ai-marketplace`, then
`/plugin install kong-konnect@ai-marketplace`). That plugin adds its own
decK skill and a hosted Konnect MCP server; champions should review it
first, and its MCP server should not be pointed at production.

### Uninstall

```bash
~/claude-playbook/install.sh --uninstall
```

```powershell
powershell -ExecutionPolicy Bypass -File $HOME\claude-playbook\install.ps1 -Uninstall
```

Uninstall removes the managed block from `~/.claude/CLAUDE.md`, the linked
command/agent files, the team skill links (or copies), the rule copies, the hooks that point at this clone, and
the permission rules and keys the installer recorded. Your own files, hooks
and rules (including rules you had before installing) stay.

If you are new to the team, also read [docs/onboarding.md](docs/onboarding.md).
Before a full rollout, run the one-week office pilot in
[docs/pilot-checklist.md](docs/pilot-checklist.md) with 2–3 developers.

## Versioning

- We follow [Semantic Versioning](https://semver.org/) and record changes
  in [CHANGELOG.md](CHANGELOG.md).
- Tag releases as `v1.0.0`, `v1.1.0`, and so on after merge to the default
  branch.
- To update a user-level install, get the latest files into your clone and run
  the installer again. There is no automatic update.
- Breaking changes (removed commands, tighter hooks that need follow-up,
  restructured import paths) bump the major version.

## What lives where

Each folder has a simple guide (what it is, what problem it solves, how to
create one, an example): [agents](agents/README.md),
[commands](commands/README.md), [skills](skills/README.md),
[rules](rules/README.md), [hooks](hooks/README.md), [loop](loop/README.md),
[MCP](mcp/README.md), [projects](projects/README.md), [docs](docs/README.md),
[scripts](scripts/README.md),
[tests](tests/README.md). [settings-explained.md](settings-explained.md)
explains `settings.json`.

```
claude-standards/
├── install.sh / install.ps1  User-level installer (primary adoption path)
├── CLAUDE.md                 Short team file: decisions, workflow, Gotchas
├── rules/                    Generic path-scoped rules (angular, java-spring, rest-api, sql-mysql, aws, aws-lambda-events, step-functions, testing)
├── projects/<name>/          Per-repo project packages (example): rules, docs, CLAUDE template, settings overlay
├── settings.json             Merged into ~/.claude/settings.json
├── commands/                 Slash commands (for example /plan, /review-mr)
├── agents/                   Subagents (read-only reviewers, test writers)
├── skills/<name>/            Team skills: SKILL.md + references/ (aws-core, aws-api-gateway, kong-gateway)
├── hooks/                    Session start, secret guard, reviewer guard (+ _common.sh)
├── loop/                     /loop example: check a Jenkins deployment
├── mcp/                      Browser tools: Chrome, DevTools, Playwright
├── docs/                     Onboarding, pilot checklist, prompt tips, cost guide, security limits, roadmap, repo templates
├── tests/run.sh              Test suite (bash tests/run.sh)
├── scripts/install-project.sh  Copy a project package into one repo 
├── scripts/validate-skills.py  Checks every skill folder (run by tests/run.sh)
├── scripts/lib.sh, merge-lib.jq, merge-user-settings.jq, install-settings.jq, install-marker.jq
├── CODEOWNERS
└── CHANGELOG.md
```

Claude Code conventions used here follow the current docs: `@path` imports
in `CLAUDE.md`, `.claude/rules/*.md` with `paths:` frontmatter,
`permissions.allow` / `permissions.deny` and hooks in `settings.json`
(`PreToolUse`, `SessionStart`; handler fields `type`, `command`, `async`, `timeout`,
`statusMessage`, and `shell` on Windows), slash command frontmatter
(`description`, `argument-hint`, `allowed-tools`, `disallowed-tools`,
`context: fork`, `agent`) with `$ARGUMENTS`, skill folders
(`skills/<name>/SKILL.md` with `name` and `description`, supporting files
linked one level deep), and subagent frontmatter
(`name`, `description`, `tools`, `disallowedTools`, `model`). See
[Claude Code memory](https://code.claude.com/docs/en/memory),
[settings](https://code.claude.com/docs/en/settings), and
[hooks](https://code.claude.com/docs/en/hooks).

## What you need to fill in

For the user-level rollout, only the clone URL and CODEOWNERS need to be
real:

- **CODEOWNERS** — change `@REPLACE_ME/claude-champions` to the GitLab
  users or group of your 2–3 champions.

Adjustable tool choices (Jest vs Karma, Maven vs Gradle, Flyway vs
Liquibase, and whether Playwright is present) stay in each repo's own
`CLAUDE.md` when you add one. They are not required for the user-level
install.

## Budget and prompting

Each teammate has a Claude Code budget of up to $70 per month. The shared
default model is Sonnet. See [docs/cost-guide.md](docs/cost-guide.md) and
[docs/prompt-tips.md](docs/prompt-tips.md).
