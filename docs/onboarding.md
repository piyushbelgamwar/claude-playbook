# Onboarding: Claude Code for this team

Use this with a new joiner, or as the agenda for a 60-minute team session.
The goal is that everyone starts Claude Code against the same rules,
commands, and checks — without editing every Java, Node, or Python repo.

## First-day setup (about 15 minutes)

Do this once on your machine. You do not need to change application repos.

1. Install Claude Code and sign in with the team account or method your
   champion names. Confirm with `claude --version`.
2. Clone this standards repo and run the user-level installer.

   macOS, Linux, WSL, or Git Bash:

   ```bash
   git clone <gitlab-url-for-claude-standards> ~/claude-playbook
   ~/claude-playbook/install.sh
   ```

   Windows PowerShell 5 or 7:

   ```powershell
   git clone <gitlab-url-for-claude-standards> $HOME\claude-playbook
   powershell -ExecutionPolicy Bypass -File $HOME\claude-playbook\install.ps1
   ```

   The clone can live somewhere other than `~/claude-playbook`; the
   installer detects its own directory.
3. Open any project in the terminal and run `claude`. On first launch,
   accept the workspace trust prompt.
4. Type `/` and check that team commands such as `/plan`, `/write-tests`,
   and `/review-mr` appear. They come from per-file links in
   `~/.claude/commands` into your clone. Stack rules (Angular, Java/Spring,
   SQL, AWS, tests) come from `~/.claude/rules/team-*.md` and load when Claude touches a
   matching file. Run `/skills` and check that `aws-core`,
   `aws-api-gateway`, and `kong-gateway` are listed (links in
   `~/.claude/skills/`). If `/skills` is not recognised, tell your champion
   which `claude --version` you have.
   On Windows, install Git for Windows first: the hooks are bash scripts
   and Claude Code runs them in Git Bash.
   Install `jq` too (`brew install jq`, `apt-get install jq`,
   `winget install jqlang.jq`); the installer and the secret guard use it.
5. Run `/cost` once so you know how to watch the $70 monthly budget later.

Personal preferences (editor, tone, extra allow rules) go in
`~/.claude/settings.json` (all projects; the installer keeps your own keys and
your values win), a project's `.claude/settings.local.json`, or a repo-local
`CLAUDE.local.md`. Do not commit the project-level files. (There is no
`~/.claude/settings.local.json`; Claude Code only reads `settings.local.json`
inside a project.)

If a specific repository needs its own commands or layout notes, copy the
matching template from `docs/repo-CLAUDE-java.md`, `docs/repo-CLAUDE-node.md`,
or `docs/repo-CLAUDE-python.md` into that repo as `CLAUDE.md`. This is
optional. Repos with a project package: a champion runs `scripts/install-project.sh <project> <repo>` once and commits the result.

Suggested MCP additions, when the project is ready for them: Playwright
for E2E, Figma if you build from designs, and GitLab or Jira if the team
has approved those connectors.

To leave the install: `~/claude-playbook/install.sh --uninstall` (or
`install.ps1 -Uninstall`).

Before a full-team rollout, walk through the one-week office pilot in
[pilot-checklist.md](pilot-checklist.md) with 2–3 developers.

## 60-minute team session

### 0–10 min — Why this exists

- One team, many Java / Node / Python repos, one shared standard.
- Each developer installs the standards once at the user level. Application
  repos do not have to change.
- The aim is faster delivery and a higher, more even coding bar, within
  the monthly Claude Code budget.

### 10–25 min — The repo and how a session starts

- Walk through `CLAUDE.md` (about 70 lines: decisions, workflow, Gotchas,
  never-do list) and `rules/` (the detail, loaded per file type).
- Show how `install.sh` / `install.ps1` links commands and agents file by
  file and skills folder by folder, adds one import block to your own `~/.claude/CLAUDE.md`, and
  merges `settings.json` (allow lint/test, deny secrets and destructive
  commands; session-start, secret-guard, and reviewer-guard hooks).
- Show that hooks use absolute paths into the clone, so they work in every
  project. Mention uninstall.
- Rules versus skills: a rule says what must hold in a file type and loads
  when Claude touches a matching file; a skill is a workflow for a kind of
  task (`/aws-core`, `/aws-api-gateway`, `/kong-gateway`) that Claude loads
  when the task matches, or that you call by name. None of them deploys,
  syncs a shared gateway, or changes a real AWS account: they end by
  handing you the commands to run.
- Show the secret guard: ask Claude to write `password: hunter2` into
  `application.yml` and watch it get refused.
- Be straight about limits: read [security-limits.md](security-limits.md).
  Deny rules and hooks are guardrails, not a sandbox.

### 25–45 min — Live workflow

Demonstrate one short, real task (a small fix or a test):

1. `/plan` or Plan Mode first; agree the approach.
2. Implement a small change.
3. `/write-tests` or the `ui-test-writer` / `java-test-writer` subagent.
   For AWS or gateway work, show the skill's checklist in action (for
   example "add an SQS handler for X" loads `aws-core`).
4. `/review-mr` before you push.
5. `/clear` before a second, unrelated task.

Contrast a vague prompt with a good one (see `docs/prompt-tips.md`).

### 45–55 min — Budget and quality habits

- Walk through `docs/cost-guide.md`: Sonnet by default, Opus only for hard
  problems, `/cost`, `/clear`, `/compact`, small context.
- Champions own changes to this repo. Everyone else proposes MRs.
- **Add a lesson the same day.** When Claude gets something wrong twice, or a
  review catches something it should have known, add one line under
  `## Gotchas` in that repo's `CLAUDE.md` through a normal MR. Module teams
  do not need to wait for this repo. If it is true everywhere, send an MR
  here (`CLAUDE.md` Gotchas or the matching `rules/*.md`).
- Keep a shared "prompt wins" channel. Review this setup every sprint.
- To update: get the latest files, then re-run the installer.

### 55–60 min — Questions and homework

- Each person runs first-day setup before the next standup.
- Champions confirm CODEOWNERS is filled in.

## Who to ask

The CODEOWNERS of `claude-standards` are the champions for this setup.
