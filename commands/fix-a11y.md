---
description: Find and fix accessibility issues in Angular templates and components
argument-hint: "[component, page, or area]"
allowed-tools: Read Grep Glob Edit Write Bash(npm test *) Bash(npm run test *) Bash(npx playwright test *) Bash(npm run lint *)
---

Find and fix accessibility issues in: $ARGUMENTS

If no area is given, inspect the files already changed in this session or the current git diff. Stay within that scope unless the user asked for a wider audit.

Follow CLAUDE.md and WCAG 2.2 AA intent for UI the user actually reaches. Focus on real barriers, not style-only nits.

Look for:

- Controls that are not keyboard accessible (click-only `div`/`span`)
- Missing or poorly associated labels, names, and instructions
- Images and icons without meaningful text alternatives (or without being marked decorative)
- Broken focus order, missing focus management in dialogs or menus
- Low-contrast text or non-text indicators that are the only way to convey meaning
- Missing or incorrect headings, landmarks, roles, and live regions
- Form errors that are not announced or tied to the field

Process:

1. Read the templates and component classes in scope. If Playwright or an a11y lint/config exists, use it.
2. List each issue with file, impact, and a proposed fix.
3. Apply focused fixes that match existing component patterns. Do not rewrite the feature.
4. Update or add a unit or Playwright test when the fix is meaningful and the module already tests this area.
5. Run the relevant lint or tests if they are available.

Report remaining issues you did not fix and why.
