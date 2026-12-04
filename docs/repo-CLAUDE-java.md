# Module instructions (Java / Spring Boot)

Team-wide Claude Code rules already apply from the user-level install
(`~/.claude/CLAUDE.md`). Use this file only for what is local to this
repository. Drop it in as `CLAUDE.md` at the repo root if you want
Claude to see these commands automatically.

## This repository

- Name:
- Java version: 17 (adjust if this repo differs)
- Build tool: Maven | Gradle
- Framework: Spring Boot |
- Datastores / AWS used here: MySQL | S3 | DynamoDB | OpenSearch | none

## Commands

Confirm or replace these defaults.

Maven:

- Test: `./mvnw test` (or `mvn test`)
- Verify: `./mvnw verify`
- Package: `./mvnw -DskipTests package`

Gradle:

- Test: `./gradlew test`
- Check: `./gradlew check`
- Package: `./gradlew bootJar`

## Layout and local rules

- Source:
- Tests:
- Migrations (Flyway or Liquibase, if any):
- Anything that differs from the team standards:

-

## Gotchas

One line each, specific and learned the hard way. Add yours through a normal
MR the same day Claude (or a reviewer) hits the problem; you do not need to
wait for the claude-standards repo. Delete lines Claude follows without being
told.

-
