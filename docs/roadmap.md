# Roadmap (not implemented yet)

Nothing here ships in v1.4.0. It is the order we would do things in once the
user-level install has settled. Everything below was checked against the
Claude Code docs on 2026-12-02; re-check the linked pages before building.

## 1. Plugin marketplace on GitLab (replaces the git clone + installer)

- A plugin bundles commands, agents, skills and hooks. A GitLab repo can be a
  marketplace: developers run `/plugin marketplace add <full git URL>`, using
  the git credentials they already have for GitLab.
- For the whole team, managed settings can pre-register it with
  `extraKnownMarketplaces` and turn the plugin on with `enabledPlugins`
  (`plugin-name@marketplace-name`), so nobody has to run an installer.
- What it would replace: the symlinks (commands, agents and the skill
  folders under `skills/`, which are already plugin-shaped), and the hook
  path rewriting. What it would not replace: `CLAUDE.md` and `rules/`, which
  are memory files, not plugin components. Keep them shipped by the installer
  (or a short managed `CLAUDE.md`).
- Open questions to test first: plugin update behaviour (`autoUpdate`), how
  plugin hooks reference their own scripts, and whether a read-only reviewer
  agent can ship its own hook in a plugin.
- Kong publishes its own Claude Code marketplace (`kong/ai-marketplace`,
  plugin `kong-konnect`) with a decK skill and a hosted Konnect MCP server.
  If the team adopts it, add it through the same managed
  `extraKnownMarketplaces` / `enabledPlugins` route after a champion review,
  and decide whether our `kong-gateway` skill stays (it is the guardrail
  layer: no sync to shared gateways, no secrets in files).
- Docs: <https://code.claude.com/docs/en/plugin-marketplaces> and the
  "organization" / managed-settings pages.

## 2. Managed settings (the real enforcement layer)

Managed settings sit above user and project settings and cannot be overridden
by developers. Candidates, in priority order:

- `permissions.disableBypassPermissionsMode: "disable"` (and
  `permissions.disableAutoMode`) so nobody turns permission checks off.
- AWS write denies, for example `Bash(aws iam *)`, `Bash(aws s3 rm *)`,
  `Bash(aws s3 rb *)`, plus create/delete/put patterns for the services we
  use (DynamoDB, OpenSearch, S3, IAM). These are command-pattern rules, so
  they have the gaps described in [security-limits.md](security-limits.md);
  the durable fix is giving developers read-only AWS credentials.
- The same secret-file `Read` denies we ship in `settings.json`.
- Marketplace allowlist (`strictKnownMarketplaces`) once we use plugins.

Delivery is either a managed policy file on each machine or server-managed
settings; pick with IT. Neither is needed for the user-level install to work.

## 3. Sandbox

The sandbox gives OS-level limits on what shell commands can read, write and
reach on the network, which deny rules alone cannot do.

- macOS uses Seatbelt; Linux and WSL2 use bubblewrap (plus socat). Native
  Windows is not sandboxed.
- It covers shell commands and their child processes, not Claude's own Read
  and Write tools (those are governed by permission rules).
- Plan: pilot with a few developers, allow npm/Maven/Gradle registries and
  GitLab, deny the rest, then turn it on through managed settings.
- Docs: <https://code.claude.com/docs/en/sandboxing>.

## 4. Minimum Claude Code version

The docs do **not** give one minimum version for memory files, `rules/`,
skills or plugins as a group. They give per-feature notes, and the 2.1.x
numbers in them are recent. What we rely on, and the only versions the docs
state for it:

- `.claude/rules/*.md` with `paths:` and `~/.claude/rules/`: no version stated.
- Skills in `~/.claude/skills/<name>/SKILL.md` and `.claude/skills/`: no
  version stated in the skills page; check `/skills` on the office build
  (pilot checklist).
- Slash commands in `commands/`: still work, merged into skills; no version stated.
- Hook `Stop` event, `stop_hook_active`, `statusMessage`: no version stated.
- Hook field `onFailure`: v2.1.295 or later. We therefore do **not** use it.
- Subagent features we do not use have their own minimums (for example
  v2.1.198, v2.1.205, v2.1.296 for different options).

Practical rule: standardise on a recent release (`claude --version` /
`claude update`), and have one developer run the test checklist in
[onboarding.md](onboarding.md) on the oldest version in the team before each
release. Add a version check to the installer once the team settles on a floor.

## 5. GitLab Claude integration

Claude Code for GitLab CI/CD (an `@claude` mention in an issue or MR that
runs a job) is **in beta and maintained by GitLab**, not Anthropic. Support
goes through GitLab. Worth a pilot for MR review and small fixes once the
`/review-mr` agent is trusted, but do not make it a dependency.
Docs: <https://code.claude.com/docs/en/gitlab-ci-cd>.
