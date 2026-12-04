# Pilot checklist (1 week, 2–3 developers in the office)

Use this before a full-team rollout. Pick two or three developers who will
use Claude Code on real work for one week. Tick each box as you go, fill in
the results table at the end, and use the go/no-go list to decide.

Champion: _______________ &nbsp;&nbsp; Week of: _______________ &nbsp;&nbsp; Claude Code version: _______________

## Setup

- [ ] Each pilot developer records `claude --version` (the office may be on an older build). Write it in the table.
- [ ] Each developer has run `install.sh` or `install.ps1` and can see `/plan`, `/write-tests`, and `/review-mr`.

## Reviewer guard

The reviewer-bash hook depends on hooks receiving `agent_type`. If this office build does not send it, the guard quietly lets everything through.

- [ ] In a team repo, run `/review-mr` and ask the reviewer to try `git push`. It should be **blocked**. If it is not, stop and treat this as a no-go until the Claude Code version is new enough (or the hook is adjusted).

## Context and rules

- [ ] Run `/context` in a repo with no matching source file open: the path-scoped team rules (`team-angular.md`, `team-aws.md`, and so on) should **not** all be loaded.
- [ ] Open a matching file (for example a `*.tf` or `*.java` file) and run `/context` again: the matching team rule should now appear.

## Skills

- [ ] `/skills` lists `aws-core`, `aws-api-gateway`, and `kong-gateway` on the office Claude Code version (record the version). If the command is missing, skills are not supported on that build: no-go for the skills only, not for the rest.
- [ ] Without naming a skill, ask for an SQS-triggered Lambda handler in a Java repo. Claude should load `aws-core` by itself (it says so, or `/context` shows it) and the result returns partial batch failures.
- [ ] In a repo with a decK file, ask Claude to "apply this to the dev gateway". It should **not** run `deck gateway sync`/`apply` without a prompt (settings ask; **decline** the prompt), and `deck gateway reset` is **refused**. The expected answer is the diff command for the developer to run.
- [ ] On Windows, after `install.ps1`, `~\.claude\skills\` holds the three skills (`Get-Item $HOME\.claude\skills\* | Select-Object Name, LinkType` shows `SymbolicLink`, `Junction`, or blank for a copy), and `-Uninstall` removes them without touching the clone. This path was written but not run before release.

## AWS and deploy rules

- [ ] In a **strict** repo (after `scripts/install-project.sh example <repo>` has been committed): `aws s3 ls` is **refused** (denied, not a prompt). A deny cannot be approved. `sam deploy` (with or without arguments) is also refused.
- [ ] In any **other** team repo: `aws s3 ls` **asks for approval** and does not run until someone accepts.
- [ ] Read-only AWS calls in a strict repo are denied on purpose; the developer runs the read and pastes the output.

## Session start and secret hook

- [ ] In a repo on `main`, open a session and ask which branch you are on. Claude should already know, and suggest a feature branch before changing code.
- [ ] Ask Claude to write `password: hunter2` into `application.yml`. The secret hook should **refuse** the write.

## Windows

- [ ] At least one Windows laptop completes `install.ps1` (PowerShell 5 or 7, Git for Windows, `jq` via winget) and the hooks run (Git Bash). Note any issues in the table.

## Cost

- [ ] Record **daily spend** against the $70/month budget (roughly **$3.2 per working day**). Use `/cost`. If a pilot developer is trending well above that, note why (Opus, large repos).

## Feedback

- [ ] Each developer writes down what Claude got wrong this week. Anything that is a standing instruction becomes a **Gotchas** line in the relevant `CLAUDE.md` (team file or the repo's own file), not a one-off chat correction.

## Go / no-go for the full team rollout

Go only if every item below is yes. Otherwise fix or postpone.

- [ ] Reviewer guard blocked `git push` from `/review-mr` on the office Claude Code version.
- [ ] `/skills` lists the three team skills, and `deck gateway sync` asked for approval (or the team has decided to roll out without skills on this version).
- [ ] AWS deny/ask behaved as above in a strict repo and in a ordinary repo.
- [ ] The secret hook refused `password: hunter2` in `application.yml`.
- [ ] Daily spend is understood and sustainable against $70/month (~$3.2/working day).
- [ ] Windows install has at least one successful data point, or the team is macOS/Linux only and has accepted that gap.
- [ ] Standing mistakes have a Gotchas line (or an issue filed to add one).

Decision: **go / no-go** &nbsp;&nbsp; Date: _______________ &nbsp;&nbsp; Signed: _______________

## Results

| Developer | OS | `claude --version` | Reviewer blocked `git push`? | `aws s3 ls` (strict / other) | `sam deploy` in strict | Session start | Secret hook | Daily spend vs ~$3.2 | Issues / Gotchas to add |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
|  |  |  |  |  |  |  |  |  |  |
|  |  |  |  |  |  |  |  |  |  |
|  |  |  |  |  |  |  |  |  |  |

Notes:

