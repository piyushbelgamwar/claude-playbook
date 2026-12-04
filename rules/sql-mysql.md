---
paths:
  - "**/*.sql"
  - "**/db/migration/**"
  - "**/db/changelog/**"
  - "**/*Repository*.java"
  - "**/*Entity*.java"
  - "**/migrations/**"
---

# MySQL rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- All schema change goes through Flyway or Liquibase (whichever the module
  already uses; do not add the other). Migrations are forward-only, reviewed,
  and named consistently with existing scripts.
- No destructive SQL (`DROP`, `TRUNCATE`, dropping columns, widening or
  narrowing types unsafely, unindexed full-table rewrites) without an
  explicit review and a rollback or expand/contract plan.
- Write parameterized queries only. Do not concatenate user input into SQL.
- Add indexes that match actual access patterns (PK, FK, frequent filters
  and joins). Explain non-obvious ones in the migration comment.
- Avoid `SELECT *` in production code. Keep transactions short. Watch for
  N+1 queries when mapping relations.

## Migrations and history tables

- Migrations only: schema changes go through the repo's migration tool in a reviewed MR, are backward compatible with the previous app version (expand, then contract: add a nullable column or new table first, drop only in a later release), and are never edited after they ship. No manual DDL against a shared database.
- Audit, feedback and other history tables are **append-only where sensible**: insert new rows, never `UPDATE` or `DELETE` them from application code; correct a mistake with a new compensating row. Where the database allows, give the application role only `INSERT` and `SELECT` on them, and record created-at, source and a correlation id.
- A handler that can run twice must not create duplicate rows: put a unique key on its idempotency key and use `INSERT ... ON DUPLICATE KEY UPDATE` (or the engine's equivalent) only on tables that are not append-only.
- Check reporting jobs (for example Glue/ETL) before renaming or dropping columns they read; store timestamps in UTC.
