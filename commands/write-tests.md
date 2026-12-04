---
description: Write unit or E2E tests for an Angular or Java file following team standards
argument-hint: "[file or description]"
allowed-tools: Read Grep Glob Edit Write Bash(npm test *) Bash(npm run test *) Bash(ng test *) Bash(npx playwright test *) Bash(./mvnw test *) Bash(mvn test *) Bash(./gradlew test *)
---

Write tests for: $ARGUMENTS

Decide the stack from the file or description. Angular TypeScript, HTML, or Playwright specs use the frontend conventions. Java, Spring, or Maven/Gradle sources use the backend conventions. If both are in scope, do one stack at a time and say so.

Shared rules (CLAUDE.md and rules/testing.md):

- Test behaviour, not private implementation details
- Name tests after the behaviour (`shouldRejectExpiredToken`, not `testValidate3`)
- Keep tests deterministic: no real network, no `sleep`, no hidden order dependence
- Prefer the module's existing test utilities and directory layout
- Add a regression test when this is a bug fix

Angular (unit):

- Use Jest if the module has it, otherwise Karma/Jasmine
- Use `TestBed` and `HttpTestingController` where they already appear
- For components, exercise the public template and API, with OnPush in mind

Angular (E2E):

- Playwright unless the module already uses something else
- Role- and text-based locators, not brittle CSS or XPath

Java:

- JUnit 5 and Mockito
- Slice tests (`@WebMvcTest`, `@DataJpaTest`) unless a full `@SpringBootTest` is warranted
- Testcontainers for MySQL or the datastore the code under test uses
- Do not log or assert on PII

Process:

1. Read the target code and any tests next to it.
2. List the cases you will cover, including important error paths.
3. Write or update the tests, then run the narrowest relevant test command and fix failures you introduce.

Report the test command used and the cases covered.
