---
name: aws-api-gateway
description: Designing, changing, reviewing or debugging Amazon API Gateway APIs (REST APIs and HTTP APIs) in front of Lambda or HTTP backends - OpenAPI definitions with x-amazon-apigateway extensions, request validation, authorizers, throttling and usage plans, CORS, WAF, timeouts, payload limits, Lambda proxy responses, logging and deployments. Use when editing API Gateway resources in Terraform, SAM, CDK or CloudFormation, when adding an endpoint behind API Gateway, or when a client gets 4xx/5xx errors from API Gateway.
---

# Amazon API Gateway

Applies to API Gateway definitions in a repo (OpenAPI, Terraform, SAM, CDK,
CloudFormation) and to the Lambda functions behind them. The REST API rule
(`rest-api.md`) covers contract design and loads by itself; project rules
(`.claude/rules/<project>-*.md`) win over this skill. Never deploy or change a
real API from this session: changes go through the repo's pipeline.

## 1. REST API or HTTP API?

Do not switch an existing API between the two as a side effect: they differ in
features, event shapes and URLs.

| You need | Use |
|---|---|
| AWS WAF on the API, request validation, API keys and usage plans, per-client throttling, private (VPC) endpoints, response caching, response streaming | **REST API** |
| A simple, cheaper proxy to Lambda or HTTP with JWT authorizers and built-in CORS | **HTTP API** |

HTTP APIs cannot have a WAF web ACL attached directly. If an API must sit
behind WAF and that WAF is on API Gateway itself, it is a REST API.

## 2. Limits that change designs

| Limit | REST API | HTTP API |
|---|---|---|
| Integration timeout | 29 s by default. Regional and private APIs can raise it through a Service Quotas request, which may lower the account's throttle quota; edge-optimized cannot | 30 s, fixed |
| Payload | 10 MB | 10 MB |
| Lambda proxy response | 6 MB (Lambda's synchronous limit) | 6 MB |
| Response streaming | Proxy integrations only (`AWS_PROXY`, `HTTP_PROXY`): up to 15 minutes and over 10 MB; no caching, VTL response mapping or content encoding while streaming | not available |

Anything that regularly takes more than a few seconds should be "submit now,
result later": accept, return an id, process asynchronously, and expose a
read-only status endpoint (see `rest-api.md`). Set the **Lambda timeout at or
below the integration timeout**, so the function fails with a clean error
instead of the client getting a 504 while the function keeps running.

## 3. Checklist for a new or changed endpoint

```
- [ ] OpenAPI updated first, in the same MR as the code
- [ ] Request validator on params and body (REST); Lambda validates again
- [ ] Authorizer set (IAM, Cognito, Lambda or JWT); no unauthenticated route without a reviewed reason
- [ ] Throttling: stage or method limits (and usage plan if keys are used)
- [ ] CORS: explicit origins; gateway responses carry CORS headers too
- [ ] Lambda permission scoped to this API's ARN (SourceArn), not to "*"
- [ ] Access logging in JSON with the request id; full request/response data logging OFF
- [ ] Payload format version matches the handler's event class (1.0 vs 2.0)
- [ ] Tests: handler unit tests with a gateway event fixture; error mapping for 400/401/403/404/429/5xx
- [ ] REST via Terraform: the deployment resource redeploys when the API changes
```

Snippets for each item: [references/openapi-and-iac.md](references/openapi-and-iac.md).

## 4. Event shapes: the bug that ships most often

- **REST APIs** send payload format **1.0** to Lambda. Java:
  `APIGatewayProxyRequestEvent` / `APIGatewayProxyResponseEvent`.
- **HTTP APIs** default to payload format **2.0**. Java: `APIGatewayV2HTTPEvent`
  / `APIGatewayV2HTTPResponse`. Path is `rawPath`, method is
  `requestContext.http.method`, cookies are a separate list.
- A Lambda proxy response must have an integer `statusCode` and a **string**
  `body` (serialise JSON yourself; set `isBase64Encoded` for binary). Anything
  else returns 502 "Malformed Lambda proxy response".
- With Lambda proxy integration, the function adds CORS headers to its own
  responses. API Gateway's CORS settings cover the preflight and gateway
  responses, not your function's output (HTTP APIs with built-in CORS are the
  exception).

## 5. Debugging a client error

Start from the status code and the access log line for the request id. The
table in [references/troubleshooting.md](references/troubleshooting.md) maps
symptoms to causes and to the read-only checks the developer can run.

## 6. Security defaults

- Never log `Authorization` headers, tokens, API keys or request bodies. Turn
  off "log full requests/responses data" (`dataTraceEnabled`) outside
  short-lived debugging in non-production.
- REST stage caching is keyed only on what you configure: if responses depend
  on the caller, add the identity or authorization header to the cache key, or
  leave caching off.
- Gateway error responses (`DEFAULT_4XX`, `DEFAULT_5XX`) must not expose
  internals; return the team's problem-body shape.
- API keys identify clients for usage plans; they are not authentication.
