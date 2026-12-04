---
description: Scaffold a new Angular standalone component that follows team standards
argument-hint: "[ComponentName or path]"
allowed-tools: Read Grep Glob Edit Write Bash(npx ng generate *) Bash(npm run lint *)
---

Create a new Angular standalone component for: $ARGUMENTS

Follow the team standards in CLAUDE.md and the patterns already used in this module.

Requirements:

- Standalone component with `ChangeDetectionStrategy.OnPush`
- Kebab-case file names and the module's existing selector prefix
- Place it in the matching feature folder; do not invent a new folder layout
- Keep the class thin: template, inputs/outputs, and presentational logic only
- Typed inputs and outputs; no `any`
- If the component has a form, use typed reactive forms
- Basic accessibility: label associations, keyboard access, meaningful text
- Create or update a unit test that covers the component's public behaviour
- Do not introduce an NgModule, a new state library, or extra dependencies

Process:

1. Look at a nearby existing component and match its style, testing setup, and folder conventions.
2. Propose the file paths and selector, then create the files. Prefer `ng generate component` with the module's usual flags when that is already the project workflow.
3. Run the unit test (and lint if it is fast) for the new files and fix failures you introduce.

When you are done, list the files created and how to run the new test.
