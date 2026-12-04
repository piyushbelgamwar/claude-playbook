# API Gateway troubleshooting

Find the access-log line for the request id first; `status`,
`integrationError` and `errorType` usually name the cause. The checks below
are for the developer to run (read-only); write them out, do not run them.

| Symptom | Likely cause | Check |
|---|---|---|
| 403 `Missing Authentication Token` (REST) | Path or method does not exist on the deployed stage: typo, wrong stage, or the change was never deployed | Compare the OpenAPI path with the URL; `aws apigateway get-resources --rest-api-id <id>`; confirm the latest deployment for the stage |
| 403 `Forbidden` with no Lambda log | WAF block, resource policy, or authorizer denial | WAF sampled requests; the authorizer's own logs; `errorType` in the access log |
| 401 | Missing or invalid token for the authorizer | Token audience/issuer for JWT authorizers; authorizer cache TTL after a key rotation |
| 400 with a validation message | Request validator rejected params or body | The validator and schema in the OpenAPI; the exact request the client sent |
| 413 | Payload over 10 MB | Use presigned S3 uploads for large files |
| 429 | Throttling: stage, method, usage plan or the account-level regional quota shared by all APIs | Stage and method throttle settings; usage plan; CloudWatch `Count` vs limits |
| 500 `Invalid permissions on Lambda function` | Missing or mis-scoped `lambda:InvokeFunction` permission | The function's resource policy `SourceArn` |
| 502 `Malformed Lambda proxy response` | Function returned a body that is not a string, no integer `statusCode`, or threw before returning | Handler return type; unit test the response object |
| 502 with `integrationError` | Function crashed, ran out of memory, or the HTTP backend reset the connection | Lambda logs for the same request id; backend logs |
| 504 | Integration timeout reached (29 s default REST, 30 s HTTP API) | `integrationLatency` in the access log; the Lambda's duration; downstream timeouts |
| Browser shows a CORS error on a 4xx/5xx | Gateway responses or the function's error responses lack CORS headers | `DEFAULT_4XX` / `DEFAULT_5XX` headers; the function's error path |
| Works in one stage, not another | Stage variables, a different deployment, or a stage-level setting | `aws apigateway get-stage --rest-api-id <id> --stage-name <stage>` |
| Handler fields are null | Payload format mismatch (1.0 vs 2.0) | The integration's payload format version vs the event class |

## Logs Insights: one request through the gateway and the Lambda

```
fields @timestamp, @log, status, path, requestId, integrationError, errorType
| filter requestId = "<request-id>"
| sort @timestamp asc
```

Run it over the API's access-log group and the function's log group
together. Field names follow the access log format in `openapi-and-iac.md`.
