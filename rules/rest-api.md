---
paths:
  - "**/*Controller*.java"
  - "**/*ControllerAdvice*.java"
  - "**/openapi*.yml"
  - "**/openapi*.yaml"
  - "**/openapi*.json"
  - "**/*.service.ts"
  - "**/api-gateway/**"
  - "**/*apigateway*"
  - "**/*ApiGateway*"
---

# REST API rules

Loaded by Claude Code when it reads or edits a matching file. Shared by the whole team: change it with a normal MR to claude-standards. A repo's own CLAUDE.md can narrow or override anything here.

- Use resource-oriented paths (`/orders/{id}`), nouns not verbs, and HTTP
  methods correctly. Return standard status codes (200/201/204, 400, 401,
  403, 404, 409, 422, 500).
- Keep request and response bodies consistent with existing module contracts
  and OpenAPI (or equivalent) if present. Update the contract in the same
  change as the code.
- Support pagination, filtering, and sorting the way the module already does.
  Do not invent a second pagination style in the same service.
- New endpoints are authenticated and authorized by default, consistent with
  the service's security config. Do not add a permit-all exception without
  an explicit, reviewed reason.
- Be idempotent for PUT and for retried writes where a client may repeat a
  call. Document breaking changes; prefer additive API evolution.

## Public and partner-facing APIs

- **Contract stability.** Once other parties call an endpoint, do not rename or remove a field, status code, header or error shape, and do not change a type, requirement or meaning. Additive changes only (new optional fields); a breaking change needs a new version, notice to consumers, and a deprecation period. Update the OpenAPI definition in the same MR.
- **Submit now, result later.** For slow work, accept the request, return quickly with a reference id, and expose the result through a separate, read-only, pollable endpoint that clearly distinguishes "pending" from "not found". Do not make the submit call wait for the work.
- **API Gateway + Lambda.** Validate request parameters at the gateway (models/validators) and again in the Lambda; cap page size and query length; return only the fields the caller may see; map errors explicitly (400, 429, generic 5xx without internals); set the Lambda timeout at or below the integration timeout (REST APIs: 29 s by default, raisable by quota for Regional and private APIs; HTTP APIs: 30 s, fixed), so the function fails cleanly instead of the client getting a 504; restrict CORS to the known origins. The `aws-api-gateway` skill has the checklist and limits.
- Do not log authorisation headers or tokens, and return RFC 7807 problem bodies without stack traces.
