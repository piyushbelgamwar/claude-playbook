# Module instructions (Node / frontend)

Team-wide Claude Code rules already apply from the user-level install
(`~/.claude/CLAUDE.md`). Use this file only for what is local to this
repository. Drop it in as `CLAUDE.md` at the repo root if you want
Claude to see these commands automatically.

## This repository

- Name:
- Runtime / package manager: npm | pnpm | yarn
- Framework: Angular | React | Node service | other
- Unit tests: Jest | Karma | Vitest | other
- E2E: Playwright | Cypress | none

## Commands

Confirm or replace these defaults.

- Install: `npm ci`
- Lint: `npm run lint`
- Unit tests: `npm test`
- E2E: `npx playwright test`
- Build: `npm run build`

Angular extras, if this is an Angular app:

- `npx ng test --no-watch --browsers=ChromeHeadless`
- `npx ng build --configuration=production`

## Layout and local rules

- Source:
- Tests:
- Selector prefix or package scope:
- Anything that differs from the team standards:

-

## Gotchas

One line each, specific and learned the hard way. Add yours through a normal
MR the same day Claude (or a reviewer) hits the problem; you do not need to
wait for the claude-standards repo. Delete lines Claude follows without being
told.

-
