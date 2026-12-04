---
description: Add a Spring Boot REST endpoint with controller, service, DTO, and tests
argument-hint: "[HTTP method, path, and brief behaviour]"
allowed-tools: Read Grep Glob Edit Write Bash(./mvnw test *) Bash(mvn test *) Bash(./gradlew test *)
---

Add a Spring Boot REST endpoint for: $ARGUMENTS

Follow CLAUDE.md and the patterns already used in this service. Keep the change small.

Deliver:

- Controller method on the appropriate existing controller, or a new controller if no resource match exists
- Service-layer method with the business logic (not in the controller)
- Request/response DTOs as Java records, separate from persistence entities
- Bean Validation on inbound DTOs
- Errors via the service's existing global handler / `ProblemDetail` setup
- Constructor injection, Java 17, no field injection
- Authenticated and authorized by default, consistent with this service
- Unit or slice tests for the controller and service, plus a persistence test if the data layer changes
- OpenAPI or contract updates if this module keeps one

REST rules:

- Resource-oriented path, correct HTTP method and status codes
- Match existing pagination and error formats
- No destructive schema changes; if a schema change is required, add a Flyway or Liquibase migration and call that out for review
- No hardcoded AWS credentials; no PII in logs

Process:

1. Find the closest existing endpoint and copy its structure.
2. Sketch the types, path, statuses, and tests, then implement.
3. Run the narrowest relevant test command and fix failures you introduce.

When done, list the files changed, the contract (method, path, statuses), and how to run the tests.
