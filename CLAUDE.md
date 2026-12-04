# Team Claude Code standards

Shared by everyone through `~/.claude` (user-level install) or an `@`-import.
Keep this file short: only what Claude cannot work out from the code. Detail
for Angular, Java/Spring, REST, MySQL, AWS and tests lives in `rules/*.md` and
loads when Claude touches a matching file. A repo's own `CLAUDE.md` wins on
conflicts. Personal preferences go in `CLAUDE.local.md` (never committed).

## Stack

Angular frontends, Java 17 Spring Boot microservices, MySQL, AWS (OpenSearch,
S3, IAM, DynamoDB in some services), plus some Node and Python repos.

## Workflow

- Plan first for anything bigger than a small, obvious change (`/plan` or Plan
  Mode). Agree the approach, then implement.
- Small diffs that match existing patterns. No refactors or scope creep unless asked.
- Ask when a requirement is ambiguous instead of guessing.
- Run lint and the relevant tests before calling work done. No hook runs them
  for you.
- Default model is Sonnet. Use Opus only for hard design or debugging work.

## Team decisions

- Angular: standalone components, OnPush, typed reactive forms. No new NgModules
  and no new state library without discussion in an MR.
- Java: constructor injection, records for DTOs, RFC 7807 `ProblemDetail` errors.
- Database: schema changes only through the repo's migration tool (Flyway or
  Liquibase, whichever it already uses). Parameterized queries only.
- AWS: least-privilege IAM, no hardcoded credentials, SDK v2, no DynamoDB `Scan`
  in production paths.
- Tests: behaviour changes ship with tests; a bug fix ships with a regression
  test. Never skip or weaken a failing test to get green.
- Tool choices (Jest or Karma, Maven or Gradle, Playwright or Cypress) follow
  what the repo already uses.

## Default commands (the repo's CLAUDE.md overrides)

- Frontend: `npm ci`, `npm run lint`, `npm test`, `npm run build`, `npx playwright test`
- Backend: `./mvnw -q test` or `./gradlew test`; `./mvnw -q verify` or `./gradlew check`
- Python: `pytest -q`, `ruff check .`, `black --check .`

## Git and MRs

- Feature branch, small MR. Description says why, what, how it was tested, and risk.
- Never force-push `main`, `master` or `develop`. Don't commit generated output
  (`node_modules`, `target/`, `.angular/`) or IDE files.
- Pipelines must be green before merge.

## Never do

- Write secrets, AWS keys, private keys, `.env` files or tokens, or hardcode account numbers.
- Run destructive git or cloud commands (`git push --force`, `aws iam ...`,
  `aws s3 rm`, destructive SQL) unless a human explicitly asked. Every `aws`
  command (and curl/wget to `*.amazonaws.com`) needs approval; some repos deny
  the AWS CLI outright. Do not work around a denial.
- Ship unauthenticated endpoints, or log PII, tokens or authorization headers.
- Add a new framework or AWS SDK v1 just to finish a task.

## Gotchas

Short, specific, learned the hard way. Keep each to one line.

- `ng test` watches by default and hangs in non-interactive runs; use `--no-watch --browsers=ChromeHeadless`.
- Deny rules and hooks are guardrails, not a sandbox (`bash -c`, absolute paths, grep on a file can slip past). Don't try to route around a block.
- Path-scoped rules only load when Claude reads or edits a matching file. If a rule seems ignored, open a matching file or ask Claude to apply `rules/<name>.md`.

## Adding a lesson

When Claude gets something wrong twice, or a review catches something it should
have known: add one line under Gotchas in the repo's `CLAUDE.md` through a
normal MR, the same day. If it is true for every repo, send an MR to
claude-standards instead (this file, or the matching `rules/*.md`). Prefer the
shortest line that would have prevented the mistake, and delete lines Claude
follows without being told.
