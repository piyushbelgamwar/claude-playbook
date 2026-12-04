# API Gateway: OpenAPI and IaC snippets

Contents: OpenAPI with Lambda proxy integration · request validators · gateway
responses with CORS · access log format · Lambda permission · Terraform
redeployment · local testing

Adapt names to the repo. `${...}` stands for the repo's substitution syntax.

## OpenAPI: Lambda proxy integration with validation (REST API)

```yaml
openapi: 3.0.1
info: { title: orders-api, version: "1.0" }
x-amazon-apigateway-request-validators:
  all:
    validateRequestParameters: true
    validateRequestBody: true
x-amazon-apigateway-request-validator: all      # default for every method
paths:
  /orders/{orderId}:
    get:
      parameters:
        - name: orderId
          in: path
          required: true
          schema: { type: string, pattern: "^[A-Z0-9-]{1,40}$" }
      responses:
        "200": { description: OK }
      x-amazon-apigateway-integration:
        type: aws_proxy
        httpMethod: POST                         # always POST for a Lambda integration
        uri: arn:aws:apigateway:${region}:lambda:path/2015-03-31/functions/${orderFunctionArn}/invocations
        timeoutInMillis: 10000                   # below the API limit; Lambda timeout at or below this
```

Request body validation needs a schema under `requestBody.content.application/json.schema`
(or a model). Validate again in the Lambda: gateway validation is a first
filter, not the only one.

## Gateway responses that browsers can read

Without CORS headers on gateway responses, a 401 or 429 shows up in the
browser as a CORS error.

```yaml
x-amazon-apigateway-gateway-responses:
  DEFAULT_4XX:
    responseParameters:
      gatewayresponse.header.Access-Control-Allow-Origin: "'https://app.example.org'"
    responseTemplates:
      application/json: '{"type":"about:blank","title":"$context.error.responseType","requestId":"$context.requestId"}'
  DEFAULT_5XX:
    responseParameters:
      gatewayresponse.header.Access-Control-Allow-Origin: "'https://app.example.org'"
    responseTemplates:
      application/json: '{"type":"about:blank","title":"Internal error","requestId":"$context.requestId"}'
```

Use the real allowed origin; never `'*'` on an API that uses credentials.

## Access log format (JSON, one line per request)

```json
{"requestId":"$context.requestId","ip":"$context.identity.sourceIp","method":"$context.httpMethod","path":"$context.resourcePath","status":"$context.status","latencyMs":"$context.responseLatency","integrationLatencyMs":"$context.integrationLatency","integrationError":"$context.integration.error","errorType":"$context.error.responseType"}
```

Log the request id and return it to the caller (or map it to the team's
correlation id) so one request can be followed into the Lambda logs.

## Lambda permission scoped to the API

```hcl
resource "aws_lambda_permission" "orders_api" {
  statement_id  = "AllowOrdersApiInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.orders.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.orders.execution_arn}/*/GET/orders/*"
}
```

A missing permission shows as 500 with "Invalid permissions on Lambda
function" in the execution log.

## Terraform: REST API changes need a new deployment

```hcl
resource "aws_api_gateway_deployment" "orders" {
  rest_api_id = aws_api_gateway_rest_api.orders.id
  triggers = {
    redeployment = sha1(jsonencode(aws_api_gateway_rest_api.orders.body))
  }
  lifecycle { create_before_destroy = true }
}
```

Without a trigger that changes with the API definition, Terraform updates the
API but the stage keeps serving the old deployment. The example hashes the
OpenAPI `body`; an API built from separate resource and method blocks must
hash those instead. SAM and CDK handle this
themselves; check before adding a manual deployment there.

## Local testing

- Unit-test the handler with a gateway event fixture of the right payload
  version (1.0 for REST, 2.0 for HTTP API by default).
- `sam local start-api` runs the Lambda behind a local HTTP endpoint (needs
  Docker, makes no AWS changes), but it does not reproduce every gateway
  feature: WAF, usage plans and some validation and authorizer behaviour are
  only real in a deployed stage. Test those in a dev stage through the
  pipeline.
