---
paths:
  - "src/app/**/*.ts"
  - "**/*.component.ts"
  - "**/*.service.ts"
  - "**/*.directive.ts"
  - "**/*.pipe.ts"
  - "**/*.module.ts"
  - "**/*.guard.ts"
  - "**/*.resolver.ts"
  - "**/*.interceptor.ts"
  - "**/*.component.html"
  - "**/*.component.scss"
  - "**/angular.json"
  - "**/playwright.config.*"
---

# Angular rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- Use standalone components. Do not introduce new NgModules unless the module
  still depends on them and a change would be a large, out-of-scope migration.
- Use `ChangeDetectionStrategy.OnPush` on new components. Keep inputs immutable
  and outputs explicit. Prefer the `async` pipe or signals over manual
  `detectChanges` in product code.
- Use typed reactive forms (`FormControl`, `FormGroup`, `NonNullable` where it
  helps). Do not add new template-driven forms unless the surrounding feature
  already uses them.
- RxJS hygiene: unsubscribe with `takeUntilDestroyed` (or `async` pipe). Do not
  leave bare subscriptions in components. Catch errors at the boundary. Avoid
  nested `subscribe` calls; compose with operators instead.
- Put business logic and HTTP calls in injectable services, not in components.
  Keep component classes thin. Share state through services or a pattern
  already used in the module; do not introduce a new state library casually.
- Folder and naming: `feature-name/`, kebab-case files, suffix by type
  (`*.component.ts`, `*.service.ts`, `*.directive.ts`, `*.pipe.ts`,
  `*.guard.ts`). Selectors use the module's agreed prefix. One main component
  per feature folder unless a small child is clearly local.
- Accessibility is required for UI work: labels, roles, keyboard access,
  focus management, contrast, and meaningful alt text. Do not rely on
  click-only `div`s for controls.
- Unit tests: prefer Jest if the module has it, otherwise Karma/Jasmine
  (adjustable). Test behaviour through the component or service API, not
  private implementation details. Use Angular testing utilities (`TestBed`,
  `HttpTestingController`) rather than over-mocking the framework.
- E2E: Playwright for critical user flows (adjustable if a module still uses
  Cypress). Prefer role- and text-based locators, not CSS or XPath brittle
  selectors. Add an a11y check on important pages when the tooling is present.
