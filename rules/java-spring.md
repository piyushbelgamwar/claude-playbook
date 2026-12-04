---
paths:
  - "**/*.java"
  - "**/pom.xml"
  - "**/build.gradle"
  - "**/build.gradle.kts"
  - "**/application*.yml"
  - "**/application*.yaml"
  - "**/application*.properties"
---

# Java 17 and Spring Boot rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- Follow a layered structure: controller → service → persistence. Do not put
  business rules or database access in controllers, and do not call other
  services' repositories across module boundaries; use their APIs.
- Use constructor injection. Do not add field or `@Autowired` setter
  injection on new code. Prefer a single, `final`-field constructor
  (Lombok `@RequiredArgsConstructor` is fine if the module already uses Lombok).
- Use Java records for inbound and outbound DTOs and for simple value types.
  Keep JPA entities separate from API DTOs.
- Validate at the edge with Bean Validation (`@Valid`, `@NotNull`,
  `@NotBlank`, constraints on records). Fail fast on bad input.
- Handle errors globally. Expose RFC 7807 `ProblemDetail` (or the module's
  existing equivalent) from a `@RestControllerAdvice`. Do not leak stack
  traces, SQL, or internal paths to clients.
- Log with SLF4J, at an appropriate level, with stable messages and useful
  identifiers (request or correlation id, entity id). Never log secrets,
  tokens, passwords, full authorization headers, or personal data such as
  email, phone, or account numbers.
- Tests: JUnit 5, Mockito, and Testcontainers for MySQL (or the datastore
  the code uses). Prefer slice tests (`@WebMvcTest`, `@DataJpaTest`) over a
  full `@SpringBootTest` unless you are testing wiring or a real flow.
  MapStruct is optional; use it when the module already does, rather than
  hand-writing large DTO mappers in new areas of that module.
