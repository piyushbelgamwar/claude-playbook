# Lambda handlers (Java)

Contents: handler shape · SQS partial batch · S3 events through SNS · start-up
and timeouts · SnapStart · Powertools · tests

## Handler shape

Keep the handler thin: parse the event, call a plain service, return. The
service has no Lambda types in it, so it is unit-tested without AWS.

```java
public class OrderQueueHandler implements RequestHandler<SQSEvent, SQSBatchResponse> {

    // Built once per execution environment, reused across invocations.
    private static final DynamoDbClient DYNAMO = DynamoDbClient.builder()
        .httpClient(UrlConnectionHttpClient.create())   // lighter start-up than Apache
        .build();                                       // region and role come from the Lambda environment
    private static final OrderService SERVICE =
        new OrderService(DYNAMO, System.getenv("TABLE_NAME"));

    @Override
    public SQSBatchResponse handleRequest(SQSEvent event, Context context) {
        List<SQSBatchResponse.BatchItemFailure> failures = new ArrayList<>();
        for (SQSEvent.SQSMessage message : event.getRecords()) {
            try {
                SERVICE.process(message.getMessageId(), message.getBody());
            } catch (Exception e) {
                // ids and error class only: never the body
                LOG.warn("message failed id={} error={}", message.getMessageId(), e.getClass().getSimpleName());
                failures.add(new SQSBatchResponse.BatchItemFailure(message.getMessageId()));
            }
        }
        return new SQSBatchResponse(failures);
    }
}
```

- The returned failures are only honoured when the event source mapping has
  `ReportBatchItemFailures` in its function response types. Check the IaC.
- With `UrlConnectionHttpClient` (dependency `url-connection-client`), exclude
  `apache-client` and `netty-nio-client` from the SDK dependencies so they are
  not packaged.

## S3 events delivered through SNS

The SNS record's `Message` is a JSON string that holds the S3 event. Parse it
with the module's JSON mapper and take `s3.bucket.name`, `s3.object.key` and
`s3.object.versionId`.

- **Object keys in S3 event notifications are URL-encoded** (a space arrives
  as `+`). Decode with `URLDecoder.decode(key, StandardCharsets.UTF_8)` before
  calling S3, or `GetObject` fails with `NoSuchKey` for some files only.
- Handle `Records` as a list even when there is usually one.
- A test event can arrive with no `Records` when a notification is first
  configured; treat it as a no-op.

## Start-up and timeouts

- Region and credentials come from the Lambda environment (`AWS_REGION` and
  the execution role). Do not configure either in code.
- Set SDK `apiCallTimeout` below the function timeout, and stop taking new
  work when `context.getRemainingTimeInMillis()` is low.
- Function timeout ≤ SQS visibility timeout ÷ 6 (see the limits table in
  `SKILL.md`). Raise the visibility timeout before raising the function
  timeout.

## SnapStart

If the function uses SnapStart, anything unique or time-based created during
initialisation (random seeds, cached credentials, open connections, `Instant`
values) is captured in the snapshot and shared by every restored environment.
Follow the module's existing restore hooks; do not add SnapStart to a function
as a side effect of another change.

## Powertools for AWS Lambda (Java)

Use it where the module already does: structured JSON logging, metrics,
batch processing, and the idempotency utility. The idempotency utility stores
state in a DynamoDB table (responses must stay under the 400 KB item limit),
and its functional API needs no AspectJ weaving. Prefer a conditional write in
the service when the effect itself can be made conditional; use the utility
when it cannot.

## Tests

- One JSON fixture per trigger type under `src/test/resources/events/`, taken
  from a real event with identifiers replaced.
- If the module uses `aws-lambda-java-tests`, load fixtures with
  `@ParameterizedTest` + `@Event(value = "events/sqs-order.json", type = SQSEvent.class)`.
- Required cases: happy path, the same event twice (one effect), a malformed
  body (goes to `batchItemFailures` or the failure path, never an endless
  retry), and a downstream exception.
